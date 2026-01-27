-- ==========================================
-- 44. FIX PURCHASE TRIGGERS SECURITY
-- ==========================================

-- 1. Update purchase calculation trigger to be SECURITY DEFINER
-- This allows it to see all items even if RLS hides them from the invoker
CREATE OR REPLACE FUNCTION update_purchase_totals() RETURNS TRIGGER AS $$
BEGIN
    UPDATE public.purchases p
    SET subtotal = (SELECT COALESCE(SUM(quantity*unit_price),0) FROM purchase_items WHERE purchase_id=p.id),
        tax_total = (SELECT COALESCE(SUM(tax_amount),0) FROM purchase_items WHERE purchase_id=p.id),
        grand_total = (SELECT COALESCE(SUM(total),0) FROM purchase_items WHERE purchase_id=p.id)
    WHERE id = COALESCE(NEW.purchase_id, OLD.purchase_id);
    RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER; -- <--- ADDED SECURITY DEFINER

-- 2. Update stock calculation trigger to be SECURITY DEFINER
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
