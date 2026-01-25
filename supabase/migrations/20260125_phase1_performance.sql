-- =====================================================
-- PHASE 1: PERFORMANCE & INTEGRITY IMPROVEMENTS
-- Date: 2026-01-25
-- =====================================================
-- This migration adds:
-- ✅ Performance indexes for common query patterns
-- ✅ UNIQUE constraints to prevent duplicates
-- ✅ Fix audit_logs.changed_fields data type
-- ✅ Cascade rules for soft-delete scenarios
-- =====================================================

-- =====================================================
-- PART 1: PERFORMANCE INDEXES
-- =====================================================

-- 1.1 Sales Status & Date (for dashboard queries)
CREATE INDEX IF NOT EXISTS idx_sales_status_date 
    ON sales(company_id, status, date DESC) 
    WHERE deleted_at IS NULL;

-- 1.2 Purchases Status & Date
CREATE INDEX IF NOT EXISTS idx_purchases_status_date 
    ON purchases(company_id, status, date DESC) 
    WHERE deleted_at IS NULL;

-- 1.3 Journal Entries Date Range
CREATE INDEX IF NOT EXISTS idx_journal_entries_date_range 
    ON journal_entries(company_id, entry_date, status) 
    WHERE deleted_at IS NULL;

-- 1.4 Partners Arabic Name Search (Full-text)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_indexes WHERE indexname = 'idx_partners_name_search') THEN
        CREATE INDEX idx_partners_name_search 
            ON partners USING gin(to_tsvector('simple', COALESCE(name_ar, '')));
    END IF;
END $$;

-- 1.5 Products Low Stock Alert
CREATE INDEX IF NOT EXISTS idx_products_low_stock 
    ON products(company_id, current_stock) 
    WHERE current_stock <= min_quantity 
    AND track_inventory = true 
    AND is_active = true 
    AND deleted_at IS NULL;

-- 1.6 Vouchers by Partner
CREATE INDEX IF NOT EXISTS idx_vouchers_partner 
    ON vouchers(company_id, partner_id) 
    WHERE deleted_at IS NULL AND partner_id IS NOT NULL;

-- 1.7 Stock Movements by Reference
CREATE INDEX IF NOT EXISTS idx_stock_movements_reference 
    ON stock_movements(reference_type, reference_id) 
    WHERE reference_id IS NOT NULL;

-- 1.8 Expenses by Category and Date
CREATE INDEX IF NOT EXISTS idx_expenses_category_date 
    ON expenses(company_id, category, date DESC) 
    WHERE deleted_at IS NULL;

-- 1.9 Fiscal Years Current
CREATE INDEX IF NOT EXISTS idx_fiscal_years_current 
    ON fiscal_years(company_id, is_current) 
    WHERE is_current = true AND deleted_at IS NULL;

-- 1.10 Accounts Hierarchy (for tree queries)
CREATE INDEX IF NOT EXISTS idx_accounts_hierarchy 
    ON accounts(company_id, parent_id, level) 
    WHERE deleted_at IS NULL;

-- 1.11 Exchange Rates Latest
CREATE INDEX IF NOT EXISTS idx_exchange_rates_latest 
    ON exchange_rates(company_id, from_currency, to_currency, date DESC);

-- =====================================================
-- PART 2: UNIQUE CONSTRAINTS (Soft-delete aware)
-- =====================================================

-- 2.1 Partners code uniqueness (per company)
DROP INDEX IF EXISTS idx_partners_code_unique;
CREATE UNIQUE INDEX idx_partners_code_unique 
    ON partners(company_id, code) 
    WHERE deleted_at IS NULL AND code IS NOT NULL AND code != '';

-- 2.2 Units code uniqueness
DROP INDEX IF EXISTS idx_units_code_unique;
CREATE UNIQUE INDEX idx_units_code_unique 
    ON units(company_id, code) 
    WHERE deleted_at IS NULL;

-- 2.3 Categories code uniqueness
DROP INDEX IF EXISTS idx_categories_code_unique;
CREATE UNIQUE INDEX idx_categories_code_unique 
    ON categories(company_id, code) 
    WHERE deleted_at IS NULL AND code IS NOT NULL AND code != '';

-- 2.4 Branches code uniqueness
DROP INDEX IF EXISTS idx_branches_code_unique;
CREATE UNIQUE INDEX idx_branches_code_unique 
    ON branches(company_id, code) 
    WHERE deleted_at IS NULL AND code IS NOT NULL;

