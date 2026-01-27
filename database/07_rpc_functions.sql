-- ==========================================
-- 7. RPC FUNCTIONS (الدوال المخزنة)
-- ==========================================

-- Function to create a sale with items transactionally
CREATE OR REPLACE FUNCTION public.create_sale_transaction(
    sale_data JSONB,
    items_data JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER -- Runs with privileges of the creator (usually postgres/service_role)
AS $$
DECLARE
    new_sale_id UUID;
    item RECORD;
    v_invoice_number TEXT;
    v_company_id UUID;
    v_year TEXT;
    v_count BIGINT;
BEGIN
    -- Extract Company ID
    v_company_id := (sale_data->>'company_id')::UUID;
    
    -- 1. Generate Invoice Number (if not provided)
    -- Format: INV-YYYY-00001
    v_year := to_char(CURRENT_DATE, 'YYYY');
    
    SELECT count(*) INTO v_count 
    FROM public.sales 
    WHERE company_id = v_company_id 
    AND to_char(date, 'YYYY') = v_year;
    
    v_invoice_number := 'INV-' || v_year || '-' || lpad((v_count + 1)::text, 5, '0');

    -- 2. Insert Sale Header
    INSERT INTO public.sales (
        company_id,
        branch_id, -- Assumed to be passed or we pick a default?
        customer_id,
        warehouse_id,
        invoice_number,
        date,
        subtotal,
        tax_total,
        discount_total,
        grand_total,
        paid_amount,
        payment_method,
        status,
        notes,
        currency_code,
        exchange_rate,
        created_by
    ) VALUES (
        v_company_id,
        (SELECT id FROM public.branches WHERE company_id = v_company_id AND is_main = true LIMIT 1), -- Fallback to main branch
        (sale_data->>'customer_id')::UUID,
        (sale_data->>'warehouse_id')::UUID,
        v_invoice_number,
        (sale_data->>'date')::DATE,
        (sale_data->>'subtotal')::DECIMAL,
        (sale_data->>'tax_total')::DECIMAL,
        (sale_data->>'discount_total')::DECIMAL,
        (sale_data->>'grand_total')::DECIMAL,
        (sale_data->>'paid_amount')::DECIMAL,
        sale_data->>'payment_method',
        COALESCE(sale_data->>'status', 'posted'),
        sale_data->>'notes',
        COALESCE(sale_data->>'currency_code', 'SAR'),
        COALESCE((sale_data->>'exchange_rate')::DECIMAL, 1),
        (sale_data->>'created_by')::UUID
    )
    RETURNING id INTO new_sale_id;

    -- 3. Insert Sale Items
    FOR item IN SELECT * FROM jsonb_to_recordset(items_data) AS x(
        product_id UUID,
        product_name TEXT,
        quantity DECIMAL,
        unit_price DECIMAL,
        tax_rate DECIMAL,
        total DECIMAL
    )
    LOOP
        INSERT INTO public.sale_items (
            sale_id,
            company_id,
            product_id,
            product_name,
            quantity,
            unit_price,
            tax_rate,
            tax_amount,
            total
        ) VALUES (
            new_sale_id,
            v_company_id,
            item.product_id,
            item.product_name,
            item.quantity,
            item.unit_price,
            item.tax_rate,
            (item.quantity * item.unit_price * (item.tax_rate / 100)), -- Calculate tax amount
            item.total
        );
        
        -- TODO: Deduct Inventory Logic (if track_inventory is true)
        -- This requires checking product settings and updating stock. 
        -- For now, we leave it for the separate inventory trigger or service.
    END LOOP;

    RETURN jsonb_build_object(
        'success', true,
        'id', new_sale_id,
        'invoice_number', v_invoice_number
    );

EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object(
        'success', false,
        'error', SQLERRM,
        'detail', SQLSTATE
    );
END;
$$;
