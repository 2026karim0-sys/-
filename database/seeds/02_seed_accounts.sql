-- ==========================================
-- SEED: Standard Chart of Accounts (دليل الحسابات القياسي)
-- ==========================================

-- Variables to be replaced by the user running the script
-- In Supabase SQL Editor, you might need to hardcode the company_id or use a variable if supported.
-- Here we insert for the current user's company using a DO block.

DO $$
DECLARE
    target_company_id UUID;
    user_id UUID;
BEGIN
    -- 1. Get the company ID for the current authenticated user
    SELECT company_id, id INTO target_company_id, user_id
    FROM public.profiles 
    WHERE id = auth.uid();

    -- If no company found (e.g. running as service_role without auth.uid), handle appropriately
    -- For SQL Editor manual run, you might want to specify a specific company UUID here:
    -- target_company_id := 'YOUR_COMPANY_UUID';

    IF target_company_id IS NULL THEN
        RAISE NOTICE 'No company found for current user or user not logged in.';
        RETURN;
    END IF;

    RAISE NOTICE 'Seeding accounts for Company ID: %', target_company_id;

    -- 2. Insert Root Assets (الأصول)
    INSERT INTO public.accounts (company_id, code, name, type, account_type, is_active)
    VALUES (target_company_id, '1', 'الأصول', 'debit', 'asset', true)
    ON CONFLICT (company_id, code) DO NOTHING;

    -- 3. Current Assets (الأصول المتداولة)
    INSERT INTO public.accounts (company_id, code, name, type, account_type, parent_id, is_active)
    SELECT target_company_id, '1.1', 'الأصول المتداولة', 'debit', 'asset', id, true
    FROM public.accounts WHERE company_id = target_company_id AND code = '1'
    ON CONFLICT (company_id, code) DO NOTHING;

    -- 3.1 Cash & Equivalents
    INSERT INTO public.accounts (company_id, code, name, type, account_type, parent_id, is_active, allow_transactions)
    SELECT target_company_id, '1.1.1', 'الصندوق', 'debit', 'asset', id, true, true
    FROM public.accounts WHERE company_id = target_company_id AND code = '1.1'
    ON CONFLICT (company_id, code) DO NOTHING;

    INSERT INTO public.accounts (company_id, code, name, type, account_type, parent_id, is_active, allow_transactions)
    SELECT target_company_id, '1.1.2', 'البنك', 'debit', 'asset', id, true, true
    FROM public.accounts WHERE company_id = target_company_id AND code = '1.1'
    ON CONFLICT (company_id, code) DO NOTHING;

    INSERT INTO public.accounts (company_id, code, name, type, account_type, parent_id, is_active, allow_transactions)
    SELECT target_company_id, '1.1.3', 'العملاء', 'debit', 'asset', id, true, true
    FROM public.accounts WHERE company_id = target_company_id AND code = '1.1'
    ON CONFLICT (company_id, code) DO NOTHING;

    INSERT INTO public.accounts (company_id, code, name, type, account_type, parent_id, is_active, allow_transactions)
    SELECT target_company_id, '1.1.4', 'المخزون', 'debit', 'asset', id, true, true
    FROM public.accounts WHERE company_id = target_company_id AND code = '1.1'
    ON CONFLICT (company_id, code) DO NOTHING;

    -- 4. Liabilities (الخصوم)
    INSERT INTO public.accounts (company_id, code, name, type, account_type, is_active)
    VALUES (target_company_id, '2', 'الخصوم', 'credit', 'liability', true)
    ON CONFLICT (company_id, code) DO NOTHING;

    INSERT INTO public.accounts (company_id, code, name, type, account_type, parent_id, is_active)
    SELECT target_company_id, '2.1', 'الموردين', 'credit', 'liability', id, true, true
    FROM public.accounts WHERE company_id = target_company_id AND code = '2'
    ON CONFLICT (company_id, code) DO NOTHING;

    INSERT INTO public.accounts (company_id, code, name, type, account_type, parent_id, is_active)
    SELECT target_company_id, '2.2', 'ضريبة القيمة المضافة', 'credit', 'liability', id, true, true
    FROM public.accounts WHERE company_id = target_company_id AND code = '2'
    ON CONFLICT (company_id, code) DO NOTHING;

    -- 5. Revenue (الإيرادات)
    INSERT INTO public.accounts (company_id, code, name, type, account_type, is_active)
    VALUES (target_company_id, '4', 'الإيرادات', 'credit', 'income', true)
    ON CONFLICT (company_id, code) DO NOTHING;

    INSERT INTO public.accounts (company_id, code, name, type, account_type, parent_id, is_active)
    SELECT target_company_id, '4.1', 'المبيعات', 'credit', 'income', id, true, true
    FROM public.accounts WHERE company_id = target_company_id AND code = '4'
    ON CONFLICT (company_id, code) DO NOTHING;

    -- 6. Expenses (المصروفات)
    INSERT INTO public.accounts (company_id, code, name, type, account_type, is_active)
    VALUES (target_company_id, '5', 'المصروفات', 'debit', 'expense', true)
    ON CONFLICT (company_id, code) DO NOTHING;

    INSERT INTO public.accounts (company_id, code, name, type, account_type, parent_id, is_active)
    SELECT target_company_id, '5.1', 'تكلفة البضاعة المباعة', 'debit', 'expense', id, true, true
    FROM public.accounts WHERE company_id = target_company_id AND code = '5'
    ON CONFLICT (company_id, code) DO NOTHING;
    
    INSERT INTO public.accounts (company_id, code, name, type, account_type, parent_id, is_active)
    SELECT target_company_id, '5.2', 'مصروفات تشغيلية', 'debit', 'expense', id, true, true
    FROM public.accounts WHERE company_id = target_company_id AND code = '5'
    ON CONFLICT (company_id, code) DO NOTHING;

END $$;