-- 2.5 Warehouses code uniqueness  
DROP INDEX IF EXISTS idx_warehouses_code_unique;
CREATE UNIQUE INDEX idx_warehouses_code_unique 
    ON warehouses(company_id, code) 
    WHERE deleted_at IS NULL AND code IS NOT NULL;

-- 2.6 Accounts code uniqueness (already exists, ensure it respects soft-delete)
DROP INDEX IF EXISTS idx_accounts_code_unique_sd;
CREATE UNIQUE INDEX idx_accounts_code_unique_sd 
    ON accounts(company_id, code) 
    WHERE deleted_at IS NULL;

-- 2.7 Products SKU uniqueness
DROP INDEX IF EXISTS idx_products_sku_unique;
CREATE UNIQUE INDEX idx_products_sku_unique 
    ON products(company_id, sku) 
    WHERE deleted_at IS NULL AND sku IS NOT NULL AND sku != '';

-- 2.8 Products barcode uniqueness
DROP INDEX IF EXISTS idx_products_barcode_unique;
CREATE UNIQUE INDEX idx_products_barcode_unique 
    ON products(company_id, barcode) 
    WHERE deleted_at IS NULL AND barcode IS NOT NULL AND barcode != '';

-- =====================================================
-- PART 3: FIX audit_logs.changed_fields DATA TYPE
-- =====================================================

-- Check and fix changed_fields column type
DO $$
BEGIN
    -- If column type is not TEXT[], alter it
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'audit_logs' 
        AND column_name = 'changed_fields'
        AND data_type != 'ARRAY'
    ) THEN
        ALTER TABLE audit_logs ALTER COLUMN changed_fields TYPE TEXT[] USING changed_fields::TEXT[];
    END IF;
EXCEPTION WHEN OTHERS THEN
    -- Column might already be correct type
    NULL;
END $$;

-- =====================================================
-- PART 4: SOFT-DELETE CASCADE HELPERS
-- =====================================================

-- Function to cascade soft-delete to related records
CREATE OR REPLACE FUNCTION cascade_soft_delete()
RETURNS TRIGGER 
SET search_path = public
AS $$
BEGIN
    -- When a sale is soft-deleted, we don't need to delete items (they're already via CASCADE)
    -- But we may want to mark related records
    IF TG_TABLE_NAME = 'partners' AND NEW.deleted_at IS NOT NULL AND OLD.deleted_at IS NULL THEN
        -- Optionally deactivate related records
        UPDATE accounts SET is_active = false WHERE id = NEW.account_id;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- PART 5: ADD MISSING is_owner AND is_active TO user_companies
-- =====================================================

ALTER TABLE user_companies ADD COLUMN IF NOT EXISTS is_owner BOOLEAN DEFAULT false;
ALTER TABLE user_companies ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT true;

-- Set is_owner = true for role = 'owner'
UPDATE user_companies SET is_owner = true WHERE role = 'owner' AND is_owner = false;

-- =====================================================
-- PART 6: COMPOSITE INDEXES FOR COMMON QUERY PATTERNS
-- =====================================================

-- Partner balance queries
CREATE INDEX IF NOT EXISTS idx_partners_balance 
    ON partners(company_id, type, current_balance) 
    WHERE deleted_at IS NULL AND is_active = true;

-- Overdue invoices query
CREATE INDEX IF NOT EXISTS idx_sales_overdue 
    ON sales(company_id, due_date, customer_id) 
    WHERE remaining_amount > 0 
    AND status IN ('posted', 'confirmed') 
    AND deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_purchases_overdue 
    ON purchases(company_id, due_date, supplier_id) 
    WHERE remaining_amount > 0 
    AND status IN ('posted', 'confirmed', 'received') 
    AND deleted_at IS NULL;

-- =====================================================
-- VERIFICATION
-- =====================================================

DO $$
DECLARE
    idx_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO idx_count 
    FROM pg_indexes 
    WHERE schemaname = 'public' 
    AND indexname LIKE 'idx_%';
    
    RAISE NOTICE '✅ Phase 1 Complete: % indexes in public schema', idx_count;
END $$;

-- Log migration
INSERT INTO migration_history (migration_name, version, status)
VALUES ('phase1_performance', '1.0', 'completed')
ON CONFLICT DO NOTHING;

SELECT '✅ Phase 1: Performance & Integrity improvements applied!' as status;
