-- ============================================================================
-- 31. FIX AMBIGUOUS COLUMN REFERENCES 
-- Renaming function parameters to avoid clash with column names (purchase_id)
-- Includes DROP FUNCTION to allow parameter renaming
-- ============================================================================

-- 1. FIX: post_purchase
DROP FUNCTION IF EXISTS post_purchase(uuid, uuid); -- Required to change parameter names

CREATE OR REPLACE FUNCTION post_purchase(p_purchase_id UUID, p_user_id UUID)
RETURNS JSONB AS $$
DECLARE
    p public.purchases%ROWTYPE;
    item RECORD;
    current_qty DECIMAL;
    current_cost DECIMAL;
    new_wac DECIMAL;
    je_id UUID;
BEGIN
    -- 1. Lock Row (Use alias for table to be explicit)
    SELECT * INTO p FROM public.purchases WHERE id = p_purchase_id FOR UPDATE;
    
    -- 2. Validations
    IF p.status = 'posted' THEN 
        RETURN jsonb_build_object('success', false, 'message', 'تم ترحيل الفاتورة مسبقاً');
    END IF;
    
    -- Use table alias 'pi' for purchase_items to avoid ambiguity
    IF NOT EXISTS (SELECT 1 FROM public.purchase_items pi WHERE pi.purchase_id = p_purchase_id) THEN
        RETURN jsonb_build_object('success', false, 'message', 'لا يمكن ترحيل فاتورة فارغة'); 
    END IF;

    -- 3. Process Items
    FOR item IN SELECT * FROM public.purchase_items pi WHERE pi.purchase_id = p_purchase_id
    LOOP
        -- A. Calculate WAC
        SELECT COALESCE(SUM(quantity), 0) INTO current_qty 
        FROM public.product_stock ps
        WHERE ps.product_id = item.product_id AND ps.company_id = p.company_id;
        
        SELECT COALESCE(cost_price, 0) INTO current_cost FROM public.products pr WHERE pr.id = item.product_id;
        
        IF (current_qty + item.quantity) > 0 THEN
            new_wac := ((current_qty * current_cost) + (item.quantity * item.unit_price)) / (current_qty + item.quantity);
        ELSE
            new_wac := item.unit_price;
        END IF;

        -- B. Update Stock
        INSERT INTO public.product_stock (company_id, warehouse_id, product_id, quantity)
        VALUES (p.company_id, COALESCE(p.warehouse_id, (SELECT id FROM warehouses w WHERE w.company_id=p.company_id LIMIT 1)), item.product_id, item.quantity)
        ON CONFLICT (product_id, warehouse_id) 
        DO UPDATE SET quantity = product_stock.quantity + EXCLUDED.quantity;
        
        -- C. Update Product Master Cost
        UPDATE public.products SET cost_price = new_wac WHERE id = item.product_id;
    END LOOP;
    
    -- 4. Update Partner Balance
    IF p.payment_method = 'credit' THEN
        UPDATE public.partners 
        SET current_balance = COALESCE(current_balance,0) - p.grand_total 
        WHERE id = p.supplier_id;
    END IF;
    
    -- 5. Create Accounting Entry
    IF EXISTS (SELECT 1 FROM pg_tables WHERE tablename = 'journal_entries') THEN
        INSERT INTO public.journal_entries (
            company_id, entry_date, transaction_type, reference_id, description, status, total_debit, total_credit
        ) VALUES (
            p.company_id, p.date, 'purchase', p.id, 'Purchase Invoice #' || p.bill_number, 'posted', p.grand_total, p.grand_total
        ) RETURNING id INTO je_id;
    END IF;
    
    -- 6. Finalize Status
    UPDATE public.purchases 
    SET status = 'posted', 
        posted_at = NOW(), 
        journal_entry_id = je_id,
        updated_by = p_user_id
    WHERE id = p_purchase_id;
    
    RETURN jsonb_build_object('success', true, 'message', 'تم ترحيل الفاتورة بنجاح');
EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('success', false, 'message', 'خطأ في الترحيل: ' || SQLERRM);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 2. FIX: unpost_purchase
DROP FUNCTION IF EXISTS unpost_purchase(uuid, uuid);

CREATE OR REPLACE FUNCTION unpost_purchase(p_purchase_id UUID, p_user_id UUID)
RETURNS JSONB AS $$
DECLARE
    p public.purchases%ROWTYPE;
    item RECORD;
