-- ============================================================================
-- 16. CLEANUP DUPLICATES
-- ============================================================================
-- This script identifies and resolves duplicate records for Partners and Products
-- so that Unique Indexes can be applied.
-- Strategy: Keep the MOST RECENTLY UPDATED record active, and soft-delete + rename others.

-- 1. Cleanup Duplicate Partners (Customers/Suppliers)
DO $$
DECLARE
    r RECORD;
    duplicate_count INT := 0;
BEGIN
    FOR r IN
        SELECT id, name, company_id, type
        FROM (
            SELECT id, name, company_id, type,
                   ROW_NUMBER() OVER (PARTITION BY company_id, type, name ORDER BY updated_at DESC) as rn
            FROM public.partners
            WHERE is_active = true
        ) t
        WHERE rn > 1 -- Select all duplicates except the first one (most recent)
    LOOP
        -- Rename and Deactivate duplicate
        UPDATE public.partners
        SET 
            name = name || ' (Duplicate ' || substr(id::text, 1, 4) || ')',
            name_ar = COALESCE(name_ar, name) || ' (مكرر ' || substr(id::text, 1, 4) || ')',
            is_active = false,
            updated_at = NOW()
        WHERE id = r.id;
        
        duplicate_count := duplicate_count + 1;
    END LOOP;

    RAISE NOTICE 'Cleaned up % duplicate partners.', duplicate_count;
END $$;

-- 2. Cleanup Duplicate Products
DO $$
DECLARE
    r RECORD;
    duplicate_count INT := 0;
BEGIN
    FOR r IN
        SELECT id, name, company_id
        FROM (
            SELECT id, name, company_id,
                   ROW_NUMBER() OVER (PARTITION BY company_id, name ORDER BY updated_at DESC) as rn
            FROM public.products
            WHERE is_active = true
        ) t
        WHERE rn > 1
    LOOP
        UPDATE public.products
        SET 
            name = name || ' (Duplicate ' || substr(id::text, 1, 4) || ')',
            is_active = false,
            updated_at = NOW()
        WHERE id = r.id;
        
        duplicate_count := duplicate_count + 1;
    END LOOP;

    RAISE NOTICE 'Cleaned up % duplicate products.', duplicate_count;
END $$;
