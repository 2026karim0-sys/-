-- ==========================================
-- 28. CLEANUP user_companies & ENFORCE UNIQUENESS
-- Resolves massive duplication issues
-- ==========================================

-- 1. Create a backup table (Safety First)
CREATE TABLE IF NOT EXISTS public.user_companies_backup AS 
SELECT * FROM public.user_companies;

-- 2. Delete Duplicates
-- Keeps only the first created record for each user/company pair
DELETE FROM public.user_companies a
USING public.user_companies b
WHERE a.id > b.id 
  AND a.user_id = b.user_id 
  AND a.company_id = b.company_id;

-- 3. Add Unique Constraint
-- This will prevent any future duplicates at the database level
-- If this fails, it means there are still duplicates (unlikely after step 2)
ALTER TABLE public.user_companies 
ADD CONSTRAINT user_companies_user_id_company_id_unique UNIQUE (user_id, company_id);

-- 4. Verify user_company_roles too (Just in case)
-- If table exists, apply same logic
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'user_company_roles') THEN
        -- Cleanup
        DELETE FROM public.user_company_roles a
        USING public.user_company_roles b
        WHERE a.id > b.id 
          AND a.user_id = b.user_id 
          AND a.company_id = b.company_id;
        
        -- Constraint
        IF NOT EXISTS (SELECT 1 FROM information_schema.table_constraints WHERE constraint_name = 'user_company_roles_user_id_company_id_unique') THEN
            ALTER TABLE public.user_company_roles 
            ADD CONSTRAINT user_company_roles_user_id_company_id_unique UNIQUE (user_id, company_id);
        END IF;
    END IF;
END $$;

-- 5. Final Analyze
ANALYZE public.user_companies;
