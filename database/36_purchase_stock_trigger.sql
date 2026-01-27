-- ==========================================
-- 36. AUTOMATED STOCK UPDATES (تحديث المخزون تلقائياً)
-- ==========================================

-- Function to handle stock updates when purchase items are changed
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

        -- Only update stock if purchase is completed/posted
        IF v_purchase_status IN ('completed', 'posted') THEN
            -- UPDATE PRODUCTS TABLE (General Stock)
            UPDATE public.products
            SET stock_quantity = COALESCE(stock_quantity, 0) + NEW.quantity
            WHERE id = NEW.product_id;
            
            -- TODO: If allow storing warehouse_id in separate table, update it there too.
            -- For now, we assume simple product stock.
        END IF;

    ELSIF (TG_OP = 'DELETE') THEN
        v_company_id := OLD.company_id;
        
        SELECT status INTO v_purchase_status
        FROM public.purchases 
        WHERE id = OLD.purchase_id;

        IF v_purchase_status IN ('completed', 'posted') THEN
            UPDATE public.products
            SET stock_quantity = COALESCE(stock_quantity, 0) - OLD.quantity
            WHERE id = OLD.product_id;
        END IF;
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger for Purchase Items
DROP TRIGGER IF EXISTS trg_update_stock_on_purchase_item ON public.purchase_items;

CREATE TRIGGER trg_update_stock_on_purchase_item
AFTER INSERT OR DELETE ON public.purchase_items
FOR EACH ROW EXECUTE FUNCTION handle_purchase_item_stock();

-- ==========================================
-- Handle Status Change (Draft -> Completed)
-- ==========================================
CREATE OR REPLACE FUNCTION public.handle_purchase_status_change()
RETURNS TRIGGER AS $$
DECLARE
    item RECORD;
BEGIN
    -- If status changed from 'draft' to 'completed'/'posted'
    IF (OLD.status = 'draft' AND NEW.status IN ('completed', 'posted')) THEN
        FOR item IN SELECT * FROM public.purchase_items WHERE purchase_id = NEW.id LOOP
            UPDATE public.products
            SET stock_quantity = COALESCE(stock_quantity, 0) + item.quantity
            WHERE id = item.product_id;
        END LOOP;
        
    -- If reversed (e.g. voided)
    ELSIF (OLD.status IN ('completed', 'posted') AND NEW.status = 'void') THEN
        FOR item IN SELECT * FROM public.purchase_items WHERE purchase_id = NEW.id LOOP
            UPDATE public.products
            SET stock_quantity = COALESCE(stock_quantity, 0) - item.quantity
            WHERE id = item.product_id;
        END LOOP;
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS trg_purchase_status_stock ON public.purchases;

CREATE TRIGGER trg_purchase_status_stock
AFTER UPDATE OF status ON public.purchases
FOR EACH ROW EXECUTE FUNCTION handle_purchase_status_change();
