-- ============================================================================
-- 14. DIAGNOSE PARTNER INSERTION ISSUES
-- ============================================================================
-- Run this script in the Supabase SQL Editor to pinpoint why adding
-- Customers/Suppliers fails.

-- 1. Check Table Definition & Constraints
-- Look for 'NOT NULL' columns that don't have defaults
SELECT 
    column_name, 
    data_type, 
    is_nullable, 
    column_default 
FROM information_schema.columns 
WHERE table_name = 'partners'
ORDER BY is_nullable, column_name;

-- 2. Check RLS Policies for INSERT
-- specifically look for "FOR INSERT" or "FOR ALL" policies
SELECT * FROM pg_policies 
WHERE tablename = 'partners' 
  AND cmd IN ('INSERT', 'ALL');

-- 3. Simulate an INSERT (This is the most important test)
DO $$
DECLARE
    v_user_id UUID;
    v_company_id UUID;
    v_partner_id UUID;
BEGIN
    -- Attempt to find a valid user and company to test with
    SELECT id, company_id INTO v_user_id, v_company_id 
    FROM profiles 
    WHERE company_id IS NOT NULL 
    LIMIT 1;

    IF v_user_id IS NULL THEN
        RAISE NOTICE '❌ Could not find a test user with a company_id in profiles table.';
        RETURN;
    END IF;

    RAISE NOTICE '🧪 Testing INSERT with User: %, Company: %', v_user_id, v_company_id;

    -- Note: This tests DB Constraints. RLS is often bypassed in DO blocks unless using explicit SET ROLE.
    -- However, it will catch "null value violates not-null constraint" or "check constraint failed".
    
    INSERT INTO public.partners (
        company_id, 
        name, 
        name_ar, 
        type, 
        is_active, 
        created_by
    ) VALUES (
        v_company_id, 
        'Test Partner Diagnosis', 
        'شريك تجريبي للتشخيص', 
        'customer', 
        true, 
        v_user_id
    ) RETURNING id INTO v_partner_id;

    RAISE NOTICE '✅ SUCCESS: Created partner with ID: %', v_partner_id;
    
    -- Cleanup
    DELETE FROM public.partners WHERE id = v_partner_id;
    RAISE NOTICE '🧹 Cleanup: Deleted test partner.';

EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE '❌ INSERT FAILED: %', SQLERRM;
    RAISE NOTICE '   Hint: If this is "new row violates row-level security policy", check your RLS policies.';
    RAISE NOTICE '   Hint: If this is "null value in column...", you are missing a required field.';
END $$;

-- 4. Check if 'created_by' is a foreign key
SELECT 
    tc.constraint_name, 
    kcu.column_name, 
    ccu.table_name AS foreign_table_name
FROM information_schema.table_constraints AS tc 
JOIN information_schema.key_column_usage AS kcu
  ON tc.constraint_name = kcu.constraint_name
JOIN information_schema.constraint_column_usage AS ccu
  ON ccu.constraint_name = tc.constraint_name
WHERE tc.table_name = 'partners' AND kcu.column_name = 'created_by';
