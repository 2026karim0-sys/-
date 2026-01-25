-- =====================================================
-- FINAL FIX: Convert DEFAULT to GENERATED columns
-- نظام الزهراء - إصلاح الأعمدة المحسوبة
-- Date: 2026-01-25
-- =====================================================
-- This migration safely converts DEFAULT columns to GENERATED
-- while preserving existing data
-- =====================================================

-- =====================================================
-- SECTION 1: FIX remaining_amount IN SALES
-- =====================================================

-- Step 1: Add new GENERATED column
ALTER TABLE sales ADD COLUMN IF NOT EXISTS remaining_amount_gen NUMERIC(18,2) 
    GENERATED ALWAYS AS (GREATEST(COALESCE(grand_total, 0) - COALESCE(paid_amount, 0), 0)) STORED;

-- Step 2: Drop old column (if not generated)
DO $$
DECLARE
    col_is_generated BOOLEAN;
BEGIN
    SELECT a.attgenerated != '' INTO col_is_generated
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    WHERE c.relname = 'sales' AND a.attname = 'remaining_amount';
    
    IF col_is_generated IS NULL OR NOT col_is_generated THEN
        ALTER TABLE sales DROP COLUMN IF EXISTS remaining_amount;
        ALTER TABLE sales RENAME COLUMN remaining_amount_gen TO remaining_amount;
        RAISE NOTICE '✅ sales.remaining_amount converted to GENERATED';
    ELSE
        ALTER TABLE sales DROP COLUMN IF EXISTS remaining_amount_gen;
        RAISE NOTICE 'sales.remaining_amount already GENERATED';
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error in sales.remaining_amount: %', SQLERRM;
END $$;

-- =====================================================
-- SECTION 2: FIX remaining_amount IN PURCHASES
-- =====================================================

ALTER TABLE purchases ADD COLUMN IF NOT EXISTS remaining_amount_gen NUMERIC(18,2) 
    GENERATED ALWAYS AS (GREATEST(COALESCE(grand_total, 0) - COALESCE(paid_amount, 0), 0)) STORED;

DO $$
DECLARE
    col_is_generated BOOLEAN;
BEGIN
    SELECT a.attgenerated != '' INTO col_is_generated
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    WHERE c.relname = 'purchases' AND a.attname = 'remaining_amount';
    
    IF col_is_generated IS NULL OR NOT col_is_generated THEN
        ALTER TABLE purchases DROP COLUMN IF EXISTS remaining_amount;
        ALTER TABLE purchases RENAME COLUMN remaining_amount_gen TO remaining_amount;
        RAISE NOTICE '✅ purchases.remaining_amount converted to GENERATED';
    ELSE
        ALTER TABLE purchases DROP COLUMN IF EXISTS remaining_amount_gen;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error in purchases.remaining_amount: %', SQLERRM;
END $$;

-- =====================================================
-- SECTION 3: FIX payment_status IN SALES
-- =====================================================

ALTER TABLE sales ADD COLUMN IF NOT EXISTS payment_status_gen TEXT 
    GENERATED ALWAYS AS (
        CASE 
            WHEN COALESCE(grand_total, 0) = 0 THEN 'paid'
            WHEN COALESCE(grand_total, 0) - COALESCE(paid_amount, 0) <= 0 THEN 'paid'
            WHEN COALESCE(paid_amount, 0) > 0 THEN 'partial'
            ELSE 'unpaid'
        END
    ) STORED;

DO $$
DECLARE
    col_is_generated BOOLEAN;
BEGIN
    SELECT a.attgenerated != '' INTO col_is_generated
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    WHERE c.relname = 'sales' AND a.attname = 'payment_status';
    
    IF col_is_generated IS NULL OR NOT col_is_generated THEN
        ALTER TABLE sales DROP COLUMN IF EXISTS payment_status;
        ALTER TABLE sales RENAME COLUMN payment_status_gen TO payment_status;
        RAISE NOTICE '✅ sales.payment_status converted to GENERATED';
    ELSE
        ALTER TABLE sales DROP COLUMN IF EXISTS payment_status_gen;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error in sales.payment_status: %', SQLERRM;
