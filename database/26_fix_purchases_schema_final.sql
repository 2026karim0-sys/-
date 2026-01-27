-- ============================================================================
-- FIX MISSING COLUMNS IN PURCHASES & PURCHASE_ITEMS
-- ============================================================================

-- 1. Update 'purchases' table
ALTER TABLE public.purchases 
ADD COLUMN IF NOT EXISTS shipping_cost DECIMAL(20, 2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS supplier_invoice_ref TEXT;

-- 2. Update 'purchase_items' table
ALTER TABLE public.purchase_items
ADD COLUMN IF NOT EXISTS discount_amount DECIMAL(20, 2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS product_sku TEXT,
ADD COLUMN IF NOT EXISTS unit_id TEXT; 

-- 3. Consistency Updates for 'sales'
ALTER TABLE public.sales 
ADD COLUMN IF NOT EXISTS shipping_cost DECIMAL(20, 2) DEFAULT 0;

ALTER TABLE public.sale_items
ADD COLUMN IF NOT EXISTS discount_amount DECIMAL(20, 2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS product_sku TEXT,
ADD COLUMN IF NOT EXISTS unit_id TEXT;

-- ==========================================
-- RE APPLY RLS POLICIES WITH 'WITH CHECK'
-- ==========================================

-- 5. PURCHASES
ALTER TABLE public.purchases ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation for Purchases" ON public.purchases;
CREATE POLICY "Tenant Isolation for Purchases" ON public.purchases FOR ALL TO authenticated
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()))
    WITH CHECK (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 6. PURCHASE ITEMS
ALTER TABLE public.purchase_items ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation for Purchase Items" ON public.purchase_items;
CREATE POLICY "Tenant Isolation for Purchase Items" ON public.purchase_items FOR ALL TO authenticated
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()))
    WITH CHECK (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 7. REAPPLY TO SALES (Just in case, for unified approach)
ALTER TABLE public.sales ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation for Sales" ON public.sales;
CREATE POLICY "Tenant Isolation for Sales" ON public.sales FOR ALL TO authenticated
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()))
    WITH CHECK (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

ALTER TABLE public.sale_items ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation for Sale Items" ON public.sale_items;
CREATE POLICY "Tenant Isolation for Sale Items" ON public.sale_items FOR ALL TO authenticated
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()))
    WITH CHECK (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- Refresh schema cache
NOTIFY pgrst, 'reload schema';
