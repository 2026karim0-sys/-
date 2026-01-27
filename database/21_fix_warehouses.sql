-- FIX WAREHOUSES TABLE ISSUES

-- 1. Add address column (missing)
ALTER TABLE public.warehouses 
ADD COLUMN IF NOT EXISTS address TEXT;

-- 2. Make branch_id optional (since UI doesn't send it yet)
ALTER TABLE public.warehouses 
ALTER COLUMN branch_id DROP NOT NULL;

-- 3. Ensure RLS allows insert
DROP POLICY IF EXISTS "Tenant Isolation Policy for Warehouses" ON public.warehouses;
CREATE POLICY "Tenant Isolation Policy for Warehouses" ON public.warehouses
    FOR ALL
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()))
    WITH CHECK (company_id IN (SELECT company_id FROM public.get_my_company_ids()));
