-- ==========================================
-- 25 ROLLBACK. TAX RATES SETUP
-- ==========================================

DO $$ 
BEGIN
    ALTER TABLE public.products DROP COLUMN IF EXISTS tax_rate_id;
    ALTER TABLE public.sale_items DROP COLUMN IF EXISTS tax_rate_id;
    ALTER TABLE public.purchase_items DROP COLUMN IF EXISTS tax_rate_id;
    
    DROP TABLE IF EXISTS public.tax_rates;
END $$;
