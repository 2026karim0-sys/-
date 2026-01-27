-- ============================================================================
-- PURCHASES MODULE - FINAL OPTIMIZED & TIED TO FRONTEND
-- ============================================================================

-- 1. Schema Updates (Matching Frontend Types)
ALTER TABLE public.purchases 
ADD COLUMN IF NOT EXISTS posted_at TIMESTAMP WITH TIME ZONE,
ADD COLUMN IF NOT EXISTS payment_status TEXT DEFAULT 'unpaid', -- unpaid, partial, paid
ADD COLUMN IF NOT EXISTS journal_entry_id UUID,
ADD COLUMN IF NOT EXISTS project_id UUID,
ADD COLUMN IF NOT EXISTS employee_id UUID;

-- 2. Payments Table (Frontend: 'Payment' interface)
CREATE TABLE IF NOT EXISTS public.payments (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    company_id UUID NOT NULL REFERENCES public.companies(id),
    payment_date DATE DEFAULT CURRENT_DATE,
    amount DECIMAL(20,2) NOT NULL CHECK (amount > 0),
    payment_method TEXT NOT NULL, -- cash, bank, credit etc
    reference_type TEXT NOT NULL, -- 'purchase'
    reference_id UUID NOT NULL,
    description TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id)
);

-- 3. Core RPC Functions (Directly callable from Frontend)

-- RPC: Post Purchase (The main action button)
-- Combines: Stock Update + Cost Calculation + Accounting + Partner Balance
CREATE OR REPLACE FUNCTION post_purchase(purchase_id UUID, user_id UUID)
RETURNS JSONB AS $$
DECLARE
    p public.purchases%ROWTYPE;
    item RECORD;
    current_qty DECIMAL;
    current_cost DECIMAL;
    new_wac DECIMAL;
    je_id UUID;
BEGIN
    -- 1. Lock Row
    SELECT * INTO p FROM public.purchases WHERE id = purchase_id FOR UPDATE;
    
    -- 2. Validations
    IF p.status = 'posted' THEN 
        RETURN jsonb_build_object('success', false, 'message', 'تم ترحيل الفاتورة مسبقاً');
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM public.purchase_items WHERE purchase_id = purchase_id) THEN
        RETURN jsonb_build_object('success', false, 'message', 'لا يمكن ترحيل فاتورة فارغة'); 
    END IF;

    -- 3. Process Items
    FOR item IN SELECT * FROM public.purchase_items WHERE purchase_id = purchase_id
    LOOP
        -- A. Calculate WAC (BEFORE inserting new stock to avoid double counting)
        SELECT COALESCE(SUM(quantity), 0) INTO current_qty 
        FROM public.product_stock 
        WHERE product_id = item.product_id AND company_id = p.company_id;
        
        SELECT COALESCE(cost_price, 0) INTO current_cost FROM public.products WHERE id = item.product_id;
        
        -- Formula: ((OldQty * OldCost) + (NewQty * NewPrice)) / (OldQty + NewQty)
        IF (current_qty + item.quantity) > 0 THEN
            new_wac := ((current_qty * current_cost) + (item.quantity * item.unit_price)) / (current_qty + item.quantity);
        ELSE
            new_wac := item.unit_price;
        END IF;

        -- B. Update Stock
        INSERT INTO public.product_stock (company_id, warehouse_id, product_id, quantity)
        VALUES (p.company_id, COALESCE(p.warehouse_id, (SELECT id FROM warehouses WHERE company_id=p.company_id LIMIT 1)), item.product_id, item.quantity)
        ON CONFLICT (product_id, warehouse_id) 
        DO UPDATE SET quantity = product_stock.quantity + EXCLUDED.quantity;
        
        -- C. Update Product Master Cost
        UPDATE public.products SET cost_price = new_wac WHERE id = item.product_id;
    END LOOP;
    
    -- 4. Update Partner Balance (Credit Purchase)
    IF p.payment_method = 'credit' THEN
        -- Assuming 'balance' is positive for Debit (They owe us) and Negative for Credit (We owe them)
        -- Or simple 'balance' field. Let's assume standard: We subtract from balance if we owe them.
        UPDATE public.partners 
        SET current_balance = COALESCE(current_balance,0) - p.grand_total 
        WHERE id = p.supplier_id;
    END IF;
    
    -- 5. Create Accounting Entry (Journal)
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
        updated_by = user_id
    WHERE id = purchase_id;
    
    RETURN jsonb_build_object('success', true, 'message', 'تم ترحيل الفاتورة بنجاح');
EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('success', false, 'message', 'خطأ في الترحيل: ' || SQLERRM);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- RPC: Unpost Purchase (Reverse Action)
CREATE OR REPLACE FUNCTION unpost_purchase(purchase_id UUID, user_id UUID)
RETURNS JSONB AS $$
DECLARE
    p public.purchases%ROWTYPE;
    item RECORD;
