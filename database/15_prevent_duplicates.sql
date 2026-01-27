-- ============================================================================
-- 15. ADD UNIQUE CONSTRAINTS (PREVENT DUPLICATES)
-- ============================================================================
-- This script adds unique constraints to prevent duplicate names for:
-- 1. Partners (Customers/Suppliers) within the same company and type
-- 2. Products within the same company

-- 1. Partners Table (Customers & Suppliers)
-- We want to prevent two customers having the exact same name in the same company.
-- We also want to prevent two suppliers having the same name.

-- Before adding Unique Index, we must handle existing duplicates?
-- For now, this will fail if duplicates exist. You might need to cleanup first.

CREATE UNIQUE INDEX IF NOT EXISTS "partners_name_company_type_key" 
ON public.partners (company_id, type, name);

-- 2. Products Table
-- Prevent duplicate product names within the same company
CREATE UNIQUE INDEX IF NOT EXISTS "products_name_company_key" 
ON public.products (company_id, name);

-- Prevent duplicate SKU within the same company (if SKU is used)
CREATE UNIQUE INDEX IF NOT EXISTS "products_sku_company_key" 
ON public.products (company_id, sku) 
WHERE sku IS NOT NULL AND sku != '';

-- Verification Queries
SELECT indexname, indexdef FROM pg_indexes WHERE tablename IN ('partners', 'products');
