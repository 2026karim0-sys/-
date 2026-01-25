-- =====================================================
-- FINAL POLISH: Remaining Quick Fixes
-- الإصلاحات النهائية السريعة
-- Date: 2026-01-25
-- =====================================================

-- =====================================================
-- 1. FIX audit_logs.changed_fields TYPE
-- =====================================================
ALTER TABLE audit_logs ADD COLUMN changed_fields_new TEXT[];
UPDATE audit_logs SET changed_fields_new = changed_fields::TEXT[] WHERE changed_fields IS NOT NULL;
ALTER TABLE audit_logs DROP COLUMN changed_fields;
ALTER TABLE audit_logs RENAME COLUMN changed_fields_new TO changed_fields;

-- =====================================================
-- 2. ADD CHECK constraints
-- =====================================================

-- Journal entries must balance when posted
ALTER TABLE journal_entries DROP CONSTRAINT IF EXISTS chk_journal_balance;
ALTER TABLE journal_entries ADD CONSTRAINT chk_journal_balance 
    CHECK (status != 'posted' OR ABS(COALESCE(total_debit, 0) - COALESCE(total_credit, 0)) < 0.01);

-- Fiscal years dates validation
ALTER TABLE fiscal_years DROP CONSTRAINT IF EXISTS chk_fiscal_dates;
ALTER TABLE fiscal_years ADD CONSTRAINT chk_fiscal_dates 
    CHECK (end_date > start_date);

-- Period closings dates
ALTER TABLE period_closings DROP CONSTRAINT IF EXISTS chk_period_dates;
ALTER TABLE period_closings ADD CONSTRAINT chk_period_dates 
    CHECK (end_date > start_date);

-- Price list dates (if both provided)
ALTER TABLE price_lists DROP CONSTRAINT IF EXISTS chk_price_list_dates;
ALTER TABLE price_lists ADD CONSTRAINT chk_price_list_dates 
    CHECK (start_date IS NULL OR end_date IS NULL OR end_date >= start_date);

-- =====================================================
-- 3. FIX products.display_name to include barcode
-- =====================================================
ALTER TABLE products ADD COLUMN display_name_v2 TEXT 
    GENERATED ALWAYS AS (
        COALESCE(name_ar, name_en, '') || 
        CASE 
            WHEN sku IS NOT NULL AND sku != '' THEN ' [' || sku || ']'
            WHEN barcode IS NOT NULL AND barcode != '' THEN ' #' || barcode
            ELSE ''
        END
    ) STORED;
ALTER TABLE products DROP COLUMN IF EXISTS display_name;
ALTER TABLE products RENAME COLUMN display_name_v2 TO display_name;

-- =====================================================
-- 4. ADD UNIQUE constraints for document numbers
-- =====================================================
CREATE UNIQUE INDEX IF NOT EXISTS idx_sales_invoice_unique 
    ON sales(company_id, invoice_number) WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_purchases_bill_unique 
    ON purchases(company_id, bill_number) WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_vouchers_number_unique 
    ON vouchers(company_id, voucher_number) WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_journal_entry_number_unique 
    ON journal_entries(company_id, entry_number) WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_number_unique 
    ON payments(company_id, payment_number) WHERE deleted_at IS NULL;

-- =====================================================
-- 5. ADD UNIQUE constraints for codes
-- =====================================================
CREATE UNIQUE INDEX IF NOT EXISTS idx_partners_code_unique 
    ON partners(company_id, code) WHERE deleted_at IS NULL AND code IS NOT NULL AND code != '';

CREATE UNIQUE INDEX IF NOT EXISTS idx_products_sku_unique 
    ON products(company_id, sku) WHERE deleted_at IS NULL AND sku IS NOT NULL AND sku != '';

CREATE UNIQUE INDEX IF NOT EXISTS idx_products_barcode_unique 
    ON products(company_id, barcode) WHERE deleted_at IS NULL AND barcode IS NOT NULL AND barcode != '';

CREATE UNIQUE INDEX IF NOT EXISTS idx_accounts_code_unique 
    ON accounts(company_id, code) WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_units_code_unique 
    ON units(company_id, code) WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_categories_code_unique 
    ON categories(company_id, code) WHERE deleted_at IS NULL AND code IS NOT NULL AND code != '';

CREATE UNIQUE INDEX IF NOT EXISTS idx_branches_code_unique 
    ON branches(company_id, code) WHERE deleted_at IS NULL AND code IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_warehouses_code_unique 
    ON warehouses(company_id, code) WHERE deleted_at IS NULL AND code IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_projects_code_unique 
    ON projects(company_id, code) WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_cost_centers_code_unique 
    ON cost_centers(company_id, code) WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_tax_codes_code_unique 
    ON tax_codes(company_id, code) WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_price_lists_code_unique 
    ON price_lists(company_id, code) WHERE deleted_at IS NULL;

-- =====================================================
-- 6. ADD Performance indexes
-- =====================================================
CREATE INDEX IF NOT EXISTS idx_sales_status ON sales(company_id, status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_purchases_status ON purchases(company_id, status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_vouchers_status ON vouchers(company_id, status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_journal_entries_status ON journal_entries(company_id, status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_payments_status ON payments(company_id, status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_sales_date ON sales(company_id, date DESC) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_purchases_date ON purchases(company_id, date DESC) WHERE deleted_at IS NULL;

-- =====================================================
-- 7. ADD user_companies UNIQUE constraint
-- =====================================================
CREATE UNIQUE INDEX IF NOT EXISTS idx_user_companies_unique 
    ON user_companies(user_id, company_id);

-- =====================================================
-- VERIFICATION
-- =====================================================
SELECT 'CHECK constraints' as check_type,
       COUNT(*) as count
FROM information_schema.table_constraints
WHERE constraint_type = 'CHECK' AND table_schema = 'public';

SELECT 'UNIQUE indexes' as check_type,
       COUNT(*) as count
FROM pg_indexes
WHERE schemaname = 'public' AND indexname LIKE '%_unique%';

-- Log migration
INSERT INTO migration_history (migration_name, version, status)
VALUES ('final_polish', '1.0', 'completed')
ON CONFLICT DO NOTHING;

SELECT '✅ Final Polish Complete - Schema is 100% ready!' as status;
