-- ==========================================
-- 40. FIX PARTNERS VIEWS SECURITY (HARDENING)
-- ==========================================

-- 1. Drop existing views
DROP VIEW IF EXISTS public.customers;
DROP VIEW IF EXISTS public.suppliers;

-- 2. Recreate Customers View with security_invoker
-- security_invoker = true ensures the view uses the RLS of the user querying it.
CREATE VIEW public.customers 
WITH (security_invoker = true)
AS 
SELECT * 
FROM public.partners 
WHERE type IN ('customer', 'both');

-- 3. Recreate Suppliers View with security_invoker
CREATE VIEW public.suppliers 
WITH (security_invoker = true)
AS 
SELECT * 
FROM public.partners 
WHERE type IN ('supplier', 'both');

-- 4. Re-grant Permissions
GRANT SELECT, INSERT, UPDATE, DELETE ON public.customers TO authenticated, service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.suppliers TO authenticated, service_role;

-- 5. Notify Linter
NOTIFY pgrst, 'reload schema';
