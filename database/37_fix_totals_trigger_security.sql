-- ==========================================
-- 37. FIX TOTALS TRIGGER SECURITY & RECALCULATE
-- ==========================================

-- 1. Drop existing trigger and function
DROP TRIGGER IF EXISTS purchase_totals_trigger ON public.purchase_items;
DROP FUNCTION IF EXISTS public.update_purchase_totals();

-- 2. Recreate Function with SECURITY DEFINER
-- This ensures the function runs with superuser privileges, ignoring RLS for calculation.
CREATE OR REPLACE FUNCTION public.update_purchase_totals()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE public.purchases p
    SET subtotal = (SELECT COALESCE(SUM(pi.quantity * pi.unit_price),0) FROM purchase_items pi WHERE pi.purchase_id = p.id),
        tax_total = (SELECT COALESCE(SUM(pi.tax_amount),0) FROM purchase_items pi WHERE pi.purchase_id = p.id),
        grand_total = (SELECT COALESCE(SUM(pi.total),0) FROM purchase_items pi WHERE pi.purchase_id = p.id),
        discount_total = (SELECT COALESCE(SUM(pi.discount_amount),0) FROM purchase_items pi WHERE pi.purchase_id = p.id)
    WHERE p.id = COALESCE(NEW.purchase_id, OLD.purchase_id);
    RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER; -- Critical Fix

-- 3. Recreate Trigger
CREATE TRIGGER purchase_totals_trigger
AFTER INSERT OR UPDATE OR DELETE ON public.purchase_items
FOR EACH ROW EXECUTE FUNCTION public.update_purchase_totals();

-- 4. Force Recalculation for ALL existing purchases
-- This dummy update will fire the trigger for every item, correcting the purchase headers.
DO $$
BEGIN
    RAISE NOTICE 'Recalculating totals for all purchases...';
    UPDATE public.purchase_items SET id = id;
END $$;
