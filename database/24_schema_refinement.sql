-- ==========================================
-- 24. SCHEMA REFINEMENT (Constraints & Computed Columns)
-- Estimated Time: 5-7 Minutes
-- ==========================================

DO $$ 
BEGIN
    RAISE NOTICE 'Starting migration: 24_schema_refinement';

    -- 1. Fix product_stock.available_quantity
    -- We drop the current column and recreate it as a stored generated column for performance
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'product_stock' AND column_name = 'available_quantity') THEN
        ALTER TABLE public.product_stock DROP COLUMN available_quantity;
    END IF;
    
    ALTER TABLE public.product_stock 
    ADD COLUMN available_quantity numeric 
    GENERATED ALWAYS AS (quantity - reserved_quantity) STORED;

    -- 2. Unique Constraints for Codes (Per Company)
    -- This prevents duplicate accounting codes, category codes, etc. within a single tenant.
    
    -- Accounts
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'accounts_company_code_key') THEN
        ALTER TABLE public.accounts ADD CONSTRAINT accounts_company_code_key UNIQUE (company_id, code);
    END IF;

    -- Branches
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'branches_company_code_key') THEN
        ALTER TABLE public.branches ADD CONSTRAINT branches_company_code_key UNIQUE (company_id, code);
    END IF;

    -- Categories
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'categories_company_code_key') THEN
        ALTER TABLE public.categories ADD CONSTRAINT categories_company_code_key UNIQUE (company_id, code);
    END IF;

    -- Product Types
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'product_types_company_code_key') THEN
        ALTER TABLE public.product_types ADD CONSTRAINT product_types_company_code_key UNIQUE (company_id, code);
    END IF;

    -- Units
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'units_company_code_key') THEN
        ALTER TABLE public.units ADD CONSTRAINT units_company_code_key UNIQUE (company_id, code);
    END IF;

    -- Warehouses
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'warehouses_company_code_key') THEN
        ALTER TABLE public.warehouses ADD CONSTRAINT warehouses_company_code_key UNIQUE (company_id, code);
    END IF;

    -- 3. Unit Integrity
    -- Prevent simple circular references where a unit refers to itself as a base
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'units_no_self_reference') THEN
        ALTER TABLE public.units ADD CONSTRAINT units_no_self_reference CHECK (id != base_unit_id);
    END IF;

    RAISE NOTICE 'Migration 24_schema_refinement completed successfully';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Migration 24_schema_refinement FAILED: %', SQLERRM;
    RAISE;
END $$;
