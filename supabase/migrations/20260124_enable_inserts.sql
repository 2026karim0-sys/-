-- Script: 20260124_enable_inserts.sql
-- Description: Adds INSERT/UPDATE policies to allow authenticated users to add data to their companies.

DO $$
BEGIN
    -- 1. Categories INSERT Policy
    DROP POLICY IF EXISTS "Categories_Insert" ON public.categories;
    CREATE POLICY "Categories_Insert" ON public.categories 
    FOR INSERT 
    WITH CHECK (
        auth.role() = 'authenticated' AND 
        company_id IN (SELECT get_user_company_ids())
    );

    -- 2. Categories UPDATE Policy
    DROP POLICY IF EXISTS "Categories_Update" ON public.categories;
    CREATE POLICY "Categories_Update" ON public.categories 
    FOR UPDATE
    USING (company_id IN (SELECT get_user_company_ids()))
    WITH CHECK (company_id IN (SELECT get_user_company_ids()));

    -- 3. Products INSERT Policy
    DROP POLICY IF EXISTS "Products_Insert" ON public.products;
    CREATE POLICY "Products_Insert" ON public.products 
    FOR INSERT 
    WITH CHECK (
        auth.role() = 'authenticated' AND 
        company_id IN (SELECT get_user_company_ids())
    );

    -- 4. Products UPDATE Policy
    DROP POLICY IF EXISTS "Products_Update" ON public.products;
    CREATE POLICY "Products_Update" ON public.products 
    FOR UPDATE
    USING (company_id IN (SELECT get_user_company_ids()))
    WITH CHECK (company_id IN (SELECT get_user_company_ids()));

    RAISE NOTICE 'Insert Policies Enabled for Categories and Products.';
END $$;
