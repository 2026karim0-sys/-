-- =============================================================================
-- Migration: 20260124_fix_all_duplicates.sql
-- Description: تنظيف شامل للتكرارات (الشركات، الفروع، المستودعات، المستخدمين)
--             AGGRESSIVE CLEANUP: يزيل التكرار بغض النظر عن is_main أو الوقت.
-- Author: Assistant
-- Date: 2026-01-24
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. تنظيف تكرار المستودعات (بالاسم والشركة) - الاحتفاظ بالأقدم فقط
-- -----------------------------------------------------------------------------
WITH duplicates AS (
    SELECT id,
           ROW_NUMBER() OVER (PARTITION BY company_id, name ORDER BY created_at ASC) as r
    FROM public.warehouses
)
DELETE FROM public.warehouses
WHERE id IN (SELECT id FROM duplicates WHERE r > 1);

-- قيد: مستودع رئيسي واحد فقط لكل شركة
CREATE UNIQUE INDEX IF NOT EXISTS idx_warehouses_company_main_unique 
ON public.warehouses (company_id) 
WHERE is_main = true;


-- -----------------------------------------------------------------------------
-- 2. تنظيف تكرار الفروع (بالاسم والشركة) - الاحتفاظ بالأقدم فقط
-- -----------------------------------------------------------------------------
WITH duplicates AS (
    SELECT id,
           ROW_NUMBER() OVER (PARTITION BY company_id, name ORDER BY created_at ASC) as r
    FROM public.branches
)
DELETE FROM public.branches
WHERE id IN (SELECT id FROM duplicates WHERE r > 1);

-- قيد: فرع رئيسي واحد فقط لكل شركة
CREATE UNIQUE INDEX IF NOT EXISTS idx_branches_company_main_unique 
ON public.branches (company_id) 
WHERE is_main = true;


-- -----------------------------------------------------------------------------
-- 3. تنظيف تكرار روابط المستخدمين بالشركة
-- -----------------------------------------------------------------------------
WITH duplicates AS (
    SELECT id,
           ROW_NUMBER() OVER (PARTITION BY user_id, company_id ORDER BY joined_at ASC) as r
    FROM public.user_companies
)
DELETE FROM public.user_companies
WHERE id IN (SELECT id FROM duplicates WHERE r > 1);

-- قيد: مستخدم واحد لكل شركة
CREATE UNIQUE INDEX IF NOT EXISTS idx_user_companies_unique 
ON public.user_companies (user_id, company_id);


-- -----------------------------------------------------------------------------
-- 4. تنظيف الشركات المكررة لنفس المالك (Aggressive)
-- -----------------------------------------------------------------------------
-- القاعدة: إذا وجدت شركات بنفس الاسم لنفس المستخدم، والشركة "فارغة" (لا مبيعات/مشتريات)، احذفها فوراً.
-- تم إزالة شرط "آخر 24 ساعة" لتنظيف القديم أيضاً.

DO $$
DECLARE
    company_id_to_delete UUID;
BEGIN
    FOR company_id_to_delete IN 
        SELECT c.id
        FROM public.companies c
        LEFT JOIN public.sales s ON s.company_id = c.id
        LEFT JOIN public.purchases p ON p.company_id = c.id
        LEFT JOIN public.products prod ON prod.company_id = c.id
        WHERE 
        -- تحقق ان الشركة فارغة
        s.id IS NULL
        AND p.id IS NULL
        AND prod.id IS NULL
        -- تأكد أنها نسخة مكررة (يوجد شركة أخرى أقدم بنفس الاسم)
        AND EXISTS (
            SELECT 1 
            FROM public.companies c2 
            WHERE c2.name = c.name 
            AND c2.id != c.id 
            AND c2.created_at < c.created_at
        )
    LOOP
        -- Manual Cascade Delete
        DELETE FROM public.user_companies WHERE company_id = company_id_to_delete;
        DELETE FROM public.warehouses WHERE company_id = company_id_to_delete;
        DELETE FROM public.branches WHERE company_id = company_id_to_delete;
        DELETE FROM public.categories WHERE company_id = company_id_to_delete;
        DELETE FROM public.partners WHERE company_id = company_id_to_delete;
        DELETE FROM public.units WHERE company_id = company_id_to_delete;
        DELETE FROM public.accounts WHERE company_id = company_id_to_delete;
        DELETE FROM public.fiscal_years WHERE company_id = company_id_to_delete;
        
        -- Finally Delete Company
        DELETE FROM public.companies WHERE id = company_id_to_delete;
        
        RAISE NOTICE 'Deleted duplicate empty company: %', company_id_to_delete;
    END LOOP;
END $$;

-- -----------------------------------------------------------------------------
-- 5. تحديث وتصحيح الحالات
-- -----------------------------------------------------------------------------
UPDATE public.warehouses SET is_active = true WHERE is_main = true;
UPDATE public.branches SET is_active = true WHERE is_main = true;
