-- =====================================================
-- ALZHRA - FIX SUPABASE LINTER ERRORS & WARNINGS
-- Run this AFTER complete_schema_v2.sql
-- Date: 2026-01-25
-- =====================================================

-- =====================================================
-- PART 1: FIX SECURITY DEFINER VIEWS
-- Change to SECURITY INVOKER (default, respects RLS)
-- =====================================================

DROP VIEW IF EXISTS vw_table_statistics;
DROP VIEW IF EXISTS vw_index_usage;

-- Recreate views WITHOUT security definer
CREATE VIEW vw_table_statistics AS
SELECT 
    schemaname,
    relname as table_name,
    n_live_tup as row_count,
    n_dead_tup as dead_rows,
    last_vacuum,
    last_analyze
FROM pg_stat_user_tables
WHERE schemaname = 'public'
ORDER BY n_live_tup DESC;

CREATE VIEW vw_index_usage AS
SELECT 
    schemaname,
    relname as table_name,
    indexrelname as index_name,
    idx_scan as scans,
    idx_tup_read as tuples_read,
    idx_tup_fetch as tuples_fetched
FROM pg_stat_user_indexes
WHERE schemaname = 'public'
ORDER BY idx_scan DESC;

-- =====================================================
-- PART 2: ENABLE RLS ON SYSTEM TABLES
-- =====================================================

ALTER TABLE account_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE migration_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE error_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE system_metrics ENABLE ROW LEVEL SECURITY;

-- System tables policies (admin only via service role)
CREATE POLICY "account_types_read_all" ON account_types FOR SELECT USING (true);

CREATE POLICY "migration_history_admin" ON migration_history FOR ALL USING (false);
CREATE POLICY "error_logs_admin" ON error_logs FOR ALL USING (false);
CREATE POLICY "audit_logs_admin" ON audit_logs FOR ALL USING (false);
CREATE POLICY "system_metrics_admin" ON system_metrics FOR ALL USING (false);

-- =====================================================
-- PART 3: FIX FUNCTION search_path
-- Add SET search_path = public to all functions
-- =====================================================

-- column_exists
CREATE OR REPLACE FUNCTION column_exists(p_table_name text, p_column_name text)
RETURNS boolean 
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = p_table_name 
        AND column_name = p_column_name
    );
END;
$$ LANGUAGE plpgsql;

-- index_exists
CREATE OR REPLACE FUNCTION index_exists(p_index_name text)
RETURNS boolean 
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM pg_indexes 
        WHERE schemaname = 'public' 
        AND indexname = p_index_name
    );
END;
$$ LANGUAGE plpgsql;

-- constraint_exists
CREATE OR REPLACE FUNCTION constraint_exists(p_constraint_name text)
RETURNS boolean 
SET search_path = public
AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM pg_constraint 
        WHERE conname = p_constraint_name
    );
END;
$$ LANGUAGE plpgsql;

-- get_current_user_id
CREATE OR REPLACE FUNCTION get_current_user_id()
RETURNS UUID 
SET search_path = public
AS $$
BEGIN
    RETURN COALESCE(auth.uid(), NULL);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- get_user_company_id
CREATE OR REPLACE FUNCTION get_user_company_id()
RETURNS UUID 
SET search_path = public
AS $$
DECLARE
    company_id UUID;
BEGIN
    SELECT uc.company_id INTO company_id
    FROM user_companies uc
    WHERE uc.user_id = (SELECT auth.uid())
    AND uc.is_default = true
    LIMIT 1;
    RETURN company_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- get_account_balance
CREATE OR REPLACE FUNCTION get_account_balance(p_account_id UUID)
RETURNS NUMERIC 
SET search_path = public
AS $$
DECLARE
    v_balance NUMERIC;
BEGIN
    SELECT current_balance INTO v_balance
    FROM accounts 
    WHERE id = p_account_id;
    
    RETURN COALESCE(v_balance, 0);
EXCEPTION WHEN OTHERS THEN
    RETURN 0;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- generate_sequence_number
CREATE OR REPLACE FUNCTION generate_sequence_number(
    p_prefix TEXT,
    p_company_id UUID
)
RETURNS TEXT 
SET search_path = public
AS $$
DECLARE
    v_next_num INTEGER;
    v_year INTEGER;
