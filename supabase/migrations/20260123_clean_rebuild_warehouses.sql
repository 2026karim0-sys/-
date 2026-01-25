-- =============================================================================
-- Migration: 20260123_clean_rebuild_warehouses.sql
-- Description: حذف وإعادة بناء جدول المستودعات لتنظيف أي مشاكل عالقة
-- Author: System
-- Date: 2026-01-23
-- =============================================================================

-- 1. حذف الجدول القديم (تنبيه: سيتم حذف البيانات الموجودة فيه)
DROP TABLE IF EXISTS public.warehouses CASCADE;

-- 2. إعادة إنشاء الجدول بالهيكلية الصحيحة
CREATE TABLE public.warehouses (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID NOT NULL REFERENCES public.companies(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    location TEXT,
    manager TEXT,
    contact_number TEXT,
    capacity INTEGER,
    status TEXT DEFAULT 'active',
    is_main BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 3. تفعيل الحماية
ALTER TABLE public.warehouses ENABLE ROW LEVEL SECURITY;

-- 4. التأكد من دالة التحقق
CREATE OR REPLACE FUNCTION public.check_company_access(_company_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    _auth_id UUID := auth.uid();
    _auth_email TEXT;
    _profile_id UUID;
BEGIN
    -- 1. Try to find Profile ID that matches Auth ID directly
    SELECT id INTO _profile_id FROM public.profiles WHERE id = _auth_id;

    -- 2. If not found, try to find by Email
    IF _profile_id IS NULL THEN
        SELECT email INTO _auth_email FROM auth.users WHERE id = _auth_id;
        IF _auth_email IS NOT NULL THEN
            SELECT id INTO _profile_id FROM public.profiles WHERE email = _auth_email;
        END IF;
    END IF;

    -- 3. If still no profile, access denied
    IF _profile_id IS NULL THEN
        RETURN FALSE;
    END IF;

    -- 4. Check User Companies link
    RETURN EXISTS (
        SELECT 1 
        FROM public.user_companies uc
        WHERE uc.company_id = _company_id
        AND uc.user_id = _profile_id
    );
END;
$$;

GRANT EXECUTE ON FUNCTION public.check_company_access(UUID) TO authenticated;

-- 5. إنشاء السياسات
CREATE POLICY "Warehouses_Select" ON public.warehouses 
FOR SELECT USING (check_company_access(company_id));

CREATE POLICY "Warehouses_Insert" ON public.warehouses 
FOR INSERT WITH CHECK (check_company_access(company_id));

CREATE POLICY "Warehouses_Update" ON public.warehouses 
FOR UPDATE USING (check_company_access(company_id));

CREATE POLICY "Warehouses_Delete" ON public.warehouses 
FOR DELETE USING (check_company_access(company_id));

-- 6. (اختياري) إضافة مستودع افتراضي للشركات التي ليس لديها مستودعات
DO $$
DECLARE
    rec RECORD;
BEGIN
    FOR rec IN SELECT id FROM public.companies LOOP
        IF NOT EXISTS (SELECT 1 FROM public.warehouses WHERE company_id = rec.id) THEN
            INSERT INTO public.warehouses (company_id, name, location, is_main, is_active)
            VALUES (rec.id, 'المستودع الرئيسي', 'الفرع الرئيسي', true, true);
        END IF;
    END LOOP;
END $$;
