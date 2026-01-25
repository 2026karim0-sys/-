-- =====================================================
-- DIRECT FIX V2: Handle Materialized Views
-- إصلاح إجباري مع معالجة الـ Views
-- Date: 2026-01-25
-- =====================================================

-- =====================================================
-- STEP 0: DROP MATERIALIZED VIEWS (they depend on columns)
-- =====================================================
DROP MATERIALIZED VIEW IF EXISTS mv_sales_summary_daily CASCADE;
DROP MATERIALIZED VIEW IF EXISTS mv_purchases_summary_daily CASCADE;
DROP MATERIALIZED VIEW IF EXISTS mv_inventory_summary CASCADE;
DROP MATERIALIZED VIEW IF EXISTS mv_partner_balances CASCADE;

-- =====================================================
-- STEP 1: FIX sales.remaining_amount
-- =====================================================
ALTER TABLE sales ADD COLUMN remaining_amount_new NUMERIC(18,2) 
    GENERATED ALWAYS AS (GREATEST(COALESCE(grand_total, 0) - COALESCE(paid_amount, 0), 0)) STORED;
ALTER TABLE sales DROP COLUMN remaining_amount;
ALTER TABLE sales RENAME COLUMN remaining_amount_new TO remaining_amount;

-- =====================================================
-- STEP 2: FIX purchases.remaining_amount
-- =====================================================
ALTER TABLE purchases ADD COLUMN remaining_amount_new NUMERIC(18,2) 
    GENERATED ALWAYS AS (GREATEST(COALESCE(grand_total, 0) - COALESCE(paid_amount, 0), 0)) STORED;
ALTER TABLE purchases DROP COLUMN remaining_amount;
ALTER TABLE purchases RENAME COLUMN remaining_amount_new TO remaining_amount;

-- =====================================================
-- STEP 3: FIX sales.payment_status
-- =====================================================
ALTER TABLE sales ADD COLUMN payment_status_new TEXT 
    GENERATED ALWAYS AS (
        CASE 
            WHEN COALESCE(grand_total, 0) = 0 THEN 'paid'
            WHEN COALESCE(grand_total, 0) - COALESCE(paid_amount, 0) <= 0 THEN 'paid'
            WHEN COALESCE(paid_amount, 0) > 0 THEN 'partial'
            ELSE 'unpaid'
        END
    ) STORED;
ALTER TABLE sales DROP COLUMN payment_status;
ALTER TABLE sales RENAME COLUMN payment_status_new TO payment_status;

-- =====================================================
-- STEP 4: FIX purchases.payment_status
-- =====================================================
ALTER TABLE purchases ADD COLUMN payment_status_new TEXT 
    GENERATED ALWAYS AS (
        CASE 
            WHEN COALESCE(grand_total, 0) = 0 THEN 'paid'
            WHEN COALESCE(grand_total, 0) - COALESCE(paid_amount, 0) <= 0 THEN 'paid'
            WHEN COALESCE(paid_amount, 0) > 0 THEN 'partial'
            ELSE 'unpaid'
        END
    ) STORED;
ALTER TABLE purchases DROP COLUMN payment_status;
ALTER TABLE purchases RENAME COLUMN payment_status_new TO payment_status;

-- =====================================================
-- STEP 5: FIX accounts.name
-- =====================================================
ALTER TABLE accounts ADD COLUMN name_new TEXT 
    GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
ALTER TABLE accounts DROP COLUMN name;
ALTER TABLE accounts RENAME COLUMN name_new TO name;

-- =====================================================
-- STEP 6: FIX branches.name
-- =====================================================
ALTER TABLE branches ADD COLUMN name_new TEXT 
    GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
ALTER TABLE branches DROP COLUMN name;
ALTER TABLE branches RENAME COLUMN name_new TO name;

-- =====================================================
-- STEP 7: FIX categories.name
-- =====================================================
ALTER TABLE categories ADD COLUMN name_new TEXT 
    GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
ALTER TABLE categories DROP COLUMN name;
ALTER TABLE categories RENAME COLUMN name_new TO name;

-- =====================================================
-- STEP 8: FIX companies.name
-- =====================================================
ALTER TABLE companies ADD COLUMN name_new TEXT 
    GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
ALTER TABLE companies DROP COLUMN name;
ALTER TABLE companies RENAME COLUMN name_new TO name;

