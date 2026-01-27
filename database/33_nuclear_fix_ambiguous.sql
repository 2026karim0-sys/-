-- ============================================================================
-- 33. NUCLEAR FIX: AMBIGUOUS REFERENCES
-- Drops ALL related functions and triggers to ensure no stale code remains.
-- Recreates logic with strict naming conventions (_param suffix).
-- ============================================================================

-- 1. DROP EVERYTHING (Clean Slate)
DROP TRIGGER IF EXISTS purchase_totals_trigger ON public.purchase_items;
DROP TRIGGER IF EXISTS update_totals_after_item_change ON public.purchase_items;
DROP TRIGGER IF EXISTS bill_number_trigger ON public.purchases;

DROP FUNCTION IF EXISTS update_purchase_totals() CASCADE;
DROP FUNCTION IF EXISTS generate_bill_number() CASCADE;

-- Drop RPCs (Old & New names)
DROP FUNCTION IF EXISTS rpc_post_purchase(uuid);
DROP FUNCTION IF EXISTS rpc_unpost_purchase(uuid);
DROP FUNCTION IF EXISTS rpc_add_payment(uuid, numeric, text);

-- Drop Core Functions (Old & New signatures)
DROP FUNCTION IF EXISTS post_purchase(uuid, uuid);
DROP FUNCTION IF EXISTS unpost_purchase(uuid, uuid);
DROP FUNCTION IF EXISTS add_payment(uuid, numeric, text, uuid);

-- ============================================================================
-- 2. RECREATE CORE FUNCTIONS (Strict Naming)
-- ============================================================================

-- A. POST PURCHASE
CREATE OR REPLACE FUNCTION post_purchase(param_purchase_id UUID, param_user_id UUID)
RETURNS JSONB AS $$
DECLARE
    rec_purchase public.purchases%ROWTYPE;
    rec_item RECORD;
    var_current_qty DECIMAL;
    var_current_cost DECIMAL;
    var_new_wac DECIMAL;
    var_je_id UUID;
BEGIN
    -- 1. Lock Row
    SELECT * INTO rec_purchase FROM public.purchases p WHERE p.id = param_purchase_id FOR UPDATE;
    
    -- 2. Validations
    IF rec_purchase.status = 'posted' THEN 
        RETURN jsonb_build_object('success', false, 'message', 'تم ترحيل الفاتورة مسبقاً');
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM public.purchase_items pi WHERE pi.purchase_id = param_purchase_id) THEN
        RETURN jsonb_build_object('success', false, 'message', 'لا يمكن ترحيل فاتورة فارغة'); 
    END IF;

    -- 3. Process Items
    FOR rec_item IN SELECT * FROM public.purchase_items pi WHERE pi.purchase_id = param_purchase_id
    LOOP
        -- A. Calculate WAC
        SELECT COALESCE(SUM(ps.quantity), 0) INTO var_current_qty 
        FROM public.product_stock ps
        WHERE ps.product_id = rec_item.product_id AND ps.company_id = rec_purchase.company_id;
        
        SELECT COALESCE(pr.cost_price, 0) INTO var_current_cost 
        FROM public.products pr 
        WHERE pr.id = rec_item.product_id;
        
        IF (var_current_qty + rec_item.quantity) > 0 THEN
            var_new_wac := ((var_current_qty * var_current_cost) + (rec_item.quantity * rec_item.unit_price)) / (var_current_qty + rec_item.quantity);
        ELSE
            var_new_wac := rec_item.unit_price;
        END IF;

        -- B. Update Stock
        INSERT INTO public.product_stock (company_id, warehouse_id, product_id, quantity)
        VALUES (
            rec_purchase.company_id, 
            COALESCE(rec_purchase.warehouse_id, (SELECT w.id FROM warehouses w WHERE w.company_id=rec_purchase.company_id LIMIT 1)), 
            rec_item.product_id, 
            rec_item.quantity
        )
        ON CONFLICT (product_id, warehouse_id) 
        DO UPDATE SET quantity = product_stock.quantity + EXCLUDED.quantity;
        
        -- C. Update Product Master Cost
        UPDATE public.products pr SET cost_price = var_new_wac WHERE pr.id = rec_item.product_id;
    END LOOP;
    
    -- 4. Update Partner Balance
    IF rec_purchase.payment_method = 'credit' THEN
        UPDATE public.partners pa
        SET current_balance = COALESCE(pa.current_balance,0) - rec_purchase.grand_total 
        WHERE pa.id = rec_purchase.supplier_id;
    END IF;
    
    -- 5. Create Accounting Entry
    IF EXISTS (SELECT 1 FROM pg_tables WHERE tablename = 'journal_entries') THEN
        INSERT INTO public.journal_entries (
            company_id, entry_date, transaction_type, reference_id, description, status, total_debit, total_credit
        ) VALUES (
            rec_purchase.company_id, rec_purchase.date, 'purchase', rec_purchase.id, 'Purchase Invoice #' || rec_purchase.bill_number, 'posted', rec_purchase.grand_total, rec_purchase.grand_total
        ) RETURNING id INTO var_je_id;
    END IF;
    
    -- 6. Finalize Status
    UPDATE public.purchases p
    SET status = 'posted', 
        posted_at = NOW(), 
        journal_entry_id = var_je_id,
        updated_by = param_user_id
    WHERE p.id = param_purchase_id;
    
    RETURN jsonb_build_object('success', true, 'message', 'تم ترحيل الفاتورة بنجاح');
EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('success', false, 'message', 'خطأ في الترحيل: ' || SQLERRM);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- B. UNPOST PURCHASE
CREATE OR REPLACE FUNCTION unpost_purchase(param_purchase_id UUID, param_user_id UUID)
RETURNS JSONB AS $$
DECLARE
    rec_purchase public.purchases%ROWTYPE;
    rec_item RECORD;
BEGIN
    SELECT * INTO rec_purchase FROM public.purchases p WHERE p.id = param_purchase_id FOR UPDATE;
    
    IF rec_purchase.status != 'posted' THEN
        RETURN jsonb_build_object('success', false, 'message', 'الفاتورة غير مرحلة');
    END IF;
    
    IF EXISTS (SELECT 1 FROM public.payments pay WHERE pay.reference_id = param_purchase_id AND pay.reference_type='purchase') THEN
         RETURN jsonb_build_object('success', false, 'message', 'لا يمكن إلغاء الترحيل لوجود مدفوعات مرتبطة');
    END IF;
    
    -- Reverse Stock
    FOR rec_item IN SELECT * FROM public.purchase_items pi WHERE pi.purchase_id = param_purchase_id
    LOOP
        UPDATE public.product_stock ps
        SET quantity = ps.quantity - rec_item.quantity
        WHERE ps.product_id = rec_item.product_id 
          AND ps.warehouse_id = COALESCE(rec_purchase.warehouse_id, (SELECT w.id FROM warehouses w WHERE w.company_id=rec_purchase.company_id LIMIT 1));
    END LOOP;
    
    -- Reverse Partner Balance
    IF rec_purchase.payment_method = 'credit' THEN
        UPDATE public.partners pa
        SET current_balance = COALESCE(pa.current_balance,0) + rec_purchase.grand_total 
        WHERE pa.id = rec_purchase.supplier_id;
    END IF;
    
    -- Void Journal
    UPDATE public.journal_entries je SET status = 'voided' WHERE je.id = rec_purchase.journal_entry_id;
    
    -- Reset Status
    UPDATE public.purchases p
    SET status = 'draft', posted_at = NULL, journal_entry_id = NULL, updated_by = param_user_id
    WHERE p.id = param_purchase_id;
    
    RETURN jsonb_build_object('success', true, 'message', 'تم إلغاء الترحيل');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- C. ADD PAYMENT
CREATE OR REPLACE FUNCTION add_payment(
    param_purchase_id UUID,
    param_amount DECIMAL,
    param_method TEXT,
    param_user_id UUID
) RETURNS JSONB AS $$
DECLARE
    rec_purchase public.purchases%ROWTYPE;
    var_remaining DECIMAL;