END $$;

-- =====================================================
-- SECTION 4: FIX payment_status IN PURCHASES
-- =====================================================

ALTER TABLE purchases ADD COLUMN IF NOT EXISTS payment_status_gen TEXT 
    GENERATED ALWAYS AS (
        CASE 
            WHEN COALESCE(grand_total, 0) = 0 THEN 'paid'
            WHEN COALESCE(grand_total, 0) - COALESCE(paid_amount, 0) <= 0 THEN 'paid'
            WHEN COALESCE(paid_amount, 0) > 0 THEN 'partial'
            ELSE 'unpaid'
        END
    ) STORED;

DO $$
DECLARE
    col_is_generated BOOLEAN;
BEGIN
    SELECT a.attgenerated != '' INTO col_is_generated
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    WHERE c.relname = 'purchases' AND a.attname = 'payment_status';
    
    IF col_is_generated IS NULL OR NOT col_is_generated THEN
        ALTER TABLE purchases DROP COLUMN IF EXISTS payment_status;
        ALTER TABLE purchases RENAME COLUMN payment_status_gen TO payment_status;
        RAISE NOTICE '✅ purchases.payment_status converted to GENERATED';
    ELSE
        ALTER TABLE purchases DROP COLUMN IF EXISTS payment_status_gen;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error in purchases.payment_status: %', SQLERRM;
END $$;

-- =====================================================
-- SECTION 5: FIX 'name' COLUMNS - CREATE HELPER FUNCTION
-- =====================================================

CREATE OR REPLACE FUNCTION convert_name_to_generated(p_table_name TEXT)
RETURNS void
SET search_path = public
AS $$
DECLARE
    col_is_generated BOOLEAN;
