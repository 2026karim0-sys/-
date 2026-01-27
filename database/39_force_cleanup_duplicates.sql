-- ==========================================
-- 39. FORCE CLEANUP DUPLICATES & LOCK UNIQUENESS
-- ==========================================

-- 1. Deduplicate the main table
DELETE FROM public.user_companies a
USING public.user_companies b
WHERE a.ctid < b.ctid 
  AND a.user_id = b.user_id 
  AND a.company_id = b.company_id;

-- 2. Force apply the UNIQUE index (fails if duplicates remain)
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_indexes 
        WHERE tablename = 'user_companies' 
        AND indexname = 'user_companies_user_id_company_id_idx_unique'
    ) THEN
        CREATE UNIQUE INDEX user_companies_user_id_company_id_idx_unique 
        ON public.user_companies (user_id, company_id);
    END IF;
END $$;

-- 3. Verify count
DO $$
DECLARE
    final_count INTEGER;
BEGIN
    SELECT count(*) INTO final_count FROM public.user_companies;
    RAISE NOTICE 'Final user_companies count: %', final_count;
END $$;
