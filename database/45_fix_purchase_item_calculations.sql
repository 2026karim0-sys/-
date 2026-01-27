-- ==========================================
-- 45. FIX PURCHASE ITEM CALCULATIONS
-- ==========================================
-- The frontend sends 'total: 0' expecting the separate logic to handle it.
-- Since 'total' is a normal column, it just saves 0.
-- We need a trigger to force calculation BEFORE insert/update.

CREATE OR REPLACE FUNCTION public.calculate_purchase_item_totals_trigger()
RETURNS TRIGGER AS $$
BEGIN
    -- 1. Calculate Subtotal (Quantity * Unit Price)
    NEW.subtotal := COALESCE(NEW.quantity, 0) * COALESCE(NEW.unit_price, 0);

    -- 2. Calculate Tax Amount
    -- If tax_rate is null, assume 0 or keep existing. Here we assume 0 default if null.
    NEW.tax_amount := NEW.subtotal * (COALESCE(NEW.tax_rate, 0) / 100);

    -- 3. Calculate Final Total
    NEW.total := NEW.subtotal + NEW.tax_amount;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Drop existing if any (to be safe)
DROP TRIGGER IF EXISTS trg_calculate_purchase_item_totals ON public.purchase_items;

-- Create Trigger
CREATE TRIGGER trg_calculate_purchase_item_totals
BEFORE INSERT OR UPDATE ON public.purchase_items
FOR EACH ROW
EXECUTE FUNCTION public.calculate_purchase_item_totals_trigger();

-- Force update existing zero items (Repair Data)
UPDATE public.purchase_items
SET total = total -- Trigger will recalculate
WHERE total = 0 AND quantity > 0;
