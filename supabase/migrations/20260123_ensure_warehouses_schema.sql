-- =============================================================================
-- Migration: 20260123_ensure_warehouses_schema.sql
-- Description: التأكد من إنشاء جدول المستودعات بشكل صحيح
-- Author: System
-- Date: 2026-01-23
-- =============================================================================

-- =============================================
-- 1. التأكد من وجود الجدول بالأعمدة الصحيحة
-- =============================================

CREATE TABLE IF NOT EXISTS public.warehouses (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    name TEXT NOT NULL,
    location TEXT,
    manager TEXT,
    contact_number TEXT,
    capacity INTEGER,
    status TEXT DEFAULT 'active', -- active, full, maintenance
    is_main BOOLEAN DEFAULT false, -- إضافة عمود is_main إذا لم يكن موجوداً
    is_active BOOLEAN DEFAULT true, -- إضافة عمود is_active إذا لم يكن موجوداً
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- =============================================
-- 2. إضافة الأعمدة الناقصة (إذا وجد الجدول سابقاً بدونها)
-- =============================================

ALTER TABLE public.warehouses 
ADD COLUMN IF NOT EXISTS is_main BOOLEAN DEFAULT false;

ALTER TABLE public.warehouses 
ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT true;

-- =============================================
-- 3. تفعيل RLS
-- =============================================

ALTER TABLE public.warehouses ENABLE ROW LEVEL SECURITY;

-- =============================================
-- 4. تحديث سياسات الأمان
-- =============================================

-- =============================================
-- 4. تحديث سياسات الأمان (إصلاح شامل)
-- =============================================

-- استخدام دالة "معرفة بالأمان" (Security Definer) لتخطي مشاكل RLS المتداخلة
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

    -- 2. If not found, try to find by Email (since auth_user_id column might be missing)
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

DROP POLICY IF EXISTS "Warehouses_View_Member" ON public.warehouses;
CREATE POLICY "Warehouses_View_Member" ON public.warehouses 
FOR SELECT USING (
    check_company_access(company_id)
);

DROP POLICY IF EXISTS "Warehouses_Modify_Member" ON public.warehouses;
CREATE POLICY "Warehouses_Modify_Member" ON public.warehouses 
FOR ALL USING (
    check_company_access(company_id)
);

-- =============================================
-- 5. نسخ البيانات من جدول الفروع (اختياري - ولمرة واحدة)
-- =============================================
-- نقوم بنسخ الفروع المعرفة كمستودعات إلى جدول المستودعات الجديد إذا كان الجدول فارغاً
-- هذا يضمن استمرار العمل إذا كان المستخدم قد أضاف مستودعات في النظام القديم

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.warehouses LIMIT 1) THEN
        -- Check if branches table exists to avoid error
        -- تم تعطيل نقل البيانات التلقائي بسبب اختلاف هيكلية الجداول
        -- إذا كان لديك بيانات سابقة في جدول branches وتريد نقلها، يرجى تنفيذ ذلك يدوياً
        /*
        IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'branches') THEN
            INSERT INTO public.warehouses (
                id, company_id, name, location, contact_number, manager, is_main, is_active, created_at
            )
            SELECT 
                id, company_id, name, address, phone, NULL, is_main, is_active, created_at
            FROM public.branches;
        END IF;
        */
    END IF;
END $$;
