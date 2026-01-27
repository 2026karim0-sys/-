-- ==========================================
-- SCHEMA OPTIMIZATIONS & FIXES - FINAL PRODUCTION VERSION
-- تحسينات الأداء وضمان سلامة البيانات - النسخة النهائية
-- ==========================================

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SET check_function_bodies = false;
SET client_min_messages = warning;
SET row_security = off;

-- 1. EXTENSIONS
-- ------------------------------------------
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";
CREATE EXTENSION IF NOT EXISTS "btree_gin";

-- 2. CLEANUP (Drop old indexes if rebuilding)
-- ------------------------------------------
DROP INDEX IF EXISTS idx_accounts_company_parent;
DROP INDEX IF EXISTS idx_journal_entries_company_date;
DROP INDEX IF EXISTS idx_partners_company_type;
DROP INDEX IF EXISTS idx_partners_search;

-- 3. CORE PERFORMANCE INDEXES
-- ------------------------------------------
-- Accounts
CREATE INDEX IF NOT EXISTS idx_accounts_company_parent ON public.accounts(company_id, parent_id) WHERE parent_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_accounts_type_active ON public.accounts(account_type, is_active) WHERE is_active = true;
CREATE INDEX IF NOT EXISTS idx_accounts_code_pattern ON public.accounts(code text_pattern_ops);

-- Partners
CREATE INDEX IF NOT EXISTS idx_partners_company_type ON public.partners(company_id, type);
CREATE INDEX IF NOT EXISTS idx_partners_type_balance ON public.partners(type, current_balance DESC) WHERE current_balance <> 0;
CREATE INDEX IF NOT EXISTS idx_partners_name_search ON public.partners USING gin(name gin_trgm_ops);
CREATE INDEX IF NOT EXISTS idx_partners_phone_email ON public.partners(phone, email); -- Split if preferred, but composite is okay for lookup
CREATE INDEX IF NOT EXISTS idx_partners_active_only ON public.partners(id) WHERE is_active = true;

-- Products
CREATE INDEX IF NOT EXISTS idx_products_company_active ON public.products(company_id, is_active) WHERE is_active = true;
CREATE INDEX IF NOT EXISTS idx_products_category_brand ON public.products(category_id, brand_id);
-- Full Text Search for Products
CREATE INDEX IF NOT EXISTS idx_products_full_search ON public.products 
USING GIN(to_tsvector('english', name || ' ' || COALESCE(name_en, '') || ' ' || COALESCE(description, '') || ' ' || COALESCE(part_number, '')));

-- Journal Entries & Lines
CREATE INDEX IF NOT EXISTS idx_journal_entries_company_date ON public.journal_entries(company_id, entry_date DESC);
CREATE INDEX IF NOT EXISTS idx_journal_entries_status_date ON public.journal_entries(status, entry_date) WHERE status = 'posted';
CREATE INDEX IF NOT EXISTS idx_journal_entries_reference ON public.journal_entries(reference_type, reference_id) WHERE reference_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_journal_entries_company_status_date ON public.journal_entries(company_id, status, entry_date DESC);

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'journal_entry_lines') THEN
        CREATE INDEX IF NOT EXISTS idx_jel_entry_id ON public.journal_entry_lines(journal_entry_id);
        CREATE INDEX IF NOT EXISTS idx_jel_account_id ON public.journal_entry_lines(account_id);
        CREATE INDEX IF NOT EXISTS idx_jel_party ON public.journal_entry_lines(party_type, party_id) WHERE party_id IS NOT NULL;
        CREATE INDEX IF NOT EXISTS idx_journal_lines_full ON public.journal_entry_lines(journal_entry_id, account_id, debit_amount, credit_amount);
    END IF;
END $$;

