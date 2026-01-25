-- Function: register_new_company
-- Description: Handles atomic creation of Company, updates Profile, assigns Owner Role, and creates Default Branch.

CREATE OR REPLACE FUNCTION public.register_new_company(
    company_name TEXT,
    owner_name TEXT,
    owner_phone TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    current_user_id UUID;
    profile_id UUID;
    new_company_id UUID;
    owner_role_id UUID;
    default_branch_id UUID;
BEGIN
    -- 1. Get current Authenticated User ID
    current_user_id := auth.uid();
    IF current_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- 2. Get Profile ID (Profile should exist due to triggers, but we ensure it)
    SELECT id INTO profile_id FROM public.profiles WHERE auth_user_id = current_user_id;

    -- If profile doesn't exist (trigger failure backup), create it
    IF profile_id IS NULL THEN
        INSERT INTO public.profiles (id, auth_user_id, email, full_name, phone, status)
        VALUES (
            gen_random_uuid(),
            current_user_id,
            (SELECT email FROM auth.users WHERE id = current_user_id),
            owner_name,
            owner_phone,
            'active'
        )
        RETURNING id INTO profile_id;
    ELSE
        -- Update existing profile with provided details
        UPDATE public.profiles
        SET full_name = owner_name,
            phone = owner_phone,
            updated_at = NOW()
        WHERE id = profile_id;
    END IF;

    -- 3. Create Company
    INSERT INTO public.companies (
        name,
        email, -- Use owner's email as default company email
        created_by,
        is_active,
        settings
    )
    VALUES (
        company_name,
        (SELECT email FROM auth.users WHERE id = current_user_id),
        profile_id,
        true,
        '{
            "invoice_prefix": "INV",
            "invoice_start_number": 1000,
            "default_tax_rate": 0,
            "default_terms": 30,
            "date_format": "DD/MM/YYYY",
            "decimal_places": 2,
            "currency_symbol": "د.ع",
            "auto_generate_vouchers": true
        }'::jsonb
    )
    RETURNING id INTO new_company_id;

    -- 4. Get or Create 'Company Owner' Role
    SELECT id INTO owner_role_id FROM public.roles 
    WHERE company_id IS NULL AND name = 'Company Owner' LIMIT 1;

    -- Fallback if system role is missing (should not happen in prod but good for safety)
    IF owner_role_id IS NULL THEN
        INSERT INTO public.roles (company_id, name, name_ar, description, is_system_role, permissions)
        VALUES (NULL, 'Company Owner', 'مالك الشركة', 'Full company access', true, '{"*": ["*"]}')
        RETURNING id INTO owner_role_id;
    END IF;

    -- 5. Link User to Company (Owner)
    INSERT INTO public.user_companies (
        user_id,
        company_id,
        role_id,
        is_owner,
        is_default,
        is_active,
        appointed_at
    )
    VALUES (
        profile_id,
        new_company_id,
        owner_role_id,
        true, -- is_owner
        true, -- is_default
        true, -- is_active
        NOW()
    );

    -- 6. Create Default Branch (Main Branch)
    INSERT INTO public.branches (
        company_id,
        code,
        name,
        is_main,
        is_active
    )
    VALUES (
        new_company_id,
        'MAIN',
        'الفرع الرئيسي',
        true,
        true
    )
    RETURNING id INTO default_branch_id;

    -- 7. Return Success Data
    RETURN jsonb_build_object(
        'success', true,
        'company_id', new_company_id,
        'profile_id', profile_id,
        'branch_id', default_branch_id
    );

EXCEPTION WHEN OTHERS THEN
    -- Log error (optional, handled by Postgres logs)
    RAISE;
END;
$$;

-- Grant execution to authenticated users
GRANT EXECUTE ON FUNCTION public.register_new_company(TEXT, TEXT, TEXT) TO authenticated;
