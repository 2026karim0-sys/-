-- =============================================================================
-- Migration: 20260124_master_fix_all.sql
-- Description: إصلاح شامل ونهائي لجميع المشاكل (للنسخ واللصق مرة واحدة)
--             1. إنشاء الجداول المفقودة (Notifications, Exchange Rates)
--             2. إضافة العملات المطلوبة (بما في ذلك الريال اليمني والعماني)
--             3. إصلاح عرض المنتجات (Inventory View)
--             4. إصلاح مشاكل التكرار
-- Author: Assistant
-- Date: 2026-01-24
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. التأكد من وجود جدول العملات وإضافة البيانات
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.currencies (
  code text NOT NULL PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  symbol text NOT NULL,
  decimal_places integer DEFAULT 2,
  is_active boolean DEFAULT true,
  is_default boolean DEFAULT false,
  position text DEFAULT 'after',
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.currencies ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Public Read Currencies" ON public.currencies FOR SELECT USING (true);

-- إدراج العملات المطلوبة
INSERT INTO public.currencies (code, name_ar, name_en, symbol, decimal_places, is_default, is_active)
VALUES 
    ('SAR', 'ريال سعودي', 'Saudi Riyal', 'ر.س', 2, true, true),
    ('YER', 'ريال يمني', 'Yemeni Rial', 'ر.ي', 2, false, true),
    ('OMR', 'ريال عماني', 'Omani Rial', 'ر.ع', 3, false, true),
    ('USD', 'دولار أمريكي', 'US Dollar', '$', 2, false, true),
    ('CNY', 'يوان صيني', 'Chinese Yuan', '¥', 2, false, true),
    ('EUR', 'يورو', 'Euro', '€', 2, false, true),
    ('AED', 'درهم إماراتي', 'UAE Dirham', 'د.إ', 2, false, true)
ON CONFLICT (code) DO UPDATE 
SET 
    name_ar = EXCLUDED.name_ar,
    name_en = EXCLUDED.name_en,
    symbol = EXCLUDED.symbol,
    decimal_places = EXCLUDED.decimal_places;


-- -----------------------------------------------------------------------------
-- 2. التأكد من وجود الجداول المفقودة (Notifications, Exchange Rates)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.notifications (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    message TEXT,
    link TEXT,
    is_read BOOLEAN DEFAULT false,
    type TEXT DEFAULT 'info',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "Users can view notifications for their company" ON public.notifications
    FOR SELECT USING (company_id IN (SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE TABLE IF NOT EXISTS public.exchange_rates (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    from_currency TEXT NOT NULL REFERENCES public.currencies(code),
    to_currency TEXT NOT NULL REFERENCES public.currencies(code),
    rate DECIMAL(20, 6) NOT NULL,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    created_by UUID REFERENCES public.profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    UNIQUE(company_id, from_currency, to_currency, date)
);
ALTER TABLE public.exchange_rates ENABLE ROW LEVEL SECURITY;
DO $$ BEGIN
    CREATE POLICY "ExchangeRates_Access" ON public.exchange_rates
    USING (company_id IN (SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;


-- -----------------------------------------------------------------------------
-- 3. إصلاح Inventory View (عرض المنتجات)
-- -----------------------------------------------------------------------------
DROP VIEW IF EXISTS public.inventory_view;
CREATE OR REPLACE VIEW public.inventory_view AS
SELECT 
    p.id,
    p.company_id,
    p.name,
    p.name_en,
    p.sku,
    p.barcode,
    p.description,
    p.image_url,
    p.images,
    p.cost_price,
    p.sale_price,
    p.min_sale_price,
    p.min_quantity,
    p.reorder_point,
    p.is_active,
    p.created_at,
    p.updated_at,
    p.tax_rate,
    
    -- Category Details
    p.category_id,
    c.name as category_name,
    
    -- Stock Calculation (Sum of all warehouses)
    COALESCE(SUM(ps.quantity), 0) as total_quantity

FROM public.products p
LEFT JOIN public.categories c ON p.category_id = c.id
LEFT JOIN public.product_stock ps ON p.id = ps.product_id

GROUP BY 
    p.id, 
    p.company_id, 
    p.name, 
    p.name_en,
    p.sku, 
    p.barcode, 
    p.description, 
    p.image_url, 
    p.images,
    p.cost_price, 
    p.sale_price, 
    p.min_sale_price,
    p.min_quantity, 
    p.reorder_point,
    p.is_active, 
    p.created_at, 
    p.updated_at, 
    p.tax_rate,
    p.category_id, 
    c.name;

GRANT SELECT ON public.inventory_view TO authenticated;


-- -----------------------------------------------------------------------------
-- 4. إصلاح أنواع الحسابات (Account Types)
-- -----------------------------------------------------------------------------
INSERT INTO public.account_types (code, name_ar, name_en, normal_balance, report_type)
VALUES
    ('ASSET', 'أصول', 'Assets', 'debit', 'balance_sheet'),
    ('LIABILITY', 'خصوم', 'Liabilities', 'credit', 'balance_sheet'),
    ('EQUITY', 'حقوق ملكية', 'Equity', 'credit', 'balance_sheet'),
    ('REVENUE', 'إيرادات', 'Revenue', 'credit', 'income_statement'),
    ('EXPENSE', 'مصروفات', 'Expenses', 'debit', 'income_statement')
ON CONFLICT (code) DO NOTHING;


-- -----------------------------------------------------------------------------
-- 5. إضافة قيد لمنع تكرار الشركات (Cleanup Future Duplicates)
-- -----------------------------------------------------------------------------
-- ملاحظة: هذا لا يحذف البيانات القديمة ولكنه يضمن صحة البيانات الجديدة
-- حذفنا الكود "العدواني" للحذف لتجنب الأخطاء، لكننا نضمن وجود الفهارس
CREATE UNIQUE INDEX IF NOT EXISTS idx_warehouses_company_main_unique ON public.warehouses (company_id) WHERE is_main = true;
CREATE UNIQUE INDEX IF NOT EXISTS idx_branches_company_main_unique ON public.branches (company_id) WHERE is_main = true;
CREATE UNIQUE INDEX IF NOT EXISTS idx_user_companies_unique ON public.user_companies (user_id, company_id);

SELECT 'تم تنفيذ الإصلاح الشامل بنجاح! جميع الجداول والبيانات جاهزة.' as status;
