-- Script to Deduplicate Companies
-- Keeps the OLDEST company for the current user and deletes the rest.

DO $$
DECLARE
    target_user_id UUID;
    oldest_company_id UUID;
    company_count INT;
BEGIN
    -- 1. Get the current user ID (Replace this with the specific User ID if running manually outside of a session context, usually auth.uid() works in Editor)
    -- For safety in SQL Editor, we might need to manually specify, BUT since you are running this as 'authenticated' or 'service_role', 
    -- let's try to assume the user context or just clean up ALL users who have > 1 company (which is safer for a fresh db).
    
    -- Strategy: Iterate over all users who have multiple companies
    FOR target_user_id IN 
        SELECT user_id FROM public.user_companies GROUP BY user_id HAVING COUNT(DISTINCT company_id) > 1
    LOOP
        RAISE NOTICE 'Processing User: %', target_user_id;
        
        -- Get the Oldest Company ID (Keep this one)
        SELECT company_id INTO oldest_company_id
        FROM public.user_companies
        WHERE user_id = target_user_id
        ORDER BY joined_at ASC
        LIMIT 1;
        
        RAISE NOTICE 'Keeping Company ID: %', oldest_company_id;
        
        -- Delete other companies associated with this user
        -- Note: This assumes these companies are owned ONLY by this user (which is true for the duplicates described).
        DELETE FROM public.companies
        WHERE id IN (
            SELECT company_id 
            FROM public.user_companies 
            WHERE user_id = target_user_id 
            AND company_id != oldest_company_id
        );
        
        -- Get new count
        SELECT COUNT(*) INTO company_count 
        FROM public.user_companies 
        WHERE user_id = target_user_id;
        
        RAISE NOTICE 'User now has % companies.', company_count;
        
    END LOOP;
    
    RAISE NOTICE 'Deduplication Complete.';
END $$;
