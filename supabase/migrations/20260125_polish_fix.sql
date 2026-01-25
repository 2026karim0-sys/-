-- =====================================================
-- POLISH FIX V2: Final Improvements (Fixed)
-- إصلاحات نهائية للتحسين
-- Date: 2026-01-25
-- =====================================================
-- Note: is_overdue and days_outstanding removed because
-- CURRENT_DATE is not immutable (changes daily)
-- Use views or functions for these instead
-- =====================================================

-- =====================================================
-- 1. FIX fiscal_years - Add UNIQUE constraint
-- =====================================================
CREATE UNIQUE INDEX IF NOT EXISTS idx_fiscal_years_name_unique 
    ON fiscal_years(company_id, name) WHERE deleted_at IS NULL;

-- =====================================================
-- 2. FIX payment_status - Better Logic for grand_total = 0
-- =====================================================

-- Drop and recreate with better logic
ALTER TABLE sales ADD COLUMN payment_status_v2 TEXT 
    GENERATED ALWAYS AS (
        CASE 
            WHEN COALESCE(grand_total, 0) <= 0 THEN 'n/a'
            WHEN COALESCE(paid_amount, 0) >= COALESCE(grand_total, 0) THEN 'paid'
            WHEN COALESCE(paid_amount, 0) > 0 THEN 'partial'
            ELSE 'unpaid'
        END
    ) STORED;
ALTER TABLE sales DROP COLUMN payment_status;
ALTER TABLE sales RENAME COLUMN payment_status_v2 TO payment_status;

ALTER TABLE purchases ADD COLUMN payment_status_v2 TEXT 
    GENERATED ALWAYS AS (
        CASE 
            WHEN COALESCE(grand_total, 0) <= 0 THEN 'n/a'
            WHEN COALESCE(paid_amount, 0) >= COALESCE(grand_total, 0) THEN 'paid'
            WHEN COALESCE(paid_amount, 0) > 0 THEN 'partial'
            ELSE 'unpaid'
        END
    ) STORED;
ALTER TABLE purchases DROP COLUMN payment_status;
ALTER TABLE purchases RENAME COLUMN payment_status_v2 TO payment_status;

-- =====================================================
-- 3. ADD display_name to partners for easy search
-- =====================================================
ALTER TABLE partners ADD COLUMN IF NOT EXISTS display_name TEXT 
    GENERATED ALWAYS AS (
        COALESCE(name_ar, name_en, '') || 
        CASE WHEN code IS NOT NULL AND code != '' THEN ' (' || code || ')' ELSE '' END
    ) STORED;

-- Index for search
CREATE INDEX IF NOT EXISTS idx_partners_display_name ON partners(company_id, display_name) WHERE deleted_at IS NULL;

-- =====================================================
-- 4. ADD search indexes on computed name columns
-- =====================================================
CREATE INDEX IF NOT EXISTS idx_products_name_search ON products(company_id, name) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_accounts_name_search ON accounts(company_id, name) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_categories_name_search ON categories(company_id, name) WHERE deleted_at IS NULL;

-- =====================================================
-- 5. ADD index on contacts name for search
-- =====================================================
CREATE INDEX IF NOT EXISTS idx_contacts_name_search ON contacts(company_id, name) WHERE is_active = true;

-- =====================================================
-- 6. CREATE VIEW for overdue invoices (instead of GENERATED)
-- =====================================================
CREATE OR REPLACE VIEW v_overdue_sales AS
SELECT 
    s.*,
    CURRENT_DATE > s.due_date AND s.remaining_amount > 0.01 AS is_overdue,
    GREATEST(CURRENT_DATE - s.due_date, 0) AS days_outstanding
FROM sales s
WHERE s.deleted_at IS NULL 
AND s.due_date IS NOT NULL;

CREATE OR REPLACE VIEW v_overdue_purchases AS
SELECT 
    p.*,
    CURRENT_DATE > p.due_date AND p.remaining_amount > 0.01 AS is_overdue,
    GREATEST(CURRENT_DATE - p.due_date, 0) AS days_outstanding
FROM purchases p
WHERE p.deleted_at IS NULL 
AND p.due_date IS NOT NULL;

-- =====================================================
-- 7. CREATE aging report helper function
-- =====================================================
CREATE OR REPLACE FUNCTION get_aging_bucket(days INTEGER)
RETURNS TEXT
IMMUTABLE
SET search_path = public
AS $$
BEGIN
    RETURN CASE 
        WHEN days <= 0 THEN 'Current'
        WHEN days BETWEEN 1 AND 30 THEN '1-30 days'
        WHEN days BETWEEN 31 AND 60 THEN '31-60 days'
        WHEN days BETWEEN 61 AND 90 THEN '61-90 days'
        ELSE '90+ days'
    END;
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- 8. ADD display_name to products
-- =====================================================
ALTER TABLE products ADD COLUMN IF NOT EXISTS display_name TEXT 
    GENERATED ALWAYS AS (
        COALESCE(name_ar, name_en, '') || 
        CASE WHEN sku IS NOT NULL AND sku != '' THEN ' [' || sku || ']' ELSE '' END
    ) STORED;

CREATE INDEX IF NOT EXISTS idx_products_display_name ON products(company_id, display_name) WHERE deleted_at IS NULL;

-- =====================================================
-- VERIFICATION
-- =====================================================
SELECT 'New GENERATED columns' as check_type,
       COUNT(*) as count
FROM pg_attribute a
JOIN pg_class c ON a.attrelid = c.oid
JOIN pg_namespace n ON c.relnamespace = n.oid
WHERE n.nspname = 'public' 
AND a.attgenerated = 's'
AND a.attnum > 0;

SELECT 'New Views' as check_type,
       COUNT(*) as count
FROM pg_views
WHERE schemaname = 'public' 
AND viewname LIKE 'v_overdue%';

-- Log migration
INSERT INTO migration_history (migration_name, version, status)
VALUES ('polish_fix_v2', '2.0', 'completed')
ON CONFLICT DO NOTHING;

SELECT '✅ Polish fixes V2 applied successfully!' as status;