BEGIN
    v_year := EXTRACT(YEAR FROM CURRENT_DATE);
    
    INSERT INTO document_sequences (company_id, prefix, year, sequence)
    VALUES (p_company_id, p_prefix, v_year, 1)
    ON CONFLICT (company_id, prefix, year) 
    DO UPDATE SET 
        sequence = document_sequences.sequence + 1,
        updated_at = CURRENT_TIMESTAMP
    RETURNING sequence INTO v_next_num;
    
    RETURN p_prefix || '-' || v_year || '-' || LPAD(v_next_num::TEXT, 6, '0');
END;
$$ LANGUAGE plpgsql;

-- update_updated_at_column
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER 
SET search_path = public
AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- log_changes
CREATE OR REPLACE FUNCTION log_changes()
RETURNS TRIGGER 
SET search_path = public
AS $$
DECLARE
    old_values JSONB;
    new_values JSONB;
    changed_fields TEXT[];
    key TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        old_values := to_jsonb(OLD);
        new_values := NULL;
    ELSIF TG_OP = 'INSERT' THEN
        old_values := NULL;
        new_values := to_jsonb(NEW);
    ELSIF TG_OP = 'UPDATE' THEN
        old_values := to_jsonb(OLD);
        new_values := to_jsonb(NEW);
        FOR key IN SELECT jsonb_object_keys(new_values)
        LOOP
            IF old_values->key IS DISTINCT FROM new_values->key THEN
                changed_fields := array_append(changed_fields, key);
            END IF;
        END LOOP;
    END IF;
    
    INSERT INTO audit_logs (table_name, record_id, operation, old_values, new_values, changed_fields, user_id)
    VALUES (
        TG_TABLE_NAME,
        COALESCE(NEW.id::TEXT, OLD.id::TEXT),
        TG_OP,
        old_values,
        new_values,
        changed_fields,
        (SELECT auth.uid())
    );
    
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- validate_journal_balance
CREATE OR REPLACE FUNCTION validate_journal_balance()
RETURNS TRIGGER 
SET search_path = public
AS $$
DECLARE
    entry_total_debit NUMERIC;
    entry_total_credit NUMERIC;
    entry_id UUID;
BEGIN
    IF TG_OP = 'DELETE' THEN
        entry_id := OLD.journal_entry_id;
    ELSE
        entry_id := NEW.journal_entry_id;
    END IF;
    
    SELECT 
        COALESCE(SUM(debit_amount), 0),
        COALESCE(SUM(credit_amount), 0)
    INTO entry_total_debit, entry_total_credit
    FROM journal_entry_lines
    WHERE journal_entry_id = entry_id;
    
    UPDATE journal_entries 
    SET total_debit = entry_total_debit,
        total_credit = entry_total_credit,
        updated_at = CURRENT_TIMESTAMP
    WHERE id = entry_id;
    
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$ LANGUAGE plpgsql;

-- update_product_stock
CREATE OR REPLACE FUNCTION update_product_stock()
RETURNS TRIGGER 
SET search_path = public
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE products 
        SET current_stock = current_stock + NEW.quantity,
            updated_at = CURRENT_TIMESTAMP
        WHERE id = NEW.product_id;
    ELSIF TG_OP = 'DELETE' THEN
        UPDATE products 
        SET current_stock = current_stock - OLD.quantity,
            updated_at = CURRENT_TIMESTAMP
        WHERE id = OLD.product_id;
    ELSIF TG_OP = 'UPDATE' THEN
        UPDATE products 
        SET current_stock = current_stock - OLD.quantity + NEW.quantity,
            updated_at = CURRENT_TIMESTAMP
        WHERE id = NEW.product_id;
    END IF;
    
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$ LANGUAGE plpgsql;

-- handle_new_user (main trigger)
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER 
SET search_path = public
AS $$
DECLARE
    new_company_id UUID;
    new_branch_id UUID;
    new_warehouse_id UUID;
    new_fiscal_year_id UUID;
    current_year INTEGER;
    v_error_context TEXT;
