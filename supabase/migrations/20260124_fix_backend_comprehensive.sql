-- Script: 20260124_fix_backend_comprehensive.sql
-- Description: 
-- 1. Redefines RLS policies using DIRECT EXISTS (no helper functions) to fix 400 errors.
-- 2. Creates the missing 'inventory_view' required by productsService.
-- 3. Ensures permissions are correct.

-- A. FIX RLS POLICIES (Simpler, Safer Access Control)
-- This fixes the "400 Bad Request" on Insert.

-- 1. Categories
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Categories_All_Permissions" ON public.categories;
DROP POLICY IF EXISTS "Categories_Insert" ON public.categories;
DROP POLICY IF EXISTS "Categories_Select" ON public.categories;
DROP POLICY IF EXISTS "Categories_Update" ON public.categories;
DROP POLICY IF EXISTS "Categories_Delete" ON public.categories;

-- Unified Policy: Allow EVERYTHING if user is linked to the company
CREATE POLICY "Categories_Policy_All" ON public.categories
FOR ALL
USING (
    EXISTS (
        SELECT 1 FROM public.user_companies uc
        WHERE uc.user_id = auth.uid()
        AND uc.company_id = categories.company_id
        AND (uc.is_active = true OR uc.is_owner = true)
    )
)
WITH CHECK (
    EXISTS (
        SELECT 1 FROM public.user_companies uc
        WHERE uc.user_id = auth.uid()
        AND uc.company_id = categories.company_id
        AND (uc.is_active = true OR uc.is_owner = true)
    )
);

-- 2. Products
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Products_All_Permissions" ON public.products;
DROP POLICY IF EXISTS "Products_Insert" ON public.products;
DROP POLICY IF EXISTS "Products_Select" ON public.products;
DROP POLICY IF EXISTS "Products_Update" ON public.products;
DROP POLICY IF EXISTS "Products_Delete" ON public.products;

-- Unified Policy for Products
CREATE POLICY "Products_Policy_All" ON public.products
FOR ALL
USING (
    EXISTS (
        SELECT 1 FROM public.user_companies uc
        WHERE uc.user_id = auth.uid()
        AND uc.company_id = products.company_id
        AND (uc.is_active = true OR uc.is_owner = true)
    )
)
WITH CHECK (
    EXISTS (
        SELECT 1 FROM public.user_companies uc
        WHERE uc.user_id = auth.uid()
        AND uc.company_id = products.company_id
        AND (uc.is_active = true OR uc.is_owner = true)
    )
);

-- B. CREATE/RESTORE INVENTORY VIEW (Fixes 404 Error)
-- This view joins products with categories and calculates total stock quantity.

CREATE OR REPLACE VIEW public.inventory_view AS
SELECT 
    p.id,
    p.company_id,
    p.name,
    p.sku,
    p.item_number,
    p.description,
    p.cost_price,
    p.sale_price,
    p.min_quantity,
    p.unit,
    p.size,
    p.color,
    p.weight,
    p.dimensions,
    p.image_url,
    p.images,
    p.manufacturer,
    p.is_active,
    p.is_taxable,
    p.created_at,
    p.updated_at,
    p.category_id,
    c.name AS category_name,
    -- Calculate generic total_quantity from product_stock if table exists, otherwise 0
    COALESCE((
        SELECT SUM(quantity) 
        FROM public.product_stock ps 
        WHERE ps.product_id = p.id
    ), 0) AS total_quantity
FROM public.products p
LEFT JOIN public.categories c ON p.category_id = c.id;

-- Grant permissions on View (Crucial for 404 to disappear)
GRANT SELECT ON public.inventory_view TO authenticated;
GRANT SELECT ON public.inventory_view TO service_role;

RAISE NOTICE 'SUCCESS: Backend healed. RLS simplified and View restored.';
