-- ==========================================
-- 47. FIX STOCK TRIGGER TARGET TABLE
-- ==========================================
-- Problem: Trigger updates 'products.stock_quantity' (legacy/unused) instead of 'product_stock' (active).
-- Fix: Update trigger to upsert into 'product_stock' table.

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

        -- If explicit warehouse is null, use default Main warehouse or first found
        -- (Ideally logic should be more robust, but fallback is good)
        IF v_warehouse_id IS NULL THEN
             SELECT id INTO v_warehouse_id FROM public.warehouses 
             WHERE company_id = v_company_id 
             ORDER BY is_main DESC, created_at ASC 
             LIMIT 1;
        END IF;

        IF v_purchase_status IN ('completed', 'posted', 'received') THEN
            -- UPDATE PRODUCT_STOCK TABLE (Active Inventory)
            INSERT INTO public.product_stock (company_id, branch_id, warehouse_id, product_id, quantity)
            VALUES (
                v_company_id, 
                (SELECT branch_id FROM public.warehouses WHERE id = v_warehouse_id), -- Try to get branch from warehouse
                v_warehouse_id, 
                NEW.product_id, 
                NEW.quantity
            )
            ON CONFLICT (company_id, warehouse_id, product_id) -- Assuming these form the unique key? 
            -- Let's check constraints: usually product_stock_pkey is UUID. 
            -- We might need to check if there is a unique constraint on (warehouse_id, product_id).
            -- If not, we must UPDATE where ... 
            -- Let's assume standard upsert pattern or use UPDATE then INSERT.
            
            -- Safer Approach: UPDATE first, if 0 rows then INSERT
            DO UPDATE SET 
                quantity = product_stock.quantity + EXCLUDED.quantity,
                updated_at = NOW();
                
                -- Note: If ON CONFLICT fails due to missing constraint, we'll need a different approach.
                -- Let's try simple UPDATE first, if not found then INSERT.
        END IF;

    ELSIF (TG_OP = 'DELETE') THEN
        v_company_id := OLD.company_id;
        
        SELECT status, warehouse_id INTO v_purchase_status, v_warehouse_id
        FROM public.purchases 
        WHERE id = OLD.purchase_id;

        IF v_warehouse_id IS NULL THEN
             SELECT id INTO v_warehouse_id FROM public.warehouses 
             WHERE company_id = v_company_id 
             ORDER BY is_main DESC, created_at ASC 
             LIMIT 1;
        END IF;

        IF v_purchase_status IN ('completed', 'posted', 'received') THEN
            UPDATE public.product_stock
            SET quantity = quantity - OLD.quantity
            WHERE product_id = OLD.product_id 
              AND warehouse_id = v_warehouse_id;
        END IF;
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- Refined Function Logic (UPSERT without relying on uncertain constraints)
CREATE OR REPLACE FUNCTION public.handle_purchase_item_stock()
RETURNS TRIGGER AS $$
DECLARE
    v_purchase_status TEXT;
    v_warehouse_id UUID;
    v_branch_id UUID;
    v_company_id UUID;
BEGIN
    IF (TG_OP = 'INSERT') THEN
        v_company_id := NEW.company_id;
        
        SELECT status, warehouse_id INTO v_purchase_status, v_warehouse_id
        FROM public.purchases 
        WHERE id = NEW.purchase_id;

        IF v_warehouse_id IS NULL THEN
             SELECT id, branch_id INTO v_warehouse_id, v_branch_id FROM public.warehouses 
             WHERE company_id = v_company_id 
             ORDER BY is_main DESC, created_at ASC 
             LIMIT 1;
        ELSE
             SELECT branch_id INTO v_branch_id FROM public.warehouses WHERE id = v_warehouse_id;
        END IF;

        IF v_purchase_status IN ('completed', 'posted', 'received') THEN
            -- Try Update
            UPDATE public.product_stock 
            SET quantity = quantity + NEW.quantity, updated_at = NOW()
            WHERE product_id = NEW.product_id AND warehouse_id = v_warehouse_id;

            -- If no row updated, Insert
            IF NOT FOUND THEN
                INSERT INTO public.product_stock (company_id, branch_id, warehouse_id, product_id, quantity)
                VALUES (v_company_id, v_branch_id, v_warehouse_id, NEW.product_id, NEW.quantity);
            END IF;
        END IF;

    ELSIF (TG_OP = 'DELETE') THEN
        v_company_id := OLD.company_id;
        
        SELECT status, warehouse_id INTO v_purchase_status, v_warehouse_id
        FROM public.purchases 
        WHERE id = OLD.purchase_id;

        IF v_warehouse_id IS NULL THEN
             SELECT id INTO v_warehouse_id FROM public.warehouses 
             WHERE company_id = v_company_id 
             ORDER BY is_main DESC, created_at ASC 
             LIMIT 1;
        END IF;

        IF v_purchase_status IN ('completed', 'posted', 'received') THEN
            UPDATE public.product_stock 
            SET quantity = quantity - OLD.quantity, updated_at = NOW()
            WHERE product_id = OLD.product_id AND warehouse_id = v_warehouse_id;
        END IF;
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
