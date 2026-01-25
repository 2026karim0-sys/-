-- =====================================================
-- FIX SCHEMA MISMATCH - ADD MISSING COLUMNS & TABLES
-- Run after complete_schema_v2.sql
-- Date: 2026-01-25
-- =====================================================

-- =====================================================
-- 1. ADD MISSING COLUMNS TO user_companies
-- =====================================================

-- Add is_owner column (frontend expects this)
ALTER TABLE user_companies ADD COLUMN IF NOT EXISTS is_owner BOOLEAN DEFAULT false;

-- Add is_active column (frontend expects this)
ALTER TABLE user_companies ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT true;

-- Update existing records: set is_owner = true where role = 'owner'
UPDATE user_companies SET is_owner = true WHERE role = 'owner';

-- =====================================================
-- 2. CREATE exchange_rates TABLE
-- =====================================================

CREATE TABLE IF NOT EXISTS exchange_rates (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    from_currency TEXT NOT NULL DEFAULT 'SAR',
    to_currency TEXT NOT NULL,
    rate NUMERIC(18, 6) NOT NULL,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    source TEXT DEFAULT 'manual',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, from_currency, to_currency, date)
);

-- Enable RLS
ALTER TABLE exchange_rates ENABLE ROW LEVEL SECURITY;

-- RLS Policies (optimized)
CREATE POLICY "exchange_rates_select" ON exchange_rates FOR SELECT 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())));
CREATE POLICY "exchange_rates_insert" ON exchange_rates FOR INSERT 
    WITH CHECK (company_id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())));
CREATE POLICY "exchange_rates_update" ON exchange_rates FOR UPDATE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())));
CREATE POLICY "exchange_rates_delete" ON exchange_rates FOR DELETE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())));

-- Index
CREATE INDEX IF NOT EXISTS idx_exchange_rates_company_date ON exchange_rates(company_id, date DESC);

-- =====================================================
-- 3. INSERT DEFAULT EXCHANGE RATES FOR EXISTING COMPANIES
-- =====================================================

INSERT INTO exchange_rates (company_id, from_currency, to_currency, rate, date)
SELECT 
    c.id,
    'SAR',
    'USD',
    0.27,
    CURRENT_DATE
FROM companies c
WHERE NOT EXISTS (
    SELECT 1 FROM exchange_rates er 
    WHERE er.company_id = c.id AND er.to_currency = 'USD'
)
ON CONFLICT DO NOTHING;

INSERT INTO exchange_rates (company_id, from_currency, to_currency, rate, date)
SELECT 
    c.id,
    'SAR',
    'YER',
    66.67,
    CURRENT_DATE
FROM companies c
WHERE NOT EXISTS (
    SELECT 1 FROM exchange_rates er 
    WHERE er.company_id = c.id AND er.to_currency = 'YER'
)
ON CONFLICT DO NOTHING;

-- =====================================================
-- 4. UPDATE handle_new_user TO CREATE EXCHANGE RATES
-- =====================================================

CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER 
SET search_path = public
AS $$
DECLARE
    new_company_id UUID;
    new_branch_id UUID;
    new_warehouse_id UUID;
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
        VALUES ('شركتي', 'My Company', NEW.id)
        RETURNING id INTO new_company_id;
        
        -- 3. Create Company Settings
        INSERT INTO company_settings (company_id)
        VALUES (new_company_id);
        
        -- 4. Link User to Company (with is_owner and is_active)
        INSERT INTO user_companies (user_id, company_id, role, is_default, is_owner, is_active)
        VALUES (NEW.id, new_company_id, 'owner', true, true, true)
        ON CONFLICT (user_id, company_id) DO NOTHING;
        
        -- 5. Create Default Currencies
        INSERT INTO currencies (company_id, code, name_ar, name_en, symbol, exchange_rate, is_base) VALUES
        (new_company_id, 'SAR', 'ريال سعودي', 'Saudi Riyal', 'ر.س', 1, true),
        (new_company_id, 'USD', 'دولار أمريكي', 'US Dollar', '$', 3.75, false),
        (new_company_id, 'YER', 'ريال يمني', 'Yemeni Rial', '﷼', 0.015, false)
        ON CONFLICT (company_id, code) DO NOTHING;
        
        -- 6. Create Default Exchange Rates
        INSERT INTO exchange_rates (company_id, from_currency, to_currency, rate, date) VALUES
        (new_company_id, 'SAR', 'USD', 0.27, CURRENT_DATE),
        (new_company_id, 'SAR', 'YER', 66.67, CURRENT_DATE)
        ON CONFLICT DO NOTHING;
        
        -- 7. Create Default Branch
        INSERT INTO branches (company_id, code, name_ar, name_en, is_main)
        VALUES (new_company_id, 'MAIN', 'الفرع الرئيسي', 'Main Branch', true)
        RETURNING id INTO new_branch_id;
        
        -- 8. Create Default Warehouse
        INSERT INTO warehouses (company_id, branch_id, code, name_ar, name_en, is_main)
        VALUES (new_company_id, new_branch_id, 'WH-001', 'المستودع الرئيسي', 'Main Warehouse', true)
        RETURNING id INTO new_warehouse_id;
        
        -- 9. Update Company Settings with defaults
        UPDATE company_settings 
        SET default_warehouse_id = new_warehouse_id, default_branch_id = new_branch_id
        WHERE company_id = new_company_id;
        
        -- 10. Create Fiscal Year
        INSERT INTO fiscal_years (company_id, name, start_date, end_date, is_current)
        VALUES (new_company_id, current_year::TEXT, make_date(current_year, 1, 1), make_date(current_year, 12, 31), true);
        
        -- 11. Create Default Chart of Accounts
        INSERT INTO accounts (company_id, account_type_id, code, name_ar, name_en, is_system, level) VALUES
        (new_company_id, (SELECT id FROM account_types WHERE code = '1'), '1', 'الأصول', 'Assets', true, 1),
        (new_company_id, (SELECT id FROM account_types WHERE code = '2'), '2', 'الخصوم', 'Liabilities', true, 1),
        (new_company_id, (SELECT id FROM account_types WHERE code = '3'), '3', 'حقوق الملكية', 'Equity', true, 1),
        (new_company_id, (SELECT id FROM account_types WHERE code = '4'), '4', 'الإيرادات', 'Revenue', true, 1),
        (new_company_id, (SELECT id FROM account_types WHERE code = '5'), '5', 'المصروفات', 'Expenses', true, 1);
        
        -- 12. Create Default Unit
        INSERT INTO units (company_id, code, name_ar, name_en)
        VALUES (new_company_id, 'PCS', 'قطعة', 'Piece')
        ON CONFLICT (company_id, code) DO NOTHING;
        
        -- 13. Initialize Document Sequences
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
-- 5. UPDATE EXISTING user_companies RECORDS
-- =====================================================

UPDATE user_companies 
SET is_owner = (role = 'owner'), 
    is_active = true 
WHERE is_owner IS NULL OR is_active IS NULL;

-- =====================================================
-- DONE
-- =====================================================

SELECT '✅ Schema mismatch fixed! Added is_owner, is_active, and exchange_rates table.' as status;
