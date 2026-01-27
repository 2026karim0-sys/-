-- ============================================================================
-- 13. DIAGNOSE PARTNERS VISIBILITY
-- ============================================================================
-- Run this script in the Supabase SQL Editor to diagnose why partners 
-- (Customers/Suppliers) might not be showing up in the frontend.

-- 1. Check Profiles and Company Association for the current user
-- Replace 'USER_UUID_HERE' with your actual user ID if testing manually, 
-- otherwise this checks the currently authenticated user in RLS context.
-- Note: In SQL Editor, auth.uid() might be null unless you impersonate.
SELECT 
    id as user_id, 
    email, 
    company_id as profile_company_id 
FROM public.profiles 
LIMIT 5;

-- 2. Check User-Company Association
SELECT * FROM public.user_companies LIMIT 5;

-- 3. Check Partners Table Content (Raw)
-- Are there ANY partners?
SELECT 
    count(*) as total_partners,
    count(*) filter (where is_active = true) as active_partners,
    count(*) filter (where type = 'customer') as customers,
    count(*) filter (where type = 'supplier') as suppliers
FROM public.partners;

-- 4. Check specific partners with their company_id and creator
SELECT 
    p.id, 
    p.name, 
    p.name_ar, 
    p.type, 
    p.company_id, 
    p.is_active,
    p.created_by,
    prof.email as creator_email
FROM public.partners p
LEFT JOIN public.profiles prof ON p.created_by = prof.id
ORDER BY p.created_at DESC
LIMIT 10;

-- 5. Check RLS Policies on Partners
SELECT * FROM pg_policies WHERE tablename = 'partners';

-- 6. Test Query (Simulation)
-- This attempts to simulate what the application sees.
-- Requires setting the local role and claim if running strictly in SQL editor,
-- but usually just running the SELECT checking company_id is enough diagnosis.
