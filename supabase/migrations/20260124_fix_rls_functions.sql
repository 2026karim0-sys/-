-- Script: 20260124_fix_rls_functions.sql
-- Description: Defines the helper function 'get_user_company_ids' required by RLS policies.
-- Fixes the 400 Bad Request error on INSERTs.

-- 1. Create/Replace the Helper Function
CREATE OR REPLACE FUNCTION public.get_user_company_ids()
RETURNS SETOF UUID
LANGUAGE sql
SECURITY DEFINER
STABLE
AS $$
    SELECT company_id
    FROM public.user_companies
    WHERE user_id = auth.uid()
    -- We can include 'is_active' check if needed, but for now let's be permissive to ensure access
    AND (is_active = true OR is_owner = true);
$$;

-- Grant access to the function
GRANT EXECUTE ON FUNCTION public.get_user_company_ids() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_company_ids() TO service_role;

-- 2. Re-Apply Policies (Just to be sure they link to the new function correctly)

-- Categories
DROP POLICY IF EXISTS "Categories_Insert" ON public.categories;
CREATE POLICY "Categories_Insert" ON public.categories 
FOR INSERT 
WITH CHECK (
    auth.role() = 'authenticated' AND 
    company_id IN (SELECT get_user_company_ids())
);

DROP POLICY IF EXISTS "Categories_Select" ON public.categories;
CREATE POLICY "Categories_Select" ON public.categories 
FOR SELECT 
USING (
    company_id IN (SELECT get_user_company_ids())
);

-- Products
DROP POLICY IF EXISTS "Products_Insert" ON public.products;
CREATE POLICY "Products_Insert" ON public.products 
FOR INSERT 
WITH CHECK (
    auth.role() = 'authenticated' AND 
    company_id IN (SELECT get_user_company_ids())
);

DROP POLICY IF EXISTS "Products_Select" ON public.products;
CREATE POLICY "Products_Select" ON public.products 
FOR SELECT 
USING (
    company_id IN (SELECT get_user_company_ids())
);


RAISE NOTICE 'Function get_user_company_ids created and Policies refreshed.';