BEGIN
    SELECT * INTO p FROM public.purchases WHERE id = p_purchase_id FOR UPDATE;
    
    IF p.status != 'posted' THEN
        RETURN jsonb_build_object('success', false, 'message', 'الفاتورة غير مرحلة');
    END IF;
    
    -- Explicit alias for payments check
    IF EXISTS (SELECT 1 FROM public.payments pay WHERE pay.reference_id = p_purchase_id AND pay.reference_type='purchase') THEN
         RETURN jsonb_build_object('success', false, 'message', 'لا يمكن إلغاء الترحيل لوجود مدفوعات مرتبطة');
    END IF;
    
    -- Reverse Stock
    FOR item IN SELECT * FROM public.purchase_items pi WHERE pi.purchase_id = p_purchase_id
    LOOP
        UPDATE public.product_stock ps
        SET quantity = ps.quantity - item.quantity
        WHERE ps.product_id = item.product_id 
          AND ps.warehouse_id = COALESCE(p.warehouse_id, (SELECT id FROM warehouses w WHERE w.company_id=p.company_id LIMIT 1));
    END LOOP;
    
    -- Reverse Partner Balance
    IF p.payment_method = 'credit' THEN
        UPDATE public.partners 
        SET current_balance = COALESCE(current_balance,0) + p.grand_total 
        WHERE id = p.supplier_id;
    END IF;
    
    -- Void Journal
    UPDATE public.journal_entries SET status = 'voided' WHERE id = p.journal_entry_id;
    
    -- Reset Status
    UPDATE public.purchases 
    SET status = 'draft', posted_at = NULL, journal_entry_id = NULL, updated_by = p_user_id
    WHERE id = p_purchase_id;
    
    RETURN jsonb_build_object('success', true, 'message', 'تم إلغاء الترحيل');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 3. FIX: add_payment
DROP FUNCTION IF EXISTS add_payment(uuid, numeric, text, uuid);

CREATE OR REPLACE FUNCTION add_payment(
    p_purchase_id UUID,
    p_amount DECIMAL,
    p_method TEXT,
    p_user_id UUID
) RETURNS JSONB AS $$
DECLARE
    p public.purchases%ROWTYPE;
    remaining DECIMAL;
BEGIN
    SELECT * INTO p FROM public.purchases WHERE id = p_purchase_id FOR UPDATE;
    
    IF p.status != 'posted' THEN
        RETURN jsonb_build_object('success', false, 'message', 'يجب ترحيل الفاتورة قبل الدفع');
    END IF;
    
    remaining := p.grand_total - COALESCE(p.paid_amount, 0);
    IF p_amount > (remaining + 0.1) THEN
         RETURN jsonb_build_object('success', false, 'message', 'المبلغ يتجاوز المتبقي');
    END IF;
    
    -- Add Payment
    INSERT INTO public.payments (
        company_id, payment_date, amount, payment_method, reference_type, reference_id, description, created_by
    ) VALUES (
        p.company_id, CURRENT_DATE, p_amount, p_method, 'purchase', p_purchase_id, 'Payment for ' || p.bill_number, p_user_id
    );
    
    -- Update Purchase
    UPDATE public.purchases 
    SET paid_amount = COALESCE(paid_amount,0) + p_amount,
        payment_status = CASE 
            WHEN (COALESCE(paid_amount,0) + p_amount) >= grand_total THEN 'paid'
            ELSE 'partial'
        END
    WHERE id = p_purchase_id;
    
    UPDATE public.partners 
    SET current_balance = COALESCE(current_balance,0) + p_amount 
    WHERE id = p.supplier_id;
    
    RETURN jsonb_build_object('success', true, 'message', 'تم تسجيل الدفعة بنجاح');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 4. FIX: update_purchase_totals Trigger Function
CREATE OR REPLACE FUNCTION update_purchase_totals() RETURNS TRIGGER AS $$
BEGIN
    -- Use explicit aliases to allow column reference
    UPDATE public.purchases p
    SET subtotal = (SELECT COALESCE(SUM(pi.quantity * pi.unit_price),0) FROM purchase_items pi WHERE pi.purchase_id = p.id),
        tax_total = (SELECT COALESCE(SUM(pi.tax_amount),0) FROM purchase_items pi WHERE pi.purchase_id = p.id),
        grand_total = (SELECT COALESCE(SUM(pi.total),0) FROM purchase_items pi WHERE pi.purchase_id = p.id),
        -- Ensure defaults on missing cols
        discount_total = (SELECT COALESCE(SUM(pi.discount_amount),0) FROM purchase_items pi WHERE pi.purchase_id = p.id) 
    WHERE id = COALESCE(NEW.purchase_id, OLD.purchase_id);
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;


-- 5. FIX: RPC Wrappers (To ensure they also use safe parameter names)
-- These are often used by the frontend

DROP FUNCTION IF EXISTS rpc_post_purchase(uuid);
CREATE OR REPLACE FUNCTION rpc_post_purchase(p_purchase_id UUID) RETURNS JSONB AS $$
BEGIN 
    RETURN post_purchase(p_purchase_id, auth.uid()); 
END; 
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP FUNCTION IF EXISTS rpc_unpost_purchase(uuid);
CREATE OR REPLACE FUNCTION rpc_unpost_purchase(p_purchase_id UUID) RETURNS JSONB AS $$
BEGIN 
    RETURN unpost_purchase(p_purchase_id, auth.uid()); 
END; 
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP FUNCTION IF EXISTS rpc_add_payment(uuid, numeric, text);
CREATE OR REPLACE FUNCTION rpc_add_payment(p_purchase_id UUID, p_amount DECIMAL, p_method TEXT) RETURNS JSONB AS $$
BEGIN 
    RETURN add_payment(p_purchase_id, p_amount, p_method, auth.uid()); 
END; 
$$ LANGUAGE plpgsql SECURITY DEFINER;
