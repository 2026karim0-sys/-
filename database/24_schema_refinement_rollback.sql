-- ==========================================
-- 24 ROLLBACK. SCHEMA REFINEMENT
-- ==========================================

DO $$ 
BEGIN
    -- 1. Revert product_stock.available_quantity
    ALTER TABLE public.product_stock DROP COLUMN IF EXISTS available_quantity;
    ALTER TABLE public.product_stock ADD COLUMN available_quantity numeric DEFAULT 0;

    -- 2. Drop UNIQUE Constraints
    ALTER TABLE public.accounts DROP CONSTRAINT IF EXISTS accounts_company_code_key;
    ALTER TABLE public.branches DROP CONSTRAINT IF EXISTS branches_company_code_key;
    ALTER TABLE public.categories DROP CONSTRAINT IF EXISTS categories_company_code_key;
    ALTER TABLE public.product_types DROP CONSTRAINT IF EXISTS product_types_company_code_key;
    ALTER TABLE public.units DROP CONSTRAINT IF EXISTS units_company_code_key;
    ALTER TABLE public.warehouses DROP CONSTRAINT IF EXISTS warehouses_company_code_key;

    -- 3. Drop unit integrity constraint
    ALTER TABLE public.units DROP CONSTRAINT IF EXISTS units_no_self_reference;

END $$;