BEGIN
    SELECT * INTO rec_purchase FROM public.purchases p WHERE p.id = param_purchase_id FOR UPDATE;
    
    IF rec_purchase.status != 'posted' THEN
        RETURN jsonb_build_object('success', false, 'message', 'يجب ترحيل الفاتورة قبل الدفع');
    END IF;
    
    var_remaining := rec_purchase.grand_total - COALESCE(rec_purchase.paid_amount, 0);
    IF param_amount > (var_remaining + 0.1) THEN
         RETURN jsonb_build_object('success', false, 'message', 'المبلغ يتجاوز المتبقي');
    END IF;
    
    -- Add Payment
    INSERT INTO public.payments (
        company_id, payment_date, amount, payment_method, reference_type, reference_id, description, created_by
    ) VALUES (
        rec_purchase.company_id, CURRENT_DATE, param_amount, param_method, 'purchase', param_purchase_id, 'Payment for ' || rec_purchase.bill_number, param_user_id
    );
    
    -- Update Purchase
    UPDATE public.purchases p
    SET paid_amount = COALESCE(p.paid_amount,0) + param_amount,
        payment_status = CASE 
            WHEN (COALESCE(p.paid_amount,0) + param_amount) >= p.grand_total THEN 'paid'
            ELSE 'partial'
        END
    WHERE p.id = param_purchase_id;
    
    UPDATE public.partners pa
    SET current_balance = COALESCE(pa.current_balance,0) + param_amount 
    WHERE pa.id = rec_purchase.supplier_id;
    
    RETURN jsonb_build_object('success', true, 'message', 'تم تسجيل الدفعة بنجاح');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- ============================================================================
-- 3. RECREATE TRIGGERS & HELPERS
-- ============================================================================

-- A. Update Purchase Totals
CREATE OR REPLACE FUNCTION update_purchase_totals() RETURNS TRIGGER AS $$
BEGIN
    UPDATE public.purchases p
    SET subtotal = (SELECT COALESCE(SUM(pi.quantity * pi.unit_price),0) FROM purchase_items pi WHERE pi.purchase_id = p.id),
        tax_total = (SELECT COALESCE(SUM(pi.tax_amount),0) FROM purchase_items pi WHERE pi.purchase_id = p.id),
        grand_total = (SELECT COALESCE(SUM(pi.total),0) FROM purchase_items pi WHERE pi.purchase_id = p.id),
        discount_total = (SELECT COALESCE(SUM(pi.discount_amount),0) FROM purchase_items pi WHERE pi.purchase_id = p.id) 
    WHERE p.id = COALESCE(NEW.purchase_id, OLD.purchase_id);
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER purchase_totals_trigger 
AFTER INSERT OR UPDATE OR DELETE ON public.purchase_items
FOR EACH ROW EXECUTE FUNCTION update_purchase_totals();

-- B. Bill Number Generator
CREATE OR REPLACE FUNCTION generate_bill_number() RETURNS TRIGGER AS $$
BEGIN
    IF NEW.bill_number IS NULL THEN
        NEW.bill_number := 'PUR-' || to_char(now(), 'YYMM') || '-' || floor(random() * 100000)::text;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER bill_number_trigger 
BEFORE INSERT ON public.purchases
FOR EACH ROW EXECUTE FUNCTION generate_bill_number();


-- ============================================================================
-- 4. RECREATE RPC WRAPPERS (New Safe Params)
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_post_purchase(param_purchase_id UUID) RETURNS JSONB AS $$
BEGIN 
    RETURN post_purchase(param_purchase_id, auth.uid()); 
END; 
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION rpc_unpost_purchase(param_purchase_id UUID) RETURNS JSONB AS $$
BEGIN 
    RETURN unpost_purchase(param_purchase_id, auth.uid()); 
END; 
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION rpc_add_payment(param_purchase_id UUID, param_amount DECIMAL, param_method TEXT) RETURNS JSONB AS $$
BEGIN 
    RETURN add_payment(param_purchase_id, param_amount, param_method, auth.uid()); 
END; 
$$ LANGUAGE plpgsql SECURITY DEFINER;
