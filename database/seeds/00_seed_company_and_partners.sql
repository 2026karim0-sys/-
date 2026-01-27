-- ============================================================================
-- SEED DATA: INITIAL SETUP (Company & Partners)
-- Use this script to initialize an empty database
-- ============================================================================

DO $$
DECLARE
    v_user_id UUID;
    v_company_id UUID;
BEGIN
    -- 1. Get Current User ID (Works in Supabase SQL Editor)
    v_user_id := auth.uid();
    
    IF v_user_id IS NULL THEN
        RAISE NOTICE 'No authenticated user found. Please run this in Supabase SQL Editor while logged in.';
        -- Fallback for testing (optional, usually bad for prod)
        -- SELECT id INTO v_user_id FROM auth.users LIMIT 1;
        RETURN;
    END IF;

    -- 2. Ensure Company Exists
    SELECT id INTO v_company_id FROM public.companies WHERE owner_id = v_user_id LIMIT 1;
    
    IF v_company_id IS NULL THEN
        INSERT INTO public.companies (name, owner_id, default_currency, is_active)
        VALUES ('My Company', v_user_id, 'SAR', true)
        RETURNING id INTO v_company_id;
        RAISE NOTICE 'Created new company: %', v_company_id;
        
        -- Link user to company
        INSERT INTO public.user_companies (user_id, company_id, role)
        VALUES (v_user_id, v_company_id, 'owner')
        ON CONFLICT DO NOTHING;
    ELSE
        RAISE NOTICE 'Using existing company: %', v_company_id;
    END IF;

    -- 3. Create Default Supplier (if not exists)
    IF NOT EXISTS (SELECT 1 FROM public.partners WHERE company_id = v_company_id AND type = 'supplier') THEN
        INSERT INTO public.partners (company_id, name, name_ar, type, is_active, phone, email, current_balance)
        VALUES (
            v_company_id,
            'General Supplier',
            'مورد عام',
            'supplier',
            true,
            '0500000000',
            'supplier@example.com',
            0
        );
        RAISE NOTICE 'Created General Supplier';
    END IF;

    -- 4. Create Default Customer (if not exists)
    IF NOT EXISTS (SELECT 1 FROM public.partners WHERE company_id = v_company_id AND type = 'customer') THEN
        INSERT INTO public.partners (company_id, name, name_ar, type, is_active, phone, email, current_balance)
        VALUES (
            v_company_id,
            'Walk-in Customer',
            'عميل نقدي',
            'customer',
            true,
            '0500000001',
            'customer@example.com',
            0
        );
        RAISE NOTICE 'Created Walk-in Customer';
    END IF;

END $$;