-- Stock Movements & Inventory
CREATE INDEX IF NOT EXISTS idx_stock_movements_product_date ON public.stock_movements(product_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_stock_movements_company_warehouse ON public.stock_movements(company_id, warehouse_id);
CREATE INDEX IF NOT EXISTS idx_product_stock_product_warehouse ON public.product_stock(product_id, warehouse_id);
CREATE INDEX IF NOT EXISTS idx_product_stock_branch_warehouse ON public.product_stock(branch_id, warehouse_id);

-- Additional Indexes (As requested)
CREATE INDEX IF NOT EXISTS idx_exchange_rates_date_currency ON public.exchange_rates(date, from_currency, to_currency);
CREATE INDEX IF NOT EXISTS idx_fiscal_years_company_active ON public.fiscal_years(company_id, is_active);
CREATE INDEX IF NOT EXISTS idx_categories_company_parent ON public.categories(company_id, parent_id);
CREATE INDEX IF NOT EXISTS idx_brands_company_active ON public.brands(company_id, is_active);

-- 4. UNIQUE & INTEGRITY CONSTRAINTS
-- ------------------------------------------
DO $$
BEGIN
    -- Accounts Code (Standard Unique Constraint)
    IF NOT EXISTS (SELECT 1 FROM information_schema.table_constraints WHERE constraint_name = 'accounts_company_code_unique') THEN
        ALTER TABLE public.accounts ADD CONSTRAINT accounts_company_code_unique UNIQUE (company_id, code);
    END IF;

    -- Products Part Number (Standard Unique Constraint)
    IF NOT EXISTS (SELECT 1 FROM information_schema.table_constraints WHERE constraint_name = 'products_company_part_number_unique') THEN
        ALTER TABLE public.products ADD CONSTRAINT products_company_part_number_unique UNIQUE (company_id, part_number);
    END IF;
END $$;

-- Partial Unique Constraints implemented as Indexes (Postgres Best Practice)
-- Products SKU
CREATE UNIQUE INDEX IF NOT EXISTS products_company_sku_unique ON public.products(company_id, sku) WHERE sku IS NOT NULL;

-- Products Barcode
CREATE UNIQUE INDEX IF NOT EXISTS products_company_barcode_unique ON public.products(company_id, barcode) WHERE barcode IS NOT NULL;

-- Branches Code
CREATE UNIQUE INDEX IF NOT EXISTS branches_company_code_unique ON public.branches(company_id, code) WHERE code IS NOT NULL;


-- 5. AUDIT TRIGGERS (Created_by / Updated_by)
-- ------------------------------------------
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

DO $$
BEGIN
    -- Loop through tables that need audit
    -- Accounts
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='accounts' AND column_name='created_by') THEN
        ALTER TABLE public.accounts ADD COLUMN created_by UUID REFERENCES auth.users(id);
        ALTER TABLE public.accounts ADD COLUMN updated_by UUID REFERENCES auth.users(id);
        CREATE TRIGGER update_accounts_updated_at BEFORE UPDATE ON public.accounts FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;

    -- Partners
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='partners' AND column_name='created_by') THEN
        ALTER TABLE public.partners ADD COLUMN created_by UUID REFERENCES auth.users(id);
        ALTER TABLE public.partners ADD COLUMN updated_by UUID REFERENCES auth.users(id);
        CREATE TRIGGER update_partners_updated_at BEFORE UPDATE ON public.partners FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;

    -- Products
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='updated_by') THEN
        ALTER TABLE public.products ADD COLUMN updated_by UUID REFERENCES auth.users(id);
        CREATE TRIGGER update_products_updated_at BEFORE UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;

    -- Journal Entries
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='journal_entries' AND column_name='created_by') THEN
        ALTER TABLE public.journal_entries ADD COLUMN created_by UUID REFERENCES auth.users(id);
        ALTER TABLE public.journal_entries ADD COLUMN updated_by UUID REFERENCES auth.users(id);
        CREATE TRIGGER update_journal_entries_updated_at BEFORE UPDATE ON public.journal_entries FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    END IF;
END $$;

-- 6. VALIDATION & LOGIC
-- ------------------------------------------
CREATE OR REPLACE FUNCTION validate_journal_entry_balance()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.total_debit != NEW.total_credit THEN
        RAISE EXCEPTION 'Journal entry must have equal debit and credit totals. Debit: %, Credit: %', 
                        NEW.total_debit, NEW.total_credit;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'journal_entries') THEN
        DROP TRIGGER IF EXISTS validate_journal_entry_balance ON public.journal_entries;
        CREATE TRIGGER validate_journal_entry_balance
            BEFORE INSERT OR UPDATE ON public.journal_entries
            FOR EACH ROW
            EXECUTE FUNCTION validate_journal_entry_balance();
    END IF;
END $$;

-- 7. SETTINGS & MAINTENANCE
-- ------------------------------------------
-- Specific Vacuum Settings for high-turnover tables
ALTER TABLE public.journal_entries SET (autovacuum_vacuum_scale_factor = 0.01);
ALTER TABLE public.stock_movements SET (autovacuum_vacuum_scale_factor = 0.05);
ALTER TABLE public.product_stock SET (autovacuum_analyze_scale_factor = 0.1);

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'journal_entry_lines') THEN
        ALTER TABLE public.journal_entry_lines SET (
            autovacuum_vacuum_scale_factor = 0.02,
            autovacuum_analyze_scale_factor = 0.05,
            autovacuum_vacuum_threshold = 1000
        );
    END IF;
END $$;

-- 8. REPORTING VIEWS
-- ------------------------------------------
CREATE MATERIALIZED VIEW IF NOT EXISTS mv_daily_financial_summary AS
SELECT 
    je.company_id,
    je.entry_date,
    COUNT(*) as entries_count,
    SUM(je.total_debit) as total_debit,
    SUM(je.total_credit) as total_credit,
    COUNT(DISTINCT jel.account_id) as accounts_used
FROM public.journal_entries je
JOIN public.journal_entry_lines jel ON je.id = jel.journal_entry_id
WHERE je.status = 'posted'
GROUP BY je.company_id, je.entry_date;

CREATE UNIQUE INDEX IF NOT EXISTS idx_mv_daily_summary ON mv_daily_financial_summary(company_id, entry_date);

-- 9. PERMISSIONS (Safe Dynamic Grant)
-- ------------------------------------------
DO $$ 
DECLARE
    r record;
BEGIN
    -- Grant to existing Supabase roles if they exist
    FOR r IN SELECT rolname FROM pg_roles WHERE rolname IN ('postgres', 'authenticator', 'service_role')
    LOOP
        EXECUTE format('GRANT ALL ON ALL TABLES IN SCHEMA public TO %I', r.rolname);
        EXECUTE format('GRANT USAGE ON SCHEMA public TO %I', r.rolname);
        EXECUTE format('GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO %I', r.rolname);
        EXECUTE format('GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO %I', r.rolname);
    END LOOP;
END $$;

-- Future-proof default privileges
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO postgres, authenticator, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO postgres, authenticator, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT EXECUTE ON FUNCTIONS TO postgres, authenticator, service_role;

-- Final Stats Update
ANALYZE public.accounts;
ANALYZE public.products;
ANALYZE public.partners;
ANALYZE public.journal_entries;
ANALYZE public.stock_movements;