-- =====================================================
-- STEP 9: FIX currencies.name
-- =====================================================
ALTER TABLE currencies ADD COLUMN name_new TEXT 
    GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
ALTER TABLE currencies DROP COLUMN name;
ALTER TABLE currencies RENAME COLUMN name_new TO name;

-- =====================================================
-- STEP 10: FIX partners.name
-- =====================================================
ALTER TABLE partners ADD COLUMN name_new TEXT 
    GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
ALTER TABLE partners DROP COLUMN name;
ALTER TABLE partners RENAME COLUMN name_new TO name;

-- =====================================================
-- STEP 11: FIX products.name
-- =====================================================
ALTER TABLE products ADD COLUMN name_new TEXT 
    GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
ALTER TABLE products DROP COLUMN name;
ALTER TABLE products RENAME COLUMN name_new TO name;

-- =====================================================
-- STEP 12: FIX units.name
-- =====================================================
ALTER TABLE units ADD COLUMN name_new TEXT 
    GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
ALTER TABLE units DROP COLUMN name;
ALTER TABLE units RENAME COLUMN name_new TO name;

-- =====================================================
-- STEP 13: FIX warehouses.name
-- =====================================================
ALTER TABLE warehouses ADD COLUMN name_new TEXT 
    GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
ALTER TABLE warehouses DROP COLUMN name;
ALTER TABLE warehouses RENAME COLUMN name_new TO name;

-- =====================================================
-- STEP 14: FIX cost_centers.name
-- =====================================================
ALTER TABLE cost_centers ADD COLUMN name_new TEXT 
    GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
ALTER TABLE cost_centers DROP COLUMN name;
ALTER TABLE cost_centers RENAME COLUMN name_new TO name;

-- =====================================================
-- STEP 15: FIX price_lists.name
-- =====================================================
ALTER TABLE price_lists ADD COLUMN name_new TEXT 
    GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
ALTER TABLE price_lists DROP COLUMN name;
ALTER TABLE price_lists RENAME COLUMN name_new TO name;

-- =====================================================
-- STEP 16: FIX projects.name
-- =====================================================
ALTER TABLE projects ADD COLUMN name_new TEXT 
    GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
ALTER TABLE projects DROP COLUMN name;
ALTER TABLE projects RENAME COLUMN name_new TO name;

-- =====================================================
-- STEP 17: FIX tax_codes.name
-- =====================================================
ALTER TABLE tax_codes ADD COLUMN name_new TEXT 
    GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
ALTER TABLE tax_codes DROP COLUMN name;
ALTER TABLE tax_codes RENAME COLUMN name_new TO name;

-- =====================================================
-- STEP 18: FIX sale_items.tax_amount
-- =====================================================
ALTER TABLE sale_items ADD COLUMN tax_amount_new NUMERIC(18,2) 
    GENERATED ALWAYS AS (
        (COALESCE(quantity, 0) * COALESCE(unit_price, 0) - COALESCE(discount_amount, 0)) * COALESCE(tax_rate, 0) / 100
    ) STORED;
ALTER TABLE sale_items DROP COLUMN tax_amount;
ALTER TABLE sale_items RENAME COLUMN tax_amount_new TO tax_amount;

-- =====================================================
-- STEP 19: FIX sale_items.total
-- =====================================================
ALTER TABLE sale_items ADD COLUMN total_new NUMERIC(18,2) 
    GENERATED ALWAYS AS (
        (COALESCE(quantity, 0) * COALESCE(unit_price, 0) - COALESCE(discount_amount, 0)) * (1 + COALESCE(tax_rate, 0) / 100)
    ) STORED;
ALTER TABLE sale_items DROP COLUMN total;
ALTER TABLE sale_items RENAME COLUMN total_new TO total;

-- =====================================================
-- STEP 20: FIX purchase_items.tax_amount
-- =====================================================
ALTER TABLE purchase_items ADD COLUMN tax_amount_new NUMERIC(18,2) 
    GENERATED ALWAYS AS (
        COALESCE(quantity, 0) * COALESCE(cost_price, 0) * COALESCE(tax_rate, 0) / 100
    ) STORED;
ALTER TABLE purchase_items DROP COLUMN tax_amount;
ALTER TABLE purchase_items RENAME COLUMN tax_amount_new TO tax_amount;