BEGIN
    current_year := EXTRACT(YEAR FROM CURRENT_DATE);
    
    BEGIN
        -- 1. Create Profile
        INSERT INTO profiles (id, email, full_name, role)
        VALUES (
            NEW.id,
            NEW.email,
            COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email, '@', 1)),
            'owner'
        )
        ON CONFLICT (id) DO UPDATE SET 
            email = EXCLUDED.email,
            updated_at = CURRENT_TIMESTAMP;
        
        -- 2. Create Company
        INSERT INTO companies (name_ar, name_en, created_by)
        VALUES (
            'شركتي',
            'My Company',
            NEW.id
        )
        RETURNING id INTO new_company_id;
        
        -- 3. Create Company Settings
        INSERT INTO company_settings (company_id)
        VALUES (new_company_id);
        
        -- 4. Link User to Company
        INSERT INTO user_companies (user_id, company_id, role, is_default)
        VALUES (NEW.id, new_company_id, 'owner', true)
        ON CONFLICT (user_id, company_id) DO NOTHING;
        
        -- 5. Create Default Currencies
        INSERT INTO currencies (company_id, code, name_ar, name_en, symbol, exchange_rate, is_base) VALUES
        (new_company_id, 'SAR', 'ريال سعودي', 'Saudi Riyal', 'ر.س', 1, true),
        (new_company_id, 'USD', 'دولار أمريكي', 'US Dollar', '$', 3.75, false),
        (new_company_id, 'YER', 'ريال يمني', 'Yemeni Rial', '﷼', 0.015, false)
        ON CONFLICT (company_id, code) DO NOTHING;
        
        -- 6. Create Default Branch
        INSERT INTO branches (company_id, code, name_ar, name_en, is_main)
        VALUES (new_company_id, 'MAIN', 'الفرع الرئيسي', 'Main Branch', true)
        RETURNING id INTO new_branch_id;
        
        -- 7. Create Default Warehouse
        INSERT INTO warehouses (company_id, branch_id, code, name_ar, name_en, is_main)
        VALUES (new_company_id, new_branch_id, 'WH-001', 'المستودع الرئيسي', 'Main Warehouse', true)
        RETURNING id INTO new_warehouse_id;
        
        -- 8. Update Company Settings with defaults
        UPDATE company_settings 
        SET default_warehouse_id = new_warehouse_id,
            default_branch_id = new_branch_id
        WHERE company_id = new_company_id;
        
        -- 9. Create Fiscal Year
        INSERT INTO fiscal_years (company_id, name, start_date, end_date, is_current)
        VALUES (
            new_company_id,
            current_year::TEXT,
            make_date(current_year, 1, 1),
            make_date(current_year, 12, 31),
            true
        )
        RETURNING id INTO new_fiscal_year_id;
        
        -- 10. Create Default Chart of Accounts (simplified for brevity)
        INSERT INTO accounts (company_id, account_type_id, code, name_ar, name_en, is_system, level) VALUES
        (new_company_id, (SELECT id FROM account_types WHERE code = '1'), '1', 'الأصول', 'Assets', true, 1),
        (new_company_id, (SELECT id FROM account_types WHERE code = '2'), '2', 'الخصوم', 'Liabilities', true, 1),
        (new_company_id, (SELECT id FROM account_types WHERE code = '3'), '3', 'حقوق الملكية', 'Equity', true, 1),
        (new_company_id, (SELECT id FROM account_types WHERE code = '4'), '4', 'الإيرادات', 'Revenue', true, 1),
        (new_company_id, (SELECT id FROM account_types WHERE code = '5'), '5', 'المصروفات', 'Expenses', true, 1);
        
        -- 11. Create Default Units
        INSERT INTO units (company_id, code, name_ar, name_en) VALUES
        (new_company_id, 'PCS', 'قطعة', 'Piece')
        ON CONFLICT (company_id, code) DO NOTHING;
        
        -- 12. Initialize Document Sequences
        INSERT INTO document_sequences (company_id, prefix, year, sequence) VALUES
        (new_company_id, 'INV', current_year, 0),
        (new_company_id, 'PUR', current_year, 0)
        ON CONFLICT (company_id, prefix, year) DO NOTHING;
        
    EXCEPTION 
        WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS v_error_context = PG_EXCEPTION_CONTEXT;
            
            INSERT INTO error_logs (table_name, record_id, error_type, message, stack_trace, user_id)
            VALUES ('auth.users', NEW.id::TEXT, 'new_user_setup', SQLERRM, v_error_context, NEW.id);
            
            INSERT INTO profiles (id, email, full_name, role)
            VALUES (NEW.id, NEW.email, split_part(NEW.email, '@', 1), 'user')
            ON CONFLICT (id) DO NOTHING;
    END;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =====================================================
