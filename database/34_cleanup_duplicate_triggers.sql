-- ============================================================================
-- 34. CLEANUP DUPLICATE/ROGUE TRIGGERS
-- Removes legacy triggers found by inspection that cause ambiguous errors.
-- ============================================================================

-- 1. DROP ALL VARIATIONS OF TRIGGERS (Legacy & Current)
-- We drop everything to ensure a clean slate.

-- Purchase Items Triggers
DROP TRIGGER IF EXISTS update_purchase_totals_trigger ON public.purchase_items;
DROP TRIGGER IF EXISTS purchase_totals_trigger ON public.purchase_items;
DROP TRIGGER IF EXISTS update_totals_after_item_change ON public.purchase_items;
DROP TRIGGER IF EXISTS "update_purchase_totals_trigger" ON public.purchase_items;

-- Purchases Triggers
DROP TRIGGER IF EXISTS generate_purchase_bill_number_trigger ON public.purchases;
DROP TRIGGER IF EXISTS bill_number_trigger ON public.purchases;
DROP TRIGGER IF EXISTS "generate_purchase_bill_number_trigger" ON public.purchases;

-- 2. RE-CREATE ONLY THE CORRECT TRIGGERS
-- Linked to the safe functions created in Step 33

-- A. Purchase Totals (Using the safe 'update_purchase_totals' function)
CREATE TRIGGER purchase_totals_trigger 
AFTER INSERT OR UPDATE OR DELETE ON public.purchase_items
FOR EACH ROW EXECUTE FUNCTION update_purchase_totals();

-- B. Bill Number (Using the safe 'generate_bill_number' function)
CREATE TRIGGER bill_number_trigger 
BEFORE INSERT ON public.purchases
FOR EACH ROW EXECUTE FUNCTION generate_bill_number();

-- 3. VERIFY
-- If you run the check query again, you should only see 'purchase_totals_trigger' and 'bill_number_trigger'.
