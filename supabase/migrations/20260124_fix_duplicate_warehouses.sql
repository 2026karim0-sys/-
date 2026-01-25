-- =============================================================================
-- Migration: 20260124_fix_duplicate_warehouses.sql
-- Description: حذف المستودعات المكررة (مع الاحتفاظ بالأقدم) وإضافة قيد لمنع التكرار
-- Author: Assistant
-- Date: 2026-01-24
-- =============================================================================

-- 1. تنظيف التكرارات (الاحتفاظ بأول مستودع تم إنشاؤه فقط لكل شركة)
WITH duplicates AS (
    SELECT id,
           ROW_NUMBER() OVER (PARTITION BY company_id, is_main ORDER BY created_at ASC) as r
    FROM public.warehouses
    WHERE is_main = true
)
DELETE FROM public.warehouses
WHERE id IN (SELECT id FROM duplicates WHERE r > 1);

-- 2. إضافة فهرس فريد (UNIQUE INDEX) لمنع تكرار المستودع الرئيسي لنفس الشركة مستقبلاً
-- ملاحظة: هذا سيمنع أي عملية إدخال تحاول إنشاء مستودع رئيسي جديد لشركة لديها واحد بالفعل
CREATE UNIQUE INDEX IF NOT EXISTS idx_warehouses_company_main_unique 
ON public.warehouses (company_id) 
WHERE is_main = true;

-- 3. (إضافي) تأكد من أن حالة المستودع المتبقي صحيحة
UPDATE public.warehouses 
SET status = 'active', is_active = true 
WHERE is_main = true AND (status != 'active' OR is_active = false);
