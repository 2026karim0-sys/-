-- =====================================================
-- ROLLBACK SCRIPT: ALL PHASES
-- Date: 2026-01-25
-- =====================================================
-- USE WITH CAUTION: This will remove all Phase 1-4 changes
-- Run in reverse order if needed
-- =====================================================

-- Start transaction for safety
BEGIN;

-- =====================================================
-- ROLLBACK PHASE 5: Additional Fixes
-- =====================================================

-- Drop materialized views
DROP MATERIALIZED VIEW IF EXISTS mv_partner_balances;
DROP MATERIALIZED VIEW IF EXISTS mv_inventory_summary;
DROP MATERIALIZED VIEW IF EXISTS mv_purchases_summary_daily;
DROP MATERIALIZED VIEW IF EXISTS mv_sales_summary_daily;

-- Drop function
DROP FUNCTION IF EXISTS refresh_all_materialized_views(UUID);

-- Drop tables
DROP TABLE IF EXISTS addresses CASCADE;
DROP TABLE IF EXISTS contacts CASCADE;

-- Revert remaining_amount to DEFAULT (if needed - optional)
-- ALTER TABLE sales DROP COLUMN IF EXISTS remaining_amount;
-- ALTER TABLE sales ADD COLUMN remaining_amount NUMERIC(18,2) DEFAULT 0;

-- Remove date constraints  
ALTER TABLE sales DROP CONSTRAINT IF EXISTS chk_sales_date_reasonable;
ALTER TABLE purchases DROP CONSTRAINT IF EXISTS chk_purchases_date_reasonable;

-- =====================================================
-- ROLLBACK PHASE 4: Business Logic
-- =====================================================

-- Drop computed columns
ALTER TABLE sales DROP COLUMN IF EXISTS payment_status;
ALTER TABLE sales DROP COLUMN IF EXISTS overdue_days;
ALTER TABLE purchases DROP COLUMN IF EXISTS payment_status;
ALTER TABLE purchases DROP COLUMN IF EXISTS overdue_days;

-- Drop project/cost center references
ALTER TABLE sales DROP COLUMN IF EXISTS project_id;
ALTER TABLE sales DROP COLUMN IF EXISTS cost_center_id;
ALTER TABLE purchases DROP COLUMN IF EXISTS project_id;
ALTER TABLE purchases DROP COLUMN IF EXISTS cost_center_id;
ALTER TABLE expenses DROP COLUMN IF EXISTS project_id;
ALTER TABLE expenses DROP COLUMN IF EXISTS cost_center_id;
ALTER TABLE journal_entries DROP COLUMN IF EXISTS project_id;
ALTER TABLE journal_entries DROP COLUMN IF EXISTS cost_center_id;
ALTER TABLE journal_entry_lines DROP COLUMN IF EXISTS project_id;
ALTER TABLE journal_entry_lines DROP COLUMN IF EXISTS cost_center_id;
ALTER TABLE vouchers DROP COLUMN IF EXISTS project_id;
ALTER TABLE vouchers DROP COLUMN IF EXISTS cost_center_id;

-- Drop tables
DROP TABLE IF EXISTS user_permissions CASCADE;
DROP TABLE IF EXISTS cost_centers CASCADE;
DROP TABLE IF EXISTS projects CASCADE;

-- =====================================================
-- ROLLBACK PHASE 3: Accounting
-- =====================================================

-- Drop triggers
DROP TRIGGER IF EXISTS trg_update_account_balance ON journal_entry_lines;

-- Drop functions
DROP FUNCTION IF EXISTS create_sale_journal_entry(UUID);
DROP FUNCTION IF EXISTS update_account_balance_from_journal();
DROP FUNCTION IF EXISTS generate_trial_balance_snapshot(UUID, DATE, TEXT, UUID, UUID);

-- Drop tables
DROP TABLE IF EXISTS account_balance_history CASCADE;
DROP TABLE IF EXISTS trial_balance_snapshots CASCADE;

-- =====================================================
-- ROLLBACK PHASE 2: New Tables
-- =====================================================

-- Drop tax_code references from products
ALTER TABLE products DROP COLUMN IF EXISTS tax_code_id;
ALTER TABLE sale_items DROP COLUMN IF EXISTS tax_code_id;
ALTER TABLE purchase_items DROP COLUMN IF EXISTS tax_code_id;

-- Drop functions
DROP FUNCTION IF EXISTS create_default_tax_codes(UUID);

-- Drop tables
DROP TABLE IF EXISTS period_closings CASCADE;
DROP TABLE IF EXISTS tax_codes CASCADE;
DROP TABLE IF EXISTS price_list_items CASCADE;
DROP TABLE IF EXISTS price_lists CASCADE;
DROP TABLE IF EXISTS payments CASCADE;

-- =====================================================
-- ROLLBACK PHASE 1: Indexes & Constraints
-- =====================================================

-- Drop soft-delete cascade helper
DROP FUNCTION IF EXISTS cascade_soft_delete();

-- Drop columns from user_companies (if we added them)
-- ALTER TABLE user_companies DROP COLUMN IF EXISTS is_owner;
-- ALTER TABLE user_companies DROP COLUMN IF EXISTS is_active;

-- Drop indexes (selective - only new ones)
DROP INDEX IF EXISTS idx_sales_status_date;
DROP INDEX IF EXISTS idx_purchases_status_date;
DROP INDEX IF EXISTS idx_journal_entries_date_range;
DROP INDEX IF EXISTS idx_partners_name_search;
DROP INDEX IF EXISTS idx_products_low_stock;
DROP INDEX IF EXISTS idx_vouchers_partner;
DROP INDEX IF EXISTS idx_stock_movements_reference;
DROP INDEX IF EXISTS idx_expenses_category_date;
DROP INDEX IF EXISTS idx_fiscal_years_current;
DROP INDEX IF EXISTS idx_accounts_hierarchy;
DROP INDEX IF EXISTS idx_exchange_rates_latest;

-- Drop unique indexes
DROP INDEX IF EXISTS idx_partners_code_unique;
DROP INDEX IF EXISTS idx_units_code_unique;
DROP INDEX IF EXISTS idx_categories_code_unique;
DROP INDEX IF EXISTS idx_branches_code_unique;
DROP INDEX IF EXISTS idx_warehouses_code_unique;
DROP INDEX IF EXISTS idx_accounts_code_unique_sd;
DROP INDEX IF EXISTS idx_products_sku_unique;
DROP INDEX IF EXISTS idx_products_barcode_unique;

-- Drop composite indexes
DROP INDEX IF EXISTS idx_partners_balance;
DROP INDEX IF EXISTS idx_sales_overdue;
DROP INDEX IF EXISTS idx_purchases_overdue;

-- =====================================================
-- REMOVE MIGRATION HISTORY
-- =====================================================

DELETE FROM migration_history WHERE migration_name IN (
    'phase1_performance',
    'phase2_new_tables', 
    'phase3_accounting',
    'phase4_business',
    'phase5_additional_fixes'
);

COMMIT;

SELECT '⚠️ ROLLBACK COMPLETE: All Phase 1-4 changes have been reverted!' as status;