-- =====================================================
-- STEP 21: FIX purchase_items.total
-- =====================================================
ALTER TABLE purchase_items ADD COLUMN total_new NUMERIC(18,2) 
    GENERATED ALWAYS AS (
        COALESCE(quantity, 0) * COALESCE(cost_price, 0) * (1 + COALESCE(tax_rate, 0) / 100)
    ) STORED;
ALTER TABLE purchase_items DROP COLUMN total;
ALTER TABLE purchase_items RENAME COLUMN total_new TO total;

-- =====================================================
-- STEP 22: FIX period_closings.net_income
-- =====================================================
ALTER TABLE period_closings ADD COLUMN net_income_new NUMERIC(18,2) 
    GENERATED ALWAYS AS (COALESCE(total_revenue, 0) - COALESCE(total_expenses, 0)) STORED;
ALTER TABLE period_closings DROP COLUMN net_income;
ALTER TABLE period_closings RENAME COLUMN net_income_new TO net_income;

-- =====================================================
-- STEP 23: FIX trial_balance_snapshots.is_balanced
-- =====================================================
ALTER TABLE trial_balance_snapshots ADD COLUMN is_balanced_new BOOLEAN 
    GENERATED ALWAYS AS (ABS(COALESCE(total_debit, 0) - COALESCE(total_credit, 0)) < 0.01) STORED;
ALTER TABLE trial_balance_snapshots DROP COLUMN is_balanced;
ALTER TABLE trial_balance_snapshots RENAME COLUMN is_balanced_new TO is_balanced;

-- =====================================================
-- STEP 24: FIX audit_logs.changed_fields
-- =====================================================
ALTER TABLE audit_logs ADD COLUMN changed_fields_new TEXT[];
UPDATE audit_logs SET changed_fields_new = changed_fields::TEXT[] WHERE changed_fields IS NOT NULL;
ALTER TABLE audit_logs DROP COLUMN changed_fields;
ALTER TABLE audit_logs RENAME COLUMN changed_fields_new TO changed_fields;

-- =====================================================
-- STEP 25: ADD CHECK CONSTRAINTS
-- =====================================================
ALTER TABLE journal_entries DROP CONSTRAINT IF EXISTS chk_journal_entries_balance;
ALTER TABLE journal_entries ADD CONSTRAINT chk_journal_entries_balance 
    CHECK (status != 'posted' OR ABS(COALESCE(total_debit, 0) - COALESCE(total_credit, 0)) < 0.01);

ALTER TABLE fiscal_years DROP CONSTRAINT IF EXISTS chk_fiscal_years_dates;
ALTER TABLE fiscal_years ADD CONSTRAINT chk_fiscal_years_dates CHECK (end_date > start_date);

-- =====================================================
-- STEP 26: ADD CASCADE CONSTRAINTS
-- =====================================================
ALTER TABLE sale_items DROP CONSTRAINT IF EXISTS sale_items_sale_id_fkey;
ALTER TABLE sale_items ADD CONSTRAINT sale_items_sale_id_fkey 
    FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE CASCADE;

ALTER TABLE purchase_items DROP CONSTRAINT IF EXISTS purchase_items_purchase_id_fkey;
ALTER TABLE purchase_items ADD CONSTRAINT purchase_items_purchase_id_fkey 
    FOREIGN KEY (purchase_id) REFERENCES purchases(id) ON DELETE CASCADE;

ALTER TABLE journal_entry_lines DROP CONSTRAINT IF EXISTS journal_entry_lines_journal_entry_id_fkey;
ALTER TABLE journal_entry_lines ADD CONSTRAINT journal_entry_lines_journal_entry_id_fkey 
    FOREIGN KEY (journal_entry_id) REFERENCES journal_entries(id) ON DELETE CASCADE;

ALTER TABLE price_list_items DROP CONSTRAINT IF EXISTS price_list_items_price_list_id_fkey;
ALTER TABLE price_list_items ADD CONSTRAINT price_list_items_price_list_id_fkey 
    FOREIGN KEY (price_list_id) REFERENCES price_lists(id) ON DELETE CASCADE;

-- =====================================================
-- STEP 27: RECREATE MATERIALIZED VIEWS
-- =====================================================