BEGIN
    SELECT * INTO p FROM public.purchases WHERE id = purchase_id FOR UPDATE;
    
    IF p.status != 'posted' THEN
        RETURN jsonb_build_object('success', false, 'message', 'الفاتورة غير مرحلة');
    END IF;
    
    -- Check Access / Conditions
    IF EXISTS (SELECT 1 FROM public.payments WHERE reference_id = purchase_id AND reference_type='purchase') THEN
         RETURN jsonb_build_object('success', false, 'message', 'لا يمكن إلغاء الترحيل لوجود مدفوعات مرتبطة');
    END IF;
    
    -- Reverse Stock
    FOR item IN SELECT * FROM public.purchase_items WHERE purchase_id = purchase_id
    LOOP
        UPDATE public.product_stock 
        SET quantity = quantity - item.quantity
        WHERE product_id = item.product_id 
          AND warehouse_id = COALESCE(p.warehouse_id, (SELECT id FROM warehouses WHERE company_id=p.company_id LIMIT 1));
          
        -- Note: Reversing WAC perfectly is hard without history. We leave cost as is or implement complex reversal.
        -- Use logic from previous script if strict accuracy needed. For simplicity/safety, we often skip WAC rollback or reset to prev if stored.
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
    SET status = 'draft', posted_at = NULL, journal_entry_id = NULL, updated_by = user_id
    WHERE id = purchase_id;
    
    RETURN jsonb_build_object('success', true, 'message', 'تم إلغاء الترحيل');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- RPC: Add Payment
CREATE OR REPLACE FUNCTION add_payment(
    purchase_id UUID,
    amount DECIMAL,
    method TEXT,
    user_id UUID
) RETURNS JSONB AS $$
DECLARE
    p public.purchases%ROWTYPE;
    remaining DECIMAL;
BEGIN
    SELECT * INTO p FROM public.purchases WHERE id = purchase_id FOR UPDATE;
    
    IF p.status != 'posted' THEN
        RETURN jsonb_build_object('success', false, 'message', 'يجب ترحيل الفاتورة قبل الدفع');
    END IF;
    
    remaining := p.grand_total - COALESCE(p.paid_amount, 0);
    IF amount > (remaining + 0.1) THEN -- Tolerance
         RETURN jsonb_build_object('success', false, 'message', 'المبلغ يتجاوز المتبقي');
    END IF;
    
    -- Add Payment
    INSERT INTO public.payments (
        company_id, payment_date, amount, payment_method, reference_type, reference_id, description, created_by
    ) VALUES (
        p.company_id, CURRENT_DATE, amount, method, 'purchase', purchase_id, 'Payment for ' || p.bill_number, user_id
    );
    
    -- Update Purchase
    UPDATE public.purchases 
    SET paid_amount = COALESCE(paid_amount,0) + amount,
        payment_status = CASE 
            WHEN (COALESCE(paid_amount,0) + amount) >= grand_total THEN 'paid'
            ELSE 'partial'
        END
    WHERE id = purchase_id;
    
    -- Update Partner (If we paid, we owe less... wait. 
    -- If 'credit' purchase increased debt, then 'paying' it decreases debt SAME as unposting? 
    -- YES. Paying a supplier decreases the liability.)
    UPDATE public.partners 
    SET current_balance = COALESCE(current_balance,0) + amount 
    WHERE id = p.supplier_id;
    
    RETURN jsonb_build_object('success', true, 'message', 'تم تسجيل الدفعة بنجاح');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 4. Frontend Helpers (RPC Wrappers)
CREATE OR REPLACE FUNCTION rpc_post_purchase(purchase_id UUID) RETURNS JSONB AS $$
BEGIN RETURN post_purchase(purchase_id, auth.uid()); END; $$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION rpc_unpost_purchase(purchase_id UUID) RETURNS JSONB AS $$
BEGIN RETURN unpost_purchase(purchase_id, auth.uid()); END; $$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION rpc_add_payment(purchase_id UUID, amount DECIMAL, method TEXT) RETURNS JSONB AS $$
BEGIN RETURN add_payment(purchase_id, amount, method, auth.uid()); END; $$ LANGUAGE plpgsql SECURITY DEFINER;

-- 5. Auto Triggers (Totals & Numbers)
-- Update totals on item changes
CREATE OR REPLACE FUNCTION update_purchase_totals() RETURNS TRIGGER AS $$
BEGIN
    UPDATE public.purchases p
    SET subtotal = (SELECT COALESCE(SUM(quantity*unit_price),0) FROM purchase_items WHERE purchase_id=p.id),
        tax_total = (SELECT COALESCE(SUM(tax_amount),0) FROM purchase_items WHERE purchase_id=p.id),
        grand_total = (SELECT COALESCE(SUM(total),0) FROM purchase_items WHERE purchase_id=p.id)
    WHERE id = COALESCE(NEW.purchase_id, OLD.purchase_id);
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS purchase_totals_trigger ON public.purchase_items;
CREATE TRIGGER purchase_totals_trigger AFTER INSERT OR UPDATE OR DELETE ON public.purchase_items
FOR EACH ROW EXECUTE FUNCTION update_purchase_totals();

-- Auto Bill Number
CREATE OR REPLACE FUNCTION generate_bill_number() RETURNS TRIGGER AS $$
BEGIN
    IF NEW.bill_number IS NULL THEN
        NEW.bill_number := 'PUR-' || to_char(now(), 'YYMM') || '-' || floor(random() * 10000)::text; -- Simplified for demo
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS bill_number_trigger ON public.purchases;
CREATE TRIGGER bill_number_trigger BEFORE INSERT ON public.purchases
FOR EACH ROW EXECUTE FUNCTION generate_bill_number();

-- 6. RLS
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Company Access" ON public.payments USING (company_id IN (SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()));
