-- =============================================================================
-- Migration: 20260124_create_inventory_view.sql
-- Description: إنشاء الـ View المفقود (inventory_view) الذي يطلبه التطبيق
--             يقوم بدمج المنتجات مع التصنيفات وحساب إجمالي المخزون.
-- Author: Assistant
-- Date: 2026-01-24
-- =============================================================================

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

-- Grant access to authenticated users
GRANT SELECT ON public.inventory_view TO authenticated;
