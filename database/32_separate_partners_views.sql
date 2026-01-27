-- ============================================================================
-- 32. SEPARATE CUSTOMERS AND SUPPLIERS (LOGICAL VIEWS)
-- Creates separate Views for Customers and Suppliers so they appear as distinct
-- tables in Supabase, fulfilling the user request for separation.
-- ============================================================================

-- 1. Create Customers View
-- Includes 'customer' AND 'both' (partners who are both customer and supplier)
CREATE OR REPLACE VIEW public.customers AS 
SELECT * 
FROM public.partners 
WHERE type IN ('customer', 'both');

-- 2. Create Suppliers View
-- Includes 'supplier' AND 'both'
CREATE OR REPLACE VIEW public.suppliers AS 
SELECT * 
FROM public.partners 
WHERE type IN ('supplier', 'both');

-- 3. Grant Permissions
-- Allows the views to be accessed by the API
GRANT SELECT, INSERT, UPDATE, DELETE ON public.customers TO authenticated, service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.suppliers TO authenticated, service_role;

-- Note: Inserting into these views directly requires passing 'type' explicitly 
-- or having a trigger. Since the frontend services already pass 'type',
-- operations on these views will work for standard simple views (Postgres Auto-updatable Views).
-- However, for safety, we generally recommend reading from Views and Writing to the main table if unsure,
-- but standard inserts should work if columns map 1:1.
