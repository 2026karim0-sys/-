-- Corrected security fix
-- The previous error indicated 'update_updated_at_column' does not exist.
-- The warning system reported 'update_updated_at'.

-- 1. Fix register_new_company (we know this exists)
ALTER FUNCTION public.register_new_company(TEXT, TEXT, TEXT)
SET search_path = public, pg_catalog;

-- 2. Fix update_updated_at (Based on the actual warning message from Supabase)
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'update_updated_at') THEN
        ALTER FUNCTION public.update_updated_at() SET search_path = public, pg_catalog;
    END IF;
END $$;

-- 3. Fix update_updated_at_column (Just in case, safely)
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'update_updated_at_column') THEN
        ALTER FUNCTION public.update_updated_at_column() SET search_path = public, pg_catalog;
    END IF;
END $$;
