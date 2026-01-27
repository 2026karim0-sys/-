-- ============================================================================
-- 30. RESOLVE MISSING COLUMNS (SAFETY NET)
-- Adds common missing columns that might cause "Column does not exist" errors
-- ============================================================================

-- 1. Ensure 'description' exists in PURCHASES
ALTER TABLE public.purchases 
ADD COLUMN IF NOT EXISTS description TEXT;

-- 2. Ensure 'discount' exists in PURCHASES (Common typo for discount_total)
ALTER TABLE public.purchases 
ADD COLUMN IF NOT EXISTS discount DECIMAL(20, 2) DEFAULT 0;

-- 3. Ensure 'discount_total' exists in PURCHASES (Standard field)
ALTER TABLE public.purchases 
ADD COLUMN IF NOT EXISTS discount_total DECIMAL(20, 2) DEFAULT 0;

-- 4. Ensure 'description' exists in PURCHASE_ITEMS
ALTER TABLE public.purchase_items 
ADD COLUMN IF NOT EXISTS description TEXT;

-- 5. Ensure 'discount' exists in PURCHASE_ITEMS (Common typo for discount_amount)
ALTER TABLE public.purchase_items 
ADD COLUMN IF NOT EXISTS discount DECIMAL(20, 2) DEFAULT 0;

-- 6. Ensure 'discount_amount' exists in PURCHASE_ITEMS (Standard field)
ALTER TABLE public.purchase_items 
ADD COLUMN IF NOT EXISTS discount_amount DECIMAL(20, 2) DEFAULT 0;

-- 7. Fix Permissions for these new columns (Just in case)
GRANT ALL ON public.purchases TO authenticated;
GRANT ALL ON public.purchases TO service_role;
GRANT ALL ON public.purchase_items TO authenticated;
GRANT ALL ON public.purchase_items TO service_role;
