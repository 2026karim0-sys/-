-- ==========================================
-- 46. FIX STOCK TRIGGER STATUS
-- ==========================================
-- Problem: App saves status as 'received', but triggers only check for 'completed' or 'posted'.
-- Fix: Update both triggers to include 'received'.

-- 1. Update Helper Function for Item Changes (Insert/Delete Items)
CREATE OR REPLACE FUNCTION public.handle_purchase_item_stock()
RETURNS TRIGGER AS $$
DECLARE
    v_purchase_status TEXT;
    v_warehouse_id UUID;
    v_company_id UUID;
BEGIN
    -- 1. Determine Operation Type and IDs
    IF (TG_OP = 'INSERT') THEN
        v_company_id := NEW.company_id;
        
        -- Get Parent Purchase Status & Warehouse
        SELECT status, warehouse_id INTO v_purchase_status, v_warehouse_id
        FROM public.purchases 
        WHERE id = NEW.purchase_id;

        -- ADDED 'received' to the check
        IF v_purchase_status IN ('completed', 'posted', 'received') THEN
            -- UPDATE PRODUCTS TABLE (General Stock)
            UPDATE public.products
            SET stock_quantity = COALESCE(stock_quantity, 0) + NEW.quantity
            WHERE id = NEW.product_id;
        END IF;

    ELSIF (TG_OP = 'DELETE') THEN
        v_company_id := OLD.company_id;
        
        SELECT status INTO v_purchase_status
        FROM public.purchases 
        WHERE id = OLD.purchase_id;

        -- ADDED 'received' to the check
        IF v_purchase_status IN ('completed', 'posted', 'received') THEN
            UPDATE public.products
            SET stock_quantity = COALESCE(stock_quantity, 0) - OLD.quantity
            WHERE id = OLD.product_id;
        END IF;
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 2. Update Helper Function for Status Changes (Draft -> Received)
CREATE OR REPLACE FUNCTION public.handle_purchase_status_change()
RETURNS TRIGGER AS $$
DECLARE
    item RECORD;
BEGIN
    -- If status changed from 'draft' to 'completed'/'posted'/'received'
    IF (OLD.status = 'draft' AND NEW.status IN ('completed', 'posted', 'received')) THEN
        FOR item IN SELECT * FROM public.purchase_items WHERE purchase_id = NEW.id LOOP
            UPDATE public.products
            SET stock_quantity = COALESCE(stock_quantity, 0) + item.quantity
            WHERE id = item.product_id;
        END LOOP;
        
    -- If reversed (e.g. voided)
    ELSIF (OLD.status IN ('completed', 'posted', 'received') AND NEW.status = 'void') THEN
        FOR item IN SELECT * FROM public.purchase_items WHERE purchase_id = NEW.id LOOP
            UPDATE public.products
            SET stock_quantity = COALESCE(stock_quantity, 0) - item.quantity
            WHERE id = item.product_id;
        END LOOP;
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 3. Retroactive Fix (Optional but helpful)
-- If there are any 'received' purchases that didn't update stock (because trigger missed them),
-- we could force an update. But that's risky if we double count. 
-- Safer: User manually toggles status or re-creates.
-- We will just LOG that the fix is applied.
DO $$
BEGIN
    RAISE NOTICE 'Updated stock triggers to handle received status';
END $$;
