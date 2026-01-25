-- Script: 20260124_seed_categories.sql
-- Description: Inserts default auto-parts categories for the current user's company.

DO $$
DECLARE
    target_company_id UUID;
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
    -- 1. smart detection of current company (Assumes single company context or picks first)
    -- This works best if executed in SQL Editor where auth.uid() is set, OR we pick by recent activity
    
    -- Try to get company from user_companies for the current auth user
    SELECT company_id INTO target_company_id
    FROM public.user_companies
    WHERE user_id = auth.uid()
    LIMIT 1;

    -- If no auth context (e.g. manual run), just pick the most recently created company
    IF target_company_id IS NULL THEN
        SELECT id INTO target_company_id FROM public.companies ORDER BY created_at DESC LIMIT 1;
    END IF;

    IF target_company_id IS NULL THEN
        RAISE NOTICE 'No company found to seed categories.';
        RETURN;
    END IF;

    RAISE NOTICE 'Seeding categories for Company ID: %', target_company_id;

    FOREACH cat_name IN ARRAY categories_list
    LOOP
        BEGIN
            INSERT INTO public.categories (company_id, name, is_active)
            VALUES (target_company_id, cat_name, true);
        EXCEPTION WHEN unique_violation THEN
            -- Skip if exists
            NULL;
        END;
    END LOOP;

    RAISE NOTICE 'Categories seeded successfully.';
END $$;
