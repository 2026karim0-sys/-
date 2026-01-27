-- =============================================
-- دوال مساعدة لإضافة البيانات (العلامات التجارية والتصنيفات)
-- =============================================

-- 1. دالة لإضافة علامة تجارية (Brand)
-- الاستخدام: SELECT create_brand('Toyota', 'تويوتا');
CREATE OR REPLACE FUNCTION public.create_brand(
    p_name TEXT,
    p_name_en TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_company_id UUID;
    v_new_id UUID;
    v_result JSONB;
BEGIN
    -- الحصول على company_id للمستخدم الحالي
    SELECT company_id INTO v_company_id
    FROM public.profiles
    WHERE id = auth.uid();

    IF v_company_id IS NULL THEN
        RAISE EXCEPTION 'User does not belong to a company';
    END IF;

    -- إدخال العلامة التجارية
    INSERT INTO public.brands (company_id, name, name_en, is_active)
    VALUES (v_company_id, p_name, p_name_en, true)
    RETURNING id INTO v_new_id;

    -- إرجاع النتيجة كـ JSON
    SELECT jsonb_build_object('id', v_new_id, 'name', p_name) INTO v_result;
    
    RETURN v_result;
END;
$$;

-- 2. دالة لإضافة تصنيف/نوع منتج (Category)
-- الاستخدام: SELECT create_category('Batteries');
CREATE OR REPLACE FUNCTION public.create_category(
    p_name TEXT,
    p_parent_id UUID DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_company_id UUID;
    v_new_id UUID;
    v_result JSONB;
BEGIN
    SELECT company_id INTO v_company_id
    FROM public.profiles
    WHERE id = auth.uid();

    IF v_company_id IS NULL THEN
        RAISE EXCEPTION 'User does not belong to a company';
    END IF;

    INSERT INTO public.categories (company_id, name, parent_id, is_active)
    VALUES (v_company_id, p_name, p_parent_id, true)
    RETURNING id INTO v_new_id;

    SELECT jsonb_build_object('id', v_new_id, 'name', p_name) INTO v_result;
    
    RETURN v_result;
END;
$$;
