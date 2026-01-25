-- Fix security warnings by setting fixed search_path for functions

-- 1. Fix register_new_company
ALTER FUNCTION public.register_new_company(TEXT, TEXT, TEXT)
SET search_path = public, pg_catalog;

-- 2. Fix update_updated_at_column (if it exists under this name matches our schema)
ALTER FUNCTION public.update_updated_at_column()
SET search_path = public, pg_catalog;

-- 3. Fix update_updated_at (mentioned in warning, possibly alias or older version)
-- wrapping in DO block to avoid error if function doesn't exist
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'update_updated_at') THEN
        ALTER FUNCTION public.update_updated_at() SET search_path = public, pg_catalog;
    END IF;
END $$;
