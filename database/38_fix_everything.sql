-- ==========================================
-- 38. FIX EVERYTHING (RLS, Permissions, Stock Trigger)
-- ==========================================

-- 1. FIX PURCHASE ITEMS RLS (Ensure Visibility)
DROP POLICY IF EXISTS "Tenant Isolation for Purchase Items" ON public.purchase_items;
-- Create a simple, robust policy
CREATE POLICY "Tenant Isolation for Purchase Items" ON public.purchase_items
    FOR ALL
    TO authenticated
    USING (company_id IN (
        SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()
        UNION
        SELECT company_id FROM public.profiles WHERE id = auth.uid()
    ))
    WITH CHECK (company_id IN (
        SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()
        UNION
        SELECT company_id FROM public.profiles WHERE id = auth.uid()
    ));

-- 2. FIX PRODUCTS RLS (Ensure Stock Update works)
-- If this blocks, the stock trigger fails, and the item insert fails.
DROP POLICY IF EXISTS "Tenant Isolation for Products" ON public.products;
CREATE POLICY "Tenant Isolation for Products" ON public.products
    FOR ALL
    TO authenticated
    USING (company_id IN (
        SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()
        UNION
        SELECT company_id FROM public.profiles WHERE id = auth.uid()
    ))
    WITH CHECK (company_id IN (
        SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()
        UNION
        SELECT company_id FROM public.profiles WHERE id = auth.uid()
    ));

-- 3. FIX PURCHASES RLS
DROP POLICY IF EXISTS "Tenant Isolation for Purchases" ON public.purchases;
CREATE POLICY "Tenant Isolation for Purchases" ON public.purchases
    FOR ALL
    TO authenticated
    USING (company_id IN (
        SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()
        UNION
        SELECT company_id FROM public.profiles WHERE id = auth.uid()
    ))
    WITH CHECK (company_id IN (
        SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()
        UNION
        SELECT company_id FROM public.profiles WHERE id = auth.uid()
    ));

-- 4. GRANT PERMISSIONS (Just in case)
GRANT ALL ON public.purchases TO authenticated;
GRANT ALL ON public.purchase_items TO authenticated;
GRANT ALL ON public.products TO authenticated;
GRANT ALL ON public.product_stock TO authenticated;

-- 5. SELF-HEAL: Create default user_company link if missing
-- This fixes the "Ghost User" issue where RLS fails because user isn't linked to their company.
INSERT INTO public.user_companies (user_id, company_id, role, is_active)
SELECT 
    auth.uid(), 
    (SELECT company_id FROM public.profiles WHERE id = auth.uid()), 
    'owner', 
    true
WHERE 
    auth.uid() IS NOT NULL 
    AND (SELECT company_id FROM public.profiles WHERE id = auth.uid()) IS NOT NULL
    AND NOT EXISTS (
        SELECT 1 FROM public.user_companies 
        WHERE user_id = auth.uid() AND company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid())
    );

-- 6. FORCE RECALCULATE
DO $$
BEGIN
    UPDATE public.purchase_items SET id = id;
    RAISE NOTICE 'Recalculated totals.';
END $$;
