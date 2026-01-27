-- ==========================================
-- 43. FIX PURCHASE ITEMS RLS (Final Fix)
-- ==========================================

-- 1. Drop existing policies to ensure clean slate
DROP POLICY IF EXISTS "Tenant Isolation for Purchase Items" ON public.purchase_items;
DROP POLICY IF EXISTS "purchase_items_policy" ON public.purchase_items;
DROP POLICY IF EXISTS "Enable all access for authenticated users" ON public.purchase_items;

-- 2. Create a comprehensive policy
-- We use a simple check for company_id which is standard in this schema
CREATE POLICY "purchase_items_policy" ON public.purchase_items
    AS PERMISSIVE
    FOR ALL
    TO public
    USING (
        company_id IN (
            SELECT company_id FROM public.user_companies 
            WHERE user_id = auth.uid()
        )
        OR 
        auth.uid() IN (SELECT id FROM public.profiles WHERE role = 'admin') 
        OR
        company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()) -- Fallback for legacy profile
    )
    WITH CHECK (
        company_id IN (
            SELECT company_id FROM public.user_companies 
            WHERE user_id = auth.uid()
        )
        OR 
        auth.uid() IN (SELECT id FROM public.profiles WHERE role = 'admin')
        OR
        company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid())
    );

-- 3. Explicit Grants (Crucial for triggers sometimes)
GRANT ALL ON public.purchase_items TO authenticated;
GRANT ALL ON public.purchase_items TO service_role;
GRANT ALL ON public.purchase_items TO postgres;

-- 4. Force Enable RLS
ALTER TABLE public.purchase_items ENABLE ROW LEVEL SECURITY;
