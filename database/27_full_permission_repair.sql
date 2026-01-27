-- ==========================================
-- 27. FULL PERMISSION REPAIR (Purchases & RLS)
-- Resolves 403 Forbidden and 400 Bad Request
-- ==========================================

-- 1. Helper Function - More Robust Version
CREATE OR REPLACE FUNCTION public.get_my_company_ids()
RETURNS TABLE (company_id UUID)
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public
AS $$
  -- Get from user_companies
  SELECT uc.company_id 
  FROM public.user_companies uc
  WHERE uc.user_id = auth.uid() 
  -- Removed is_active check for resilient access
  
  UNION
  
  -- Get from profile (Primary source)
  SELECT p.company_id
  FROM public.profiles p
  WHERE p.id = auth.uid()
  AND p.company_id IS NOT NULL
$$;

-- 2. Grant Permissions
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_company_ids TO authenticated;

-- 3. Ensure PROFILES are readable (Critical for RLS subqueries)
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow users to read their own profile" ON public.profiles;
CREATE POLICY "Allow users to read their own profile" ON public.profiles
    FOR SELECT TO authenticated
    USING (id = auth.uid());

DROP POLICY IF EXISTS "Allow users to read profiles in same company" ON public.profiles;
CREATE POLICY "Allow users to read profiles in same company" ON public.profiles
    FOR SELECT TO authenticated
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 4. Apply Rigid Policies to PURCHASES
ALTER TABLE public.purchases ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation for Purchases" ON public.purchases;
CREATE POLICY "Tenant Isolation for Purchases" ON public.purchases
    FOR ALL TO authenticated
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()))
    WITH CHECK (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 5. Apply Rigid Policies to PURCHASE_ITEMS
ALTER TABLE public.purchase_items ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation for Purchase Items" ON public.purchase_items;
CREATE POLICY "Tenant Isolation for Purchase Items" ON public.purchase_items
    FOR ALL TO authenticated
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()))
    WITH CHECK (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 6. Refresh PostgREST cache
NOTIFY pgrst, 'reload schema';
