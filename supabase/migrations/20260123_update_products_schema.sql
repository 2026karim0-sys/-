-- =============================================================================
-- Migration: 20260123_update_products_schema.sql
-- Description: إضافة أعمدة جديدة لجدول المنتجات
-- Author: System
-- Date: 2026-01-23
-- =============================================================================

-- =============================================
-- 1. إضافة الأعمدة الجديدة لجدول المنتجات
-- =============================================

-- المقاس (Size)
ALTER TABLE public.products 
ADD COLUMN IF NOT EXISTS size TEXT;
COMMENT ON COLUMN public.products.size IS 'مقاس المنتج مثل: XL, 42, 250ml';

-- المواصفات التفصيلية (Specifications) - نستخدم description الموجود
-- نضيف عمود specifications منفصل للتفريق بين الوصف المختصر والمواصفات التفصيلية
ALTER TABLE public.products 
ADD COLUMN IF NOT EXISTS specifications TEXT;
COMMENT ON COLUMN public.products.specifications IS 'المواصفات التفصيلية للمنتج';

-- الشركة الصانعة / الماركة (Manufacturer/Brand)
ALTER TABLE public.products 
ADD COLUMN IF NOT EXISTS manufacturer TEXT;
COMMENT ON COLUMN public.products.manufacturer IS 'الشركة الصانعة أو الماركة';

-- رقم الصنف الإضافي (Item Number)
ALTER TABLE public.products 
ADD COLUMN IF NOT EXISTS item_number TEXT;
COMMENT ON COLUMN public.products.item_number IS 'رقم الصنف الداخلي';

-- صور متعددة للمنتج (Multiple Images as JSON Array)
ALTER TABLE public.products 
ADD COLUMN IF NOT EXISTS images JSONB DEFAULT '[]'::jsonb;
COMMENT ON COLUMN public.products.images IS 'مصفوفة صور المنتج متعددة الزوايا';

-- =============================================
-- 2. إضافة عمود is_active للتصنيفات إذا لم يكن موجوداً
-- =============================================

ALTER TABLE public.categories 
ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT true;
COMMENT ON COLUMN public.categories.is_active IS 'حالة التفعيل';

-- =============================================
-- 3. إنشاء جدول المقاسات المعيارية (اختياري)
-- =============================================

CREATE TABLE IF NOT EXISTS public.product_sizes (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    name TEXT NOT NULL,
    description TEXT,
    sort_order INTEGER DEFAULT 0,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    UNIQUE(company_id, name)
);

COMMENT ON TABLE public.product_sizes IS 'المقاسات المعيارية للشركة';

-- =============================================
-- 4. إنشاء جدول الشركات الصانعة/الماركات
-- =============================================

CREATE TABLE IF NOT EXISTS public.manufacturers (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    name TEXT NOT NULL,
    name_en TEXT,
    logo_url TEXT,
    website TEXT,
    country TEXT,
    notes TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    UNIQUE(company_id, name)
);

COMMENT ON TABLE public.manufacturers IS 'الشركات الصانعة والماركات';

-- =============================================
-- 5. تفعيل RLS للجداول الجديدة
-- =============================================

ALTER TABLE IF EXISTS public.product_sizes ENABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS public.manufacturers ENABLE ROW LEVEL SECURITY;

-- =============================================
-- 6. سياسات الأمان للجداول الجديدة
-- =============================================

-- Product Sizes Policies
DROP POLICY IF EXISTS "ProductSizes_View_Member" ON public.product_sizes;
CREATE POLICY "ProductSizes_View_Member" ON public.product_sizes 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

DROP POLICY IF EXISTS "ProductSizes_Modify_Member" ON public.product_sizes;
CREATE POLICY "ProductSizes_Modify_Member" ON public.product_sizes 
FOR ALL USING (company_id IN (SELECT get_user_company_ids()));

-- Manufacturers Policies
DROP POLICY IF EXISTS "Manufacturers_View_Member" ON public.manufacturers;
CREATE POLICY "Manufacturers_View_Member" ON public.manufacturers 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

DROP POLICY IF EXISTS "Manufacturers_Modify_Member" ON public.manufacturers;
CREATE POLICY "Manufacturers_Modify_Member" ON public.manufacturers 
FOR ALL USING (company_id IN (SELECT get_user_company_ids()));

-- =============================================
-- 7. إنشاء فهارس للأداء
-- =============================================

CREATE INDEX IF NOT EXISTS idx_products_manufacturer ON public.products(manufacturer);
CREATE INDEX IF NOT EXISTS idx_products_size ON public.products(size);
CREATE INDEX IF NOT EXISTS idx_products_item_number ON public.products(item_number);
CREATE INDEX IF NOT EXISTS idx_products_category_id ON public.products(category_id);

CREATE INDEX IF NOT EXISTS idx_manufacturers_company ON public.manufacturers(company_id);
CREATE INDEX IF NOT EXISTS idx_product_sizes_company ON public.product_sizes(company_id);

-- =============================================
-- 8. إنشاء View محسّن للمخزون
-- =============================================

CREATE OR REPLACE VIEW public.inventory_view AS
SELECT 
    p.id,
    p.company_id,
    p.name,
    p.name_en,
    p.description,
    p.specifications,
    p.sku,
    p.barcode,
    p.item_number,
    p.manufacturer,
    p.size,
    p.category_id,
    c.name AS category_name,
    p.cost_price,
    p.sale_price,
    p.min_sale_price,
    p.tax_rate,
    p.check_stock,
    p.min_quantity,
    p.reorder_point,
    p.image_url,
    p.images,
    p.is_active,
    p.created_at,
    p.updated_at,
    -- Computed: Total stock across all warehouses
    COALESCE(
        (SELECT SUM(ps.quantity) 
         FROM public.product_stock ps 
         WHERE ps.product_id = p.id), 
        0
    ) AS total_quantity,
    -- Flag: Low stock
    CASE 
        WHEN COALESCE(
            (SELECT SUM(ps.quantity) FROM public.product_stock ps WHERE ps.product_id = p.id), 
            0
        ) <= p.min_quantity THEN true 
        ELSE false 
    END AS is_low_stock
FROM public.products p
LEFT JOIN public.categories c ON p.category_id = c.id;

COMMENT ON VIEW public.inventory_view IS 'عرض شامل للمخزون مع إجمالي الكميات وحالة المخزون';

-- =============================================
-- 9. ملخص التغييرات
-- =============================================
/*
التغييرات المضافة:

جدول products:
  - size: TEXT - المقاس
  - specifications: TEXT - المواصفات التفصيلية
  - manufacturer: TEXT - الشركة الصانعة
  - item_number: TEXT - رقم الصنف الداخلي
  - images: JSONB - مصفوفة صور المنتج

جداول جديدة:
  - product_sizes: المقاسات المعيارية
  - manufacturers: الشركات الصانعة

جدول categories:
  - is_active: BOOLEAN - حالة التفعيل

الأعمدة الموجودة مسبقاً:
  - category_id: UUID - نوع الصنف (موجود)
  - cost_price: DECIMAL - سعر التكلفة (موجود)
  - sale_price: DECIMAL - سعر البيع (موجود)
  - min_quantity: INTEGER - حد التنبيه للمخزون (موجود)
  - reorder_point: INTEGER - نقطة إعادة الطلب (موجود)
  - image_url: TEXT - الصورة الرئيسية (موجود)
*/
