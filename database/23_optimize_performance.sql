-- ==========================================
-- 23. PERFORMANCE INDEXES
-- Estimated Time: 2-3 Minutes
-- ==========================================

DO $$ 
BEGIN
    RAISE NOTICE 'Starting migration: 23_optimize_performance';

    -- 1. Core Tenant Index (company_id)
    -- These are critical for RLS performance because every query filters by company_id
    CREATE INDEX IF NOT EXISTS idx_products_company_id ON public.products(company_id);
    CREATE INDEX IF NOT EXISTS idx_partners_company_id ON public.partners(company_id);
    CREATE INDEX IF NOT EXISTS idx_sales_company_id ON public.sales(company_id);
    CREATE INDEX IF NOT EXISTS idx_purchases_company_id ON public.purchases(company_id);
    CREATE INDEX IF NOT EXISTS idx_warehouses_company_id ON public.warehouses(company_id);
    CREATE INDEX IF NOT EXISTS idx_brands_company_id ON public.brands(company_id);
    CREATE INDEX IF NOT EXISTS idx_product_types_company_id ON public.product_types(company_id);
    CREATE INDEX IF NOT EXISTS idx_categories_company_id ON public.categories(company_id);
    CREATE INDEX IF NOT EXISTS idx_journal_entries_company_id ON public.journal_entries(company_id);
    CREATE INDEX IF NOT EXISTS idx_payments_company_id ON public.payments(company_id);
    CREATE INDEX IF NOT EXISTS idx_user_companies_user_id ON public.user_companies(user_id);
    CREATE INDEX IF NOT EXISTS idx_user_companies_company_id ON public.user_companies(company_id);

    -- 2. Foreign Key Indexes
    -- These speed up joins (e.g., getting brand/category for a product)
    CREATE INDEX IF NOT EXISTS idx_products_category_id ON public.products(category_id);
    CREATE INDEX IF NOT EXISTS idx_products_brand_id ON public.products(brand_id);
    CREATE INDEX IF NOT EXISTS idx_products_type_id ON public.products(type_id);

    CREATE INDEX IF NOT EXISTS idx_sales_customer_id ON public.sales(customer_id);
    CREATE INDEX IF NOT EXISTS idx_purchases_supplier_id ON public.purchases(supplier_id);
    CREATE INDEX IF NOT EXISTS idx_product_stock_product_id ON public.product_stock(product_id);
    CREATE INDEX IF NOT EXISTS idx_product_stock_warehouse_id ON public.product_stock(warehouse_id);
    CREATE INDEX IF NOT EXISTS idx_product_stock_company_id ON public.product_stock(company_id);

    -- 3. Search Indexes
    CREATE INDEX IF NOT EXISTS idx_products_part_number ON public.products(part_number);
    CREATE INDEX IF NOT EXISTS idx_products_name ON public.products(name);

    -- 4. Partial Indexes (Performance Optimization for Active Records)
    CREATE INDEX IF NOT EXISTS idx_products_active ON public.products(company_id, is_active) WHERE is_active = true;
    CREATE INDEX IF NOT EXISTS idx_partners_active ON public.partners(company_id, is_active) WHERE is_active = true;
    CREATE INDEX IF NOT EXISTS idx_warehouses_active ON public.warehouses(company_id, is_active) WHERE is_active = true;

    -- 5. Profile & Auth
    CREATE INDEX IF NOT EXISTS idx_profiles_company_id ON public.profiles(company_id);

    RAISE NOTICE 'Migration 23_optimize_performance completed successfully';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Migration 23_optimize_performance FAILED: %', SQLERRM;
    RAISE;
END $$;

-- ANALYZE tables outside of transaction block for better stats management
ANALYZE public.products;
ANALYZE public.partners;
ANALYZE public.sales;
ANALYZE public.purchases;
ANALYZE public.product_stock;
