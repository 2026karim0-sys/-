-- =============================================================================
-- AUTH & REGISTRATION HELPERS
-- =============================================================================

-- 1. Trigger to create Profile on Signup
-- automatically creates a profile row when a new user signs up via Supabase Auth
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name, role)
  VALUES (
    new.id,
    new.email,
    new.raw_user_meta_data->>'full_name',
    COALESCE(new.raw_user_meta_data->>'role', 'user')
  );
  RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Drop trigger if exists to avoid duplication errors during re-runs
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();


-- 2. RPC: Register New Company (Called from Frontend after Signup)
-- Creates Company + UserCompany membership in a transaction
CREATE OR REPLACE FUNCTION public.register_new_company(
    company_name TEXT,
    company_owner_name TEXT DEFAULT NULL,
    company_phone TEXT DEFAULT NULL
)
RETURNS JSONB AS $$
DECLARE
    new_company_id UUID;
    auth_user_id UUID;
BEGIN
    auth_user_id := auth.uid();
    
    -- Check if user exists
    IF auth_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- 1. Create Company
    INSERT INTO public.companies (
        name,
        tax_number,
        settings,
        is_active
    )
    VALUES (
        company_name,
        NULL, -- tax_number initially empty
        jsonb_build_object(
            'owner_phone', company_phone,
            'owner_name', company_owner_name
        ),
        true
    )
    RETURNING id INTO new_company_id;

    -- 2. Link User as Owner
    INSERT INTO public.user_companies (
        user_id,
        company_id,
        role,
        is_owner,
        is_active
    )
    VALUES (
        auth_user_id,
        new_company_id,
        'admin',
        true,
        true
    );

    -- 3. Return result
    RETURN jsonb_build_object(
        'success', true,
        'company_id', new_company_id,
        'message', 'Company created successfully'
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 3. Update Policy for Profile Creation
-- Ensure the trigger has permissions (SECURITY DEFINER handles it, but good to be explicit about RLS bypass)
-- No extra policy needed as SECURITY DEFINER runs as owner (postgres)