-- Sales Summary by Date
CREATE MATERIALIZED VIEW mv_sales_summary_daily AS
SELECT 
    s.company_id,
    s.date,
    COUNT(*) as invoice_count,
    SUM(s.subtotal) as total_subtotal,
    SUM(s.discount_total) as total_discount,
    SUM(s.tax_total) as total_tax,
    SUM(s.grand_total) as total_sales,
    SUM(s.paid_amount) as total_collected,
    SUM(s.remaining_amount) as total_receivable,
    COUNT(CASE WHEN s.status = 'posted' THEN 1 END) as posted_count,
    COUNT(CASE WHEN s.remaining_amount <= 0 THEN 1 END) as paid_count
FROM sales s
WHERE s.deleted_at IS NULL
GROUP BY s.company_id, s.date
WITH DATA;

CREATE UNIQUE INDEX idx_mv_sales_summary_daily ON mv_sales_summary_daily(company_id, date);

-- Purchases Summary by Date
CREATE MATERIALIZED VIEW mv_purchases_summary_daily AS
SELECT 
    p.company_id,
    p.date,
    COUNT(*) as bill_count,
    SUM(p.subtotal) as total_subtotal,
    SUM(p.discount_total) as total_discount,
    SUM(p.tax_total) as total_tax,
    SUM(p.grand_total) as total_purchases,
    SUM(p.paid_amount) as total_paid,
    SUM(p.remaining_amount) as total_payable
FROM purchases p
WHERE p.deleted_at IS NULL
GROUP BY p.company_id, p.date
WITH DATA;

CREATE UNIQUE INDEX idx_mv_purchases_summary_daily ON mv_purchases_summary_daily(company_id, date);

-- Inventory Summary
CREATE MATERIALIZED VIEW mv_inventory_summary AS
SELECT 
    p.company_id,
    p.category_id,
    c.name_ar as category_name,
    COUNT(*) as product_count,
    SUM(p.current_stock) as total_stock,
    SUM(p.current_stock * p.cost_price) as total_cost_value,
    SUM(p.current_stock * p.sale_price) as total_sale_value,
    COUNT(CASE WHEN p.current_stock <= p.min_quantity THEN 1 END) as low_stock_count,
    COUNT(CASE WHEN p.current_stock <= 0 THEN 1 END) as out_of_stock_count
FROM products p
LEFT JOIN categories c ON p.category_id = c.id
WHERE p.deleted_at IS NULL AND p.is_active = true AND p.track_inventory = true
GROUP BY p.company_id, p.category_id, c.name_ar
WITH DATA;

CREATE UNIQUE INDEX idx_mv_inventory_summary ON mv_inventory_summary(company_id, category_id);

-- Partner Balances Summary
CREATE MATERIALIZED VIEW mv_partner_balances AS
SELECT 
    p.company_id,
    p.type,
    COUNT(*) as partner_count,
    SUM(CASE WHEN p.current_balance > 0 THEN p.current_balance ELSE 0 END) as total_receivable,
    SUM(CASE WHEN p.current_balance < 0 THEN ABS(p.current_balance) ELSE 0 END) as total_payable,
    SUM(p.credit_limit) as total_credit_limit,
    COUNT(CASE WHEN p.current_balance > p.credit_limit AND p.credit_limit > 0 THEN 1 END) as over_limit_count
FROM partners p
WHERE p.deleted_at IS NULL AND p.is_active = true
GROUP BY p.company_id, p.type
WITH DATA;

CREATE UNIQUE INDEX idx_mv_partner_balances ON mv_partner_balances(company_id, type);

-- Function to refresh all views
CREATE OR REPLACE FUNCTION refresh_all_materialized_views()
RETURNS void
SET search_path = public
AS $$
BEGIN
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_sales_summary_daily;
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_purchases_summary_daily;
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_inventory_summary;
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_partner_balances;
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- VERIFICATION
-- =====================================================
SELECT 'Generated columns count' as check_type,
       COUNT(*) as count
FROM pg_attribute a
JOIN pg_class c ON a.attrelid = c.oid
JOIN pg_namespace n ON c.relnamespace = n.oid
WHERE n.nspname = 'public' 
AND a.attgenerated = 's'
AND a.attnum > 0;

SELECT 'Materialized views count' as check_type,
       COUNT(*) as count
FROM pg_matviews
WHERE schemaname = 'public';

-- Log migration
INSERT INTO migration_history (migration_name, version, status)
VALUES ('direct_fix_v2', '2.0', 'completed')
ON CONFLICT DO NOTHING;

SELECT '✅ ALL FIXES COMPLETE! Schema is now optimal!' as status;