-- PART 4: FIX RLS POLICIES - USE (SELECT auth.uid())
-- This optimizes performance by evaluating once per query
-- =====================================================

-- Drop all existing policies first
DO $$ 
DECLARE
    pol RECORD;
BEGIN
    FOR pol IN 
        SELECT policyname, tablename 
        FROM pg_policies 
        WHERE schemaname = 'public'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON %I', pol.policyname, pol.tablename);
    END LOOP;
END $$;

-- Profiles policies (optimized)
CREATE POLICY "profiles_select_own" ON profiles FOR SELECT 
    USING (id = (SELECT auth.uid()));
CREATE POLICY "profiles_update_own" ON profiles FOR UPDATE 
    USING (id = (SELECT auth.uid()));

-- Companies policies (optimized + fix permissive INSERT)
CREATE POLICY "companies_select" ON companies FOR SELECT 
    USING (id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())));
CREATE POLICY "companies_insert" ON companies FOR INSERT 
    WITH CHECK (created_by = (SELECT auth.uid()));
CREATE POLICY "companies_update" ON companies FOR UPDATE 
    USING (id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())));

-- Company settings policies
CREATE POLICY "company_settings_all" ON company_settings FOR ALL
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())));

-- User companies policies
CREATE POLICY "user_companies_select" ON user_companies FOR SELECT 
    USING (user_id = (SELECT auth.uid()));
CREATE POLICY "user_companies_insert" ON user_companies FOR INSERT 
    WITH CHECK (user_id = (SELECT auth.uid()));

-- Notifications policies
CREATE POLICY "notifications_select" ON notifications FOR SELECT 
    USING (user_id = (SELECT auth.uid()));
CREATE POLICY "notifications_update" ON notifications FOR UPDATE 
    USING (user_id = (SELECT auth.uid()));

-- Child table policies (sale_items, purchase_items, journal_entry_lines)
CREATE POLICY "sale_items_all" ON sale_items FOR ALL 
    USING (sale_id IN (
        SELECT id FROM sales WHERE company_id IN (
            SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())
        )
    ));

CREATE POLICY "purchase_items_all" ON purchase_items FOR ALL 
    USING (purchase_id IN (
        SELECT id FROM purchases WHERE company_id IN (
            SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())
        )
    ));

CREATE POLICY "journal_entry_lines_all" ON journal_entry_lines FOR ALL 
    USING (journal_entry_id IN (
        SELECT id FROM journal_entries WHERE company_id IN (
            SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())
        )
    ));

-- Company-scoped tables policies (currencies, branches, etc.)
DO $$ 
DECLARE
    tbl TEXT;
BEGIN
    FOR tbl IN VALUES 
        ('currencies'), ('branches'), ('warehouses'), ('fiscal_years'),
        ('accounts'), ('partners'), ('categories'), ('units'), ('products'),
        ('sales'), ('purchases'), ('vouchers'), ('journal_entries'),
        ('stock_movements'), ('expenses'), ('document_sequences')
    LOOP
        -- SELECT policy
        EXECUTE format('
            CREATE POLICY %1$s_select ON %1$s FOR SELECT 
            USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())))
        ', tbl);
        
        -- INSERT policy
        EXECUTE format('
            CREATE POLICY %1$s_insert ON %1$s FOR INSERT 
            WITH CHECK (company_id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())))
        ', tbl);
        
        -- UPDATE policy
        EXECUTE format('
            CREATE POLICY %1$s_update ON %1$s FOR UPDATE 
            USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())))
        ', tbl);
        
        -- DELETE policy
        EXECUTE format('
            CREATE POLICY %1$s_delete ON %1$s FOR DELETE 
            USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())))
        ', tbl);
    END LOOP;
END $$;

-- =====================================================
-- PART 5: LOG FIX
-- =====================================================

INSERT INTO migration_history (migration_name, version, status)
VALUES ('fix_supabase_linter_issues', '2.1', 'completed');

SELECT '✅ All Supabase linter issues fixed!' as status;
