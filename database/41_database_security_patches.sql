-- ==========================================
-- 41. DATABASE SECURITY PATCHES (LINTER FIXES)
-- ==========================================

-- 1. Create extensions schema and move extensions (Lint 0014)
CREATE SCHEMA IF NOT EXISTS extensions;
DO $$
BEGIN
    EXECUTE 'ALTER EXTENSION pg_trgm SET SCHEMA extensions';
EXCEPTION WHEN OTHERS THEN 
    RAISE NOTICE 'Extension pg_trgm not found or already moved.';
END $$;

DO $$
BEGIN
    EXECUTE 'ALTER EXTENSION btree_gin SET SCHEMA extensions';
EXCEPTION WHEN OTHERS THEN 
    RAISE NOTICE 'Extension btree_gin not found or already moved.';
END $$;

-- 2. Secure Materialized Views from Data API (Lint 0016)
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_matviews WHERE matviewname = 'mv_daily_financial_summary') THEN
        REVOKE ALL ON public.mv_daily_financial_summary FROM anon, authenticated;
    END IF;
END $$;

-- 3. Fix Search Path for all reported functions (Lint 0011)
-- This enforces that the function only looks in 'public' and 'pg_catalog', preventing injection attacks.

-- Helper to safely alter search path of a function if it exists
DO $$
DECLARE
    func_name TEXT;
    funcs_to_fix TEXT[] := ARRAY[
        'unpost_purchase', 'update_purchase_totals', 'post_purchase_invoice', 
        'get_supplier_purchase_summary', 'rpc_post_purchase', 'trigger_update_payment_status',
        'rpc_get_purchase_details', 'create_category', 'trigger_update_purchase_totals',
        'get_purchase_dashboard_stats', 'update_purchase_payment_status', 'rpc_create_purchase_draft',
        'handle_purchase_item_stock', 'create_brand', 'fix_purchase_data_integrity',
        'update_updated_at_column', 'rpc_unpost_purchase', 'post_purchase',
        'rpc_post_purchase_invoice', 'calculate_weighted_average_cost_after_removal', 
        'generate_bill_number', 'handle_new_user', 'get_purchases_report',
        'calculate_weighted_average_cost', 'add_payment', 'archive_old_purchases',
        'rpc_add_purchase_payment', 'add_purchase_payment', 'rpc_add_payment',
        'rpc_unpost_purchase_invoice', 'create_sale_transaction', 'handle_purchase_status_change',
        'unpost_purchase_invoice', 'validate_journal_entry_balance', 'generate_purchase_bill_number',
        'trigger_generate_purchase_bill_number'
    ];
    r RECORD;
BEGIN
    FOR func_name IN SELECT unnest(funcs_to_fix)
    LOOP
        -- Find all functions with this name (can have multiple signatures)
        FOR r IN 
            SELECT n.nspname as schema, p.proname as name, pg_get_function_identity_arguments(p.oid) as args
            FROM pg_proc p
            JOIN pg_namespace n ON n.oid = p.pronamespace
            WHERE p.proname = func_name AND n.nspname = 'public'
        LOOP
            EXECUTE format('ALTER FUNCTION %I.%I(%s) SET search_path = public, pg_catalog', r.schema, r.name, r.args);
            RAISE NOTICE 'Fixed search_path for: %.%(%)', r.schema, r.name, r.args;
        END LOOP;
    END LOOP;
END $$;

-- 4. Reload Schema
NOTIFY pgrst, 'reload schema';