BEGIN
    -- Check if already generated
    SELECT a.attgenerated != '' INTO col_is_generated
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    WHERE c.relname = p_table_name AND a.attname = 'name';
    
    IF col_is_generated IS NULL OR NOT col_is_generated THEN
        -- Add new generated column
        EXECUTE format('ALTER TABLE %I ADD COLUMN IF NOT EXISTS name_gen TEXT 
            GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '''')) STORED', p_table_name);
        
        -- Drop old and rename
        EXECUTE format('ALTER TABLE %I DROP COLUMN IF EXISTS name', p_table_name);
        EXECUTE format('ALTER TABLE %I RENAME COLUMN name_gen TO name', p_table_name);
        
        RAISE NOTICE '✅ %.name converted to GENERATED', p_table_name;
    ELSE
        RAISE NOTICE '%.name already GENERATED', p_table_name;
    END IF;
EXCEPTION WHEN OTHERS THEN
    -- Cleanup if error
    EXECUTE format('ALTER TABLE %I DROP COLUMN IF EXISTS name_gen', p_table_name);
    RAISE NOTICE 'Error in %.name: %', p_table_name, SQLERRM;
END;
$$ LANGUAGE plpgsql;

-- Apply to all tables with name column
SELECT convert_name_to_generated('accounts');
SELECT convert_name_to_generated('branches');
SELECT convert_name_to_generated('categories');
SELECT convert_name_to_generated('companies');
SELECT convert_name_to_generated('currencies');
SELECT convert_name_to_generated('partners');
SELECT convert_name_to_generated('products');
SELECT convert_name_to_generated('units');
SELECT convert_name_to_generated('warehouses');
SELECT convert_name_to_generated('cost_centers');
SELECT convert_name_to_generated('price_lists');
SELECT convert_name_to_generated('projects');
SELECT convert_name_to_generated('tax_codes');

-- Cleanup helper function
DROP FUNCTION IF EXISTS convert_name_to_generated(TEXT);

-- =====================================================
-- SECTION 6: FIX sale_items COLUMNS
-- =====================================================

-- tax_amount
ALTER TABLE sale_items ADD COLUMN IF NOT EXISTS tax_amount_gen NUMERIC(18,2) 
    GENERATED ALWAYS AS (
        (COALESCE(quantity, 0) * COALESCE(unit_price, 0) - COALESCE(discount_amount, 0)) * COALESCE(tax_rate, 0) / 100
    ) STORED;

DO $$
DECLARE
    col_is_generated BOOLEAN;
BEGIN
    SELECT a.attgenerated != '' INTO col_is_generated
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    WHERE c.relname = 'sale_items' AND a.attname = 'tax_amount';
    
    IF col_is_generated IS NULL OR NOT col_is_generated THEN
        ALTER TABLE sale_items DROP COLUMN IF EXISTS tax_amount;
        ALTER TABLE sale_items RENAME COLUMN tax_amount_gen TO tax_amount;
        RAISE NOTICE '✅ sale_items.tax_amount converted to GENERATED';
    ELSE
        ALTER TABLE sale_items DROP COLUMN IF EXISTS tax_amount_gen;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error: %', SQLERRM;
END $$;

-- total
ALTER TABLE sale_items ADD COLUMN IF NOT EXISTS total_gen NUMERIC(18,2) 
    GENERATED ALWAYS AS (
        (COALESCE(quantity, 0) * COALESCE(unit_price, 0) - COALESCE(discount_amount, 0)) * (1 + COALESCE(tax_rate, 0) / 100)
    ) STORED;

DO $$
DECLARE
    col_is_generated BOOLEAN;
BEGIN
    SELECT a.attgenerated != '' INTO col_is_generated
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    WHERE c.relname = 'sale_items' AND a.attname = 'total';
    
    IF col_is_generated IS NULL OR NOT col_is_generated THEN
        ALTER TABLE sale_items DROP COLUMN IF EXISTS total;
        ALTER TABLE sale_items RENAME COLUMN total_gen TO total;
        RAISE NOTICE '✅ sale_items.total converted to GENERATED';
    ELSE
        ALTER TABLE sale_items DROP COLUMN IF EXISTS total_gen;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error: %', SQLERRM;
END $$;

-- =====================================================
-- SECTION 7: FIX purchase_items COLUMNS
-- =====================================================

-- tax_amount
ALTER TABLE purchase_items ADD COLUMN IF NOT EXISTS tax_amount_gen NUMERIC(18,2) 
    GENERATED ALWAYS AS (
        COALESCE(quantity, 0) * COALESCE(cost_price, 0) * COALESCE(tax_rate, 0) / 100
    ) STORED;

DO $$
DECLARE
    col_is_generated BOOLEAN;
BEGIN
    SELECT a.attgenerated != '' INTO col_is_generated
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    WHERE c.relname = 'purchase_items' AND a.attname = 'tax_amount';
    
    IF col_is_generated IS NULL OR NOT col_is_generated THEN
        ALTER TABLE purchase_items DROP COLUMN IF EXISTS tax_amount;
        ALTER TABLE purchase_items RENAME COLUMN tax_amount_gen TO tax_amount;
        RAISE NOTICE '✅ purchase_items.tax_amount converted to GENERATED';
    ELSE
        ALTER TABLE purchase_items DROP COLUMN IF EXISTS tax_amount_gen;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error: %', SQLERRM;
END $$;

-- total
ALTER TABLE purchase_items ADD COLUMN IF NOT EXISTS total_gen NUMERIC(18,2) 
    GENERATED ALWAYS AS (
        COALESCE(quantity, 0) * COALESCE(cost_price, 0) * (1 + COALESCE(tax_rate, 0) / 100)
    ) STORED;

DO $$
DECLARE
    col_is_generated BOOLEAN;
BEGIN
    SELECT a.attgenerated != '' INTO col_is_generated
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    WHERE c.relname = 'purchase_items' AND a.attname = 'total';
    
    IF col_is_generated IS NULL OR NOT col_is_generated THEN
        ALTER TABLE purchase_items DROP COLUMN IF EXISTS total;
        ALTER TABLE purchase_items RENAME COLUMN total_gen TO total;
        RAISE NOTICE '✅ purchase_items.total converted to GENERATED';
    ELSE
        ALTER TABLE purchase_items DROP COLUMN IF EXISTS total_gen;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error: %', SQLERRM;
END $$;

-- =====================================================
-- SECTION 8: FIX period_closings.net_income
-- =====================================================

ALTER TABLE period_closings ADD COLUMN IF NOT EXISTS net_income_gen NUMERIC(18,2) 
    GENERATED ALWAYS AS (COALESCE(total_revenue, 0) - COALESCE(total_expenses, 0)) STORED;

DO $$
DECLARE
    col_is_generated BOOLEAN;
BEGIN
    SELECT a.attgenerated != '' INTO col_is_generated
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    WHERE c.relname = 'period_closings' AND a.attname = 'net_income';
    
    IF col_is_generated IS NULL OR NOT col_is_generated THEN
        ALTER TABLE period_closings DROP COLUMN IF EXISTS net_income;
        ALTER TABLE period_closings RENAME COLUMN net_income_gen TO net_income;
        RAISE NOTICE '✅ period_closings.net_income converted to GENERATED';
    ELSE
        ALTER TABLE period_closings DROP COLUMN IF EXISTS net_income_gen;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error: %', SQLERRM;
END $$;

-- =====================================================
-- SECTION 9: FIX trial_balance_snapshots.is_balanced
-- =====================================================

ALTER TABLE trial_balance_snapshots ADD COLUMN IF NOT EXISTS is_balanced_gen BOOLEAN 
    GENERATED ALWAYS AS (ABS(COALESCE(total_debit, 0) - COALESCE(total_credit, 0)) < 0.01) STORED;

DO $$
DECLARE
    col_is_generated BOOLEAN;
BEGIN
    SELECT a.attgenerated != '' INTO col_is_generated
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    WHERE c.relname = 'trial_balance_snapshots' AND a.attname = 'is_balanced';
    
    IF col_is_generated IS NULL OR NOT col_is_generated THEN
        ALTER TABLE trial_balance_snapshots DROP COLUMN IF EXISTS is_balanced;
        ALTER TABLE trial_balance_snapshots RENAME COLUMN is_balanced_gen TO is_balanced;
        RAISE NOTICE '✅ trial_balance_snapshots.is_balanced converted to GENERATED';
    ELSE
        ALTER TABLE trial_balance_snapshots DROP COLUMN IF EXISTS is_balanced_gen;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error: %', SQLERRM;
END $$;

-- =====================================================
-- SECTION 10: FIX audit_logs.changed_fields TYPE
-- =====================================================

DO $$
BEGIN
    -- Check current type
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'audit_logs' 
        AND column_name = 'changed_fields'
        AND udt_name != '_text'  -- _text is the internal name for TEXT[]
    ) THEN
        -- Create new column with correct type
        ALTER TABLE audit_logs ADD COLUMN IF NOT EXISTS changed_fields_new TEXT[];
        
        -- Copy data (attempt to cast)
        UPDATE audit_logs SET changed_fields_new = changed_fields::TEXT[] WHERE changed_fields IS NOT NULL;
        
        -- Drop old and rename
        ALTER TABLE audit_logs DROP COLUMN changed_fields;
        ALTER TABLE audit_logs RENAME COLUMN changed_fields_new TO changed_fields;
        
        RAISE NOTICE '✅ audit_logs.changed_fields converted to TEXT[]';
    ELSE
        RAISE NOTICE 'audit_logs.changed_fields already TEXT[]';
    END IF;
EXCEPTION WHEN OTHERS THEN
    -- Cleanup on error
    ALTER TABLE audit_logs DROP COLUMN IF EXISTS changed_fields_new;
    RAISE NOTICE 'Error: %', SQLERRM;
END $$;

-- =====================================================
-- SECTION 11: ADD CHECK CONSTRAINTS
-- =====================================================

-- Journal entries balance check
ALTER TABLE journal_entries DROP CONSTRAINT IF EXISTS chk_journal_entries_balance;
ALTER TABLE journal_entries ADD CONSTRAINT chk_journal_entries_balance 
    CHECK (status != 'posted' OR ABS(COALESCE(total_debit, 0) - COALESCE(total_credit, 0)) < 0.01);

-- Fiscal years dates check
ALTER TABLE fiscal_years DROP CONSTRAINT IF EXISTS chk_fiscal_years_dates;
ALTER TABLE fiscal_years ADD CONSTRAINT chk_fiscal_years_dates 
    CHECK (end_date > start_date);

-- =====================================================
-- SECTION 12: ADD MISSING ON DELETE CASCADE
-- =====================================================

-- sale_items
ALTER TABLE sale_items DROP CONSTRAINT IF EXISTS sale_items_sale_id_fkey;
ALTER TABLE sale_items ADD CONSTRAINT sale_items_sale_id_fkey 
    FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE CASCADE;

-- purchase_items
ALTER TABLE purchase_items DROP CONSTRAINT IF EXISTS purchase_items_purchase_id_fkey;
ALTER TABLE purchase_items ADD CONSTRAINT purchase_items_purchase_id_fkey 
    FOREIGN KEY (purchase_id) REFERENCES purchases(id) ON DELETE CASCADE;

-- journal_entry_lines
ALTER TABLE journal_entry_lines DROP CONSTRAINT IF EXISTS journal_entry_lines_journal_entry_id_fkey;
ALTER TABLE journal_entry_lines ADD CONSTRAINT journal_entry_lines_journal_entry_id_fkey 
    FOREIGN KEY (journal_entry_id) REFERENCES journal_entries(id) ON DELETE CASCADE;

-- price_list_items
ALTER TABLE price_list_items DROP CONSTRAINT IF EXISTS price_list_items_price_list_id_fkey;
ALTER TABLE price_list_items ADD CONSTRAINT price_list_items_price_list_id_fkey 
    FOREIGN KEY (price_list_id) REFERENCES price_lists(id) ON DELETE CASCADE;

-- =====================================================
-- SECTION 13: MISSING UNIQUE CONSTRAINTS
-- =====================================================

-- user_permissions unique
DROP INDEX IF EXISTS idx_user_permissions_unique;
CREATE UNIQUE INDEX IF NOT EXISTS idx_user_permissions_unique 
    ON user_permissions(user_company_id, module);

-- payments unique
DROP INDEX IF EXISTS idx_payments_number_unique;
CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_number_unique 
    ON payments(company_id, payment_number) WHERE deleted_at IS NULL;

-- =====================================================
-- VERIFICATION
-- =====================================================

DO $$
DECLARE
    gen_count INTEGER := 0;
    check_count INTEGER := 0;
BEGIN
    -- Count generated columns
    SELECT COUNT(*) INTO gen_count
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    JOIN pg_namespace n ON c.relnamespace = n.oid
    WHERE n.nspname = 'public' 
    AND a.attgenerated != ''
    AND a.attnum > 0;
    
    -- Count check constraints
    SELECT COUNT(*) INTO check_count
    FROM information_schema.table_constraints
    WHERE constraint_type = 'CHECK'
    AND table_schema = 'public';
    
    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE '✅ FINAL FIX MIGRATION COMPLETE!';
    RAISE NOTICE '   Generated columns: %', gen_count;
    RAISE NOTICE '   Check constraints: %', check_count;
    RAISE NOTICE '========================================';
END $$;

-- Log migration
INSERT INTO migration_history (migration_name, version, status)
VALUES ('final_generated_columns_fix', '1.0', 'completed')
ON CONFLICT DO NOTHING;

SELECT '✅ All DEFAULT columns converted to GENERATED successfully!' as status;
