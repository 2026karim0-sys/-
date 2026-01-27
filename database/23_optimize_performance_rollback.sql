-- ==========================================
-- 23 ROLLBACK. PERFORMANCE INDEXES
-- ==========================================

DROP INDEX IF EXISTS public.idx_products_company_id;
DROP INDEX IF EXISTS public.idx_partners_company_id;
DROP INDEX IF EXISTS public.idx_sales_company_id;
DROP INDEX IF EXISTS public.idx_purchases_company_id;
DROP INDEX IF EXISTS public.idx_warehouses_company_id;
DROP INDEX IF EXISTS public.idx_brands_company_id;
DROP INDEX IF EXISTS public.idx_product_types_company_id;
DROP INDEX IF EXISTS public.idx_categories_company_id;
DROP INDEX IF EXISTS public.idx_journal_entries_company_id;
DROP INDEX IF EXISTS public.idx_payments_company_id;
DROP INDEX IF EXISTS public.idx_user_companies_user_id;
DROP INDEX IF EXISTS public.idx_user_companies_company_id;

DROP INDEX IF EXISTS public.idx_products_category_id;
DROP INDEX IF EXISTS public.idx_products_brand_id;
DROP INDEX IF EXISTS public.idx_products_type_id;

DROP INDEX IF EXISTS public.idx_sales_customer_id;
DROP INDEX IF EXISTS public.idx_purchases_supplier_id;
DROP INDEX IF EXISTS public.idx_product_stock_product_id;
DROP INDEX IF EXISTS public.idx_product_stock_warehouse_id;
DROP INDEX IF EXISTS public.idx_product_stock_company_id;

DROP INDEX IF EXISTS public.idx_products_part_number;
DROP INDEX IF EXISTS public.idx_products_name;

DROP INDEX IF EXISTS public.idx_products_active;
DROP INDEX IF EXISTS public.idx_partners_active;
DROP INDEX IF EXISTS public.idx_warehouses_active;

DROP INDEX IF EXISTS public.idx_profiles_company_id;
