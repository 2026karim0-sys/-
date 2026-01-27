-- ==========================================
-- 50. FIX STATUS CHANGE TRIGGER TARGET
-- ==========================================
-- Problem: 'handle_purchase_status_change' was still updating 'products.stock_quantity'
-- instead of 'product_stock'. This causes stock to not appear when status changes to 'received'.

CREATE OR REPLACE FUNCTION public.handle_purchase_status_change()
RETURNS TRIGGER AS $$
DECLARE
    item RECORD;
    v_warehouse_id UUID;
    v_branch_id UUID;
    v_company_id UUID;
BEGIN
    v_company_id := NEW.company_id;

    -- 1. Determine Warehouse
    v_warehouse_id := NEW.warehouse_id;
    IF v_warehouse_id IS NULL THEN
         SELECT id, branch_id INTO v_warehouse_id, v_branch_id FROM public.warehouses 
         WHERE company_id = v_company_id 
         ORDER BY is_main DESC, created_at ASC 
         LIMIT 1;
    ELSE
         SELECT branch_id INTO v_branch_id FROM public.warehouses WHERE id = v_warehouse_id;
    END IF;

    -- 2. Handle Status Change: Draft -> Active (Posted/Completed/Received)
    IF (OLD.status = 'draft' AND NEW.status IN ('completed', 'posted', 'received')) THEN
        FOR item IN SELECT * FROM public.purchase_items WHERE purchase_id = NEW.id LOOP
            -- Update Stock in PRODUCT_STOCK
            UPDATE public.product_stock 
            SET quantity = quantity + item.quantity, updated_at = NOW()
            WHERE product_id = item.product_id AND warehouse_id = v_warehouse_id;

            -- If not found, Insert
            IF NOT FOUND THEN
                INSERT INTO public.product_stock (company_id, branch_id, warehouse_id, product_id, quantity)
                VALUES (v_company_id, v_branch_id, v_warehouse_id, item.product_id, item.quantity);
            END IF;
        END LOOP;
        
    -- 3. Handle Reversal: Active -> Void
    ELSIF (OLD.status IN ('completed', 'posted', 'received') AND NEW.status = 'void') THEN
        FOR item IN SELECT * FROM public.purchase_items WHERE purchase_id = NEW.id LOOP
            UPDATE public.product_stock
            SET quantity = quantity - item.quantity, updated_at = NOW()
            WHERE product_id = item.product_id AND warehouse_id = v_warehouse_id;
        END LOOP;
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
