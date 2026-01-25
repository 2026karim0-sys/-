-- =============================================================================
-- Migration: 20260124_update_register_company_rpc.sql
-- Description: تحديث دالة تسجيل الشركة لمنع التكرار (Idempotency)
--             إذا كانت الشركة موجودة لنفس المستخدم، يتم إرجاعها بدلاً من إنشاء جديدة.
-- Author: Assistant
-- Date: 2026-01-24
-- =============================================================================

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
    default_branch_id UUID;
    existing_company_id UUID;
    
    -- Auto-Parts Standard Categories
    categories_list TEXT[] := ARRAY[
        'كنويسات امامي', 'كنويسات خلفي هلال', 'كنويسات خلفي وصال', 'لمبات ليت', 
        'مساعدات امامي', 'مساعدات خلفي', 'بمب بترول موكل', 'بمب بترول ياباني', 
        'بمبات بترول وكاله', 'فلاتر هواء', 'فلاتر زيت', 'فلاتر ديزل', 
        'جوزات مقص تحت', 'جوزات مقص فوق', 'بمبات ماء', 'محضر ديزل', 
        'اهوان 12', 'اهوان 24', 'بخاخات بترول موكل', 'بخاخات بترول وكاله', 
        'بمبات بترول خارجي', 'لمد', 'لمد وكاله', 'باكنات راس حديد', 
        'باكنات راس كربون', 'صليبات صبره', 'مثلثات عكس', 'عكوسات', 
        'لمد عكس', 'ربلات عكس داخلي', 'ربلات عكس خارجي', 'ربلات شريم', 
        'ركب ذراع', 'رووس ذراع', 'اصلاحات بريك', 'اصلاحات شريم موكل', 
        'اصلاحات شريم وكاله', 'شريم تحت', 'علبه سكان فوق', 'لي سم بريك', 
        'بوشات مقص تحت', 'بوشات مقص فوق', 'بوشات عمود خلفي', 'بوشات دنقل خلفي', 
        'علب كليش تحت', 'علب كليش فوق', 'علب بريك فوق', 'علب بريك امامي', 
        'علب بريك خلفي', 'صحون كليش', 'مواسم كليش', 'فحمات كليش', 
        'هوبات امامي', 'هوبات خلفي', 'كراسي مكينه', 'كراسي اسبيت', 
        'كراسي مساعد', 'كمبروسرات مكيف', 'سيور تيمت', 'سيور دينمه', 
        'سيور مكينه', 'سيور مكيف', 'سيور علب سكان', 'اسطبات اماميه', 
        'اسطبات خلفيه', 'شريط هون', 'اكواع ماء بلاستيك', 'قفش تانكي ماء', 
        'توانك ماء اديترات', 'اديترات مكيف', 'ثلاجات مكيفات', 'زيوت بترول', 
        'زيوت سكان', 'زيوت سم بريك', 'شحم', 'هبسات امامي', 
        'هبسات خلفي', 'بيرنجات هبس امامي', 'بيرنجات هبس خلفي', 'بيرنجات ديانم', 
        'بيرنجات مكيفات'
    ];
    cat_name TEXT;
BEGIN
    -- 1. Get current Authenticated User ID
    current_user_id := auth.uid();
    IF current_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- 2. Get or Create Profile
    SELECT id INTO profile_id FROM public.profiles WHERE id = current_user_id;

    IF profile_id IS NULL THEN
        INSERT INTO public.profiles (id, email, full_name, role, created_at, updated_at)
        VALUES (
            current_user_id,
            (SELECT email FROM auth.users WHERE id = current_user_id),
            owner_name,
            'company_owner',
            NOW(),
            NOW()
        )
        RETURNING id INTO profile_id;
    ELSE
        UPDATE public.profiles
        SET full_name = COALESCE(owner_name, full_name), updated_at = NOW()
        WHERE id = profile_id;
    END IF;

    -- =========================================================================
    -- IDEMPOTENCY CHECK: هل لدى المستخدم شركة بنفس الاسم؟
    -- =========================================================================
    SELECT c.id INTO existing_company_id
    FROM public.companies c
    JOIN public.user_companies uc ON uc.company_id = c.id
    WHERE uc.user_id = profile_id
    AND c.name = company_name
    LIMIT 1;

    IF existing_company_id IS NOT NULL THEN
        -- الشركة موجودة بالفعل، قم بإرجاع بياناتها
        RETURN jsonb_build_object(
            'success', true,
            'company_id', existing_company_id,
            'profile_id', profile_id,
            'message', 'Company already exists'
        );
    END IF;
    -- =========================================================================

    -- 3. Create Company
    INSERT INTO public.companies (name, base_currency_code, is_active, created_at, updated_at)
    VALUES (company_name, 'SAR', true, NOW(), NOW())
    RETURNING id INTO new_company_id;

    -- 4. Link User to Company (Owner)
    INSERT INTO public.user_companies (user_id, company_id, role, is_owner, is_active, joined_at)
    VALUES (profile_id, new_company_id, 'manager', true, true, NOW());

    -- 5. Create Default Branch
    INSERT INTO public.branches (company_id, name, is_main, is_active, created_at, updated_at)
    VALUES (new_company_id, 'الفرع الرئيسي', true, true, NOW(), NOW())
    RETURNING id INTO default_branch_id;

    -- 6. Create Default Warehouse
    INSERT INTO public.warehouses (company_id, name, status, is_main, is_active, created_at)
    VALUES (new_company_id, 'المستودع الرئيسي', 'active', true, true, NOW());
    
    -- 7. SEED DEFAULT CATEGORIES
    FOREACH cat_name IN ARRAY categories_list
    LOOP
        INSERT INTO public.categories (company_id, name, is_active)
        VALUES (new_company_id, cat_name, true);
    END LOOP;

    -- 8. Return Success
    RETURN jsonb_build_object(
        'success', true,
        'company_id', new_company_id,
        'profile_id', profile_id,
        'branch_id', default_branch_id
    );

EXCEPTION WHEN OTHERS THEN
    RAISE;
END;
$$;

-- Grant Permission
GRANT EXECUTE ON FUNCTION public.register_new_company(TEXT, TEXT, TEXT) TO authenticated;
