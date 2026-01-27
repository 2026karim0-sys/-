-- Add missing columns to companies table
ALTER TABLE public.companies 
ADD COLUMN IF NOT EXISTS email TEXT,
ADD COLUMN IF NOT EXISTS phone TEXT,
ADD COLUMN IF NOT EXISTS address TEXT,
ADD COLUMN IF NOT EXISTS city TEXT,
ADD COLUMN IF NOT EXISTS country TEXT,
ADD COLUMN IF NOT EXISTS website TEXT,
ADD COLUMN IF NOT EXISTS tax_number TEXT,
ADD COLUMN IF NOT EXISTS commercial_register TEXT;

-- Update the handle_new_user function to populate email
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
    new_company_id UUID;
    new_branch_id UUID;
BEGIN
    -- 1. Create Company with email from user
    INSERT INTO public.companies (
        name, 
        owner_id, 
        email,
        settings
    ) VALUES (
        COALESCE(new.raw_user_meta_data->>'company_name', 'My Company'),
        new.id,
        new.email,
        '{"tax_enabled": true, "auto_numbering": true}'::jsonb
    ) RETURNING id INTO new_company_id;

    -- 2. Create Profile
    INSERT INTO public.profiles (
        id,
        company_id,
        email,
        full_name,
        role
    ) VALUES (
        new.id,
        new_company_id,
        new.email,
        COALESCE(new.raw_user_meta_data->>'full_name', 'Admin User'),
        'owner'
    );

    -- 3. Create Main Branch
    INSERT INTO public.branches (
        company_id,
        name,
        name_en,
        code,
        is_main
    ) VALUES (
        new_company_id,
        'الفرع الرئيسي',
        'Main Branch',
        'HQ-001',
        true
    ) RETURNING id INTO new_branch_id;

    -- 4. Create Main Warehouse
    INSERT INTO public.warehouses (
        company_id,
        branch_id,
        name,
        name_en,
        code,
        is_main
    ) VALUES (
        new_company_id,
        new_branch_id,
        'المستودع الرئيسي',
        'Main Warehouse',
        'WH-001',
        true
    );

    RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
