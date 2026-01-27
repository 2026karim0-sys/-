-- Fix RLS Policy for Purchase Items
-- Issue: Items might be hidden due to missing or incorrect RLS policy
-- This script drops and recreates the tenant isolation policy for purchase_items

-- Enable RLS just in case it was disabled (though schema says enabled)
ALTER TABLE public.purchase_items ENABLE ROW LEVEL SECURITY;

-- Drop existing policy to ensure clean slate
DROP POLICY IF EXISTS "Tenant Isolation for Purchase Items" ON public.purchase_items;

-- Create comprehensive policy for ALL operations (Select, Insert, Update, Delete)
CREATE POLICY "Tenant Isolation for Purchase Items" ON public.purchase_items
    AS PERMISSIVE
    FOR ALL
    TO public
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()))
    WITH CHECK (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- Also verify Grants
GRANT ALL ON public.purchase_items TO authenticated;
GRANT ALL ON public.purchase_items TO service_role;

-- Log the repair
DO $$
BEGIN
    RAISE NOTICE 'Fixed RLS policy for purchase_items';
END $$;
