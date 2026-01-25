-- =============================================================================
-- Migration: 20260124_fix_discount_columns.sql
-- Description: تحويل discount_amount من عمود محسوب إلى عمود عادي قابل للإدخال
--             وإعادة إنشاء الأعمدة المحسوبة (tax_amount, total) لتعكس هذا التغيير.
-- Author: Assistant
-- Date: 2026-01-24
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Fix purchase_items table
-- -----------------------------------------------------------------------------

-- Drop dependent generated columns first
ALTER TABLE public.purchase_items DROP COLUMN IF EXISTS tax_amount;
ALTER TABLE public.purchase_items DROP COLUMN IF EXISTS total;

-- Fix discount_amount (if it was generated, drop and recreate as normal)
-- If it exists as generated:
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'purchase_items' 
        AND column_name = 'discount_amount' 
        AND is_generated = 'ALWAYS'
    ) THEN
        ALTER TABLE public.purchase_items DROP COLUMN discount_amount;
    END IF;
END $$;

-- Ensure discount_amount is a normal column
ALTER TABLE public.purchase_items ADD COLUMN IF NOT EXISTS discount_amount DECIMAL(20, 4) DEFAULT 0;

-- Re-add generated columns referencing the normal discount_amount
ALTER TABLE public.purchase_items ADD COLUMN tax_amount DECIMAL(20, 4) GENERATED ALWAYS AS (
    (quantity * cost_price - COALESCE(discount_amount, 0)) * (tax_rate / 100)
) STORED;

ALTER TABLE public.purchase_items ADD COLUMN total DECIMAL(20, 2) GENERATED ALWAYS AS (
    (quantity * cost_price - COALESCE(discount_amount, 0)) * (1 + tax_rate / 100)
) STORED;


-- -----------------------------------------------------------------------------
-- 2. Fix sale_items table (Doing the same for consistency)
-- -----------------------------------------------------------------------------

-- Drop dependent generated columns first
ALTER TABLE public.sale_items DROP COLUMN IF EXISTS tax_amount;
ALTER TABLE public.sale_items DROP COLUMN IF EXISTS total;

-- Fix discount_amount
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'sale_items' 
        AND column_name = 'discount_amount' 
        AND is_generated = 'ALWAYS'
    ) THEN
        ALTER TABLE public.sale_items DROP COLUMN discount_amount;
    END IF;
END $$;

-- Ensure discount_amount is a normal column
ALTER TABLE public.sale_items ADD COLUMN IF NOT EXISTS discount_amount DECIMAL(20, 4) DEFAULT 0;

-- Re-add generated columns referencing the normal discount_amount
ALTER TABLE public.sale_items ADD COLUMN tax_amount DECIMAL(20, 4) GENERATED ALWAYS AS (
    (quantity * unit_price - COALESCE(discount_amount, 0)) * (tax_rate / 100)
) STORED;

ALTER TABLE public.sale_items ADD COLUMN total DECIMAL(20, 2) GENERATED ALWAYS AS (
    (quantity * unit_price - COALESCE(discount_amount, 0)) * (1 + tax_rate / 100)
) STORED;

-- -----------------------------------------------------------------------------
-- 3. Add RLS Policies for INSERT on items (Security Fix)
-- -----------------------------------------------------------------------------
ALTER TABLE public.purchase_items ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "PurchaseItems_Insert" ON public.purchase_items;

CREATE POLICY "PurchaseItems_Insert" ON public.purchase_items
FOR INSERT
WITH CHECK (
    EXISTS (
        SELECT 1 FROM public.purchases p
        WHERE p.id = purchase_items.purchase_id
        AND EXISTS (
            SELECT 1 FROM public.user_companies uc
            WHERE uc.user_id = auth.uid()
            AND uc.company_id = p.company_id
        )
    )
);

ALTER TABLE public.sale_items ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "SaleItems_Insert" ON public.sale_items;

CREATE POLICY "SaleItems_Insert" ON public.sale_items
FOR INSERT
WITH CHECK (
    EXISTS (
        SELECT 1 FROM public.sales s
        WHERE s.id = sale_items.sale_id
        AND EXISTS (
            SELECT 1 FROM public.user_companies uc
            WHERE uc.user_id = auth.uid()
            AND uc.company_id = s.company_id
        )
    )
);
