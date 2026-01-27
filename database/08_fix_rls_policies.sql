-- ==========================================
-- 8. FIX RLS POLICIES (إصلاح سياسات الأمان)
-- Supports Multi-Company Access via user_companies
-- ==========================================

-- Helper Function to get user's accessible company IDs
CREATE OR REPLACE FUNCTION public.get_my_company_ids()
RETURNS TABLE (company_id UUID) 
LANGUAGE sql STABLE SECURITY DEFINER AS $$
  SELECT company_id 
  FROM public.user_companies 
  WHERE user_id = auth.uid() 
  AND is_active = true
  UNION
  SELECT company_id
  FROM public.profiles
  WHERE id = auth.uid()
$$;

-- 1. PARTNERS (Partners)
DROP POLICY IF EXISTS "Tenant Isolation for Partners" ON public.partners;
CREATE POLICY "Tenant Isolation for Partners" ON public.partners
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 2. SALES
DROP POLICY IF EXISTS "Tenant Isolation for Sales" ON public.sales;
CREATE POLICY "Tenant Isolation for Sales" ON public.sales
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 3. PRODUCTS
DROP POLICY IF EXISTS "Tenant Isolation for Products" ON public.products;
CREATE POLICY "Tenant Isolation for Products" ON public.products
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 4. VOUCHERS
DROP POLICY IF EXISTS "Tenant Isolation for Vouchers" ON public.vouchers;
CREATE POLICY "Tenant Isolation for Vouchers" ON public.vouchers
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));
    
-- 5. PURCHASES
DROP POLICY IF EXISTS "Tenant Isolation for Purchases" ON public.purchases;
CREATE POLICY "Tenant Isolation for Purchases" ON public.purchases
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 6. WAREHOUSES
DROP POLICY IF EXISTS "Tenant Isolation Policy for Warehouses" ON public.warehouses;
CREATE POLICY "Tenant Isolation Policy for Warehouses" ON public.warehouses
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 7. BRANCHES
DROP POLICY IF EXISTS "Tenant Isolation Policy for Branches" ON public.branches;
CREATE POLICY "Tenant Isolation Policy for Branches" ON public.branches
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 8. CATEGORIES
DROP POLICY IF EXISTS "Tenant Isolation Policy for Categories" ON public.categories;
CREATE POLICY "Tenant Isolation Policy for Categories" ON public.categories
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));
    
-- 9. UNITS
DROP POLICY IF EXISTS "Tenant Isolation Policy for Units" ON public.units;
CREATE POLICY "Tenant Isolation Policy for Units" ON public.units
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));
    
