-- Security Fix V3 (Robust Namespace Check)

-- 1. Fix register_new_company (We know this exists in public)
ALTER FUNCTION public.register_new_company(TEXT, TEXT, TEXT)
SET search_path = public, pg_catalog;

-- 2. Fix update_updated_at (Only if it exists specifically in PUBLIC schema)
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 
        FROM pg_proc p 
        JOIN pg_namespace n ON p.pronamespace = n.oid 
        WHERE n.nspname = 'public' AND p.proname = 'update_updated_at'
    ) THEN
        ALTER FUNCTION public.update_updated_at() SET search_path = public, pg_catalog;
    END IF;
END $$;

-- 3. Fix update_updated_at_column (Only if it exists specifically in PUBLIC schema)
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 
        FROM pg_proc p 
        JOIN pg_namespace n ON p.pronamespace = n.oid 
        WHERE n.nspname = 'public' AND p.proname = 'update_updated_at_column'
    ) THEN
        ALTER FUNCTION public.update_updated_at_column() SET search_path = public, pg_catalog;
    END IF;
END $$;
