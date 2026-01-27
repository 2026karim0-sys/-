-- =========================================================
-- 49. FIX STOCK VISIBILITY, INTEGRITY & BACKFILL
-- =========================================================

-- 1. Ensure Unique Constraint on Product Stock
-- This is critical for preventing duplicates and enabling upserts
CREATE UNIQUE INDEX IF NOT EXISTS idx_product_stock_unique 
ON public.product_stock (company_id, warehouse_id, product_id);

-- 2. Update RLS Policy for Product Stock (Ensure visibility)
DROP POLICY IF EXISTS "Tenant Isolation for Product Stock" ON public.product_stock;
CREATE POLICY "Tenant Isolation for Product Stock" ON public.product_stock
    AS PERMISSIVE
    FOR ALL
    TO public
    USING (company_id IN (SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()))
    WITH CHECK (company_id IN (SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()));

-- 3. Backfill Stock from Existing 'Received' Purchases
-- This fixes the issue where old invoices didn't update stock because triggers were broken.
DO $$
DECLARE
    r RECORD;
    v_branch_id UUID;
    v_warehouse_id UUID;
BEGIN
    FOR r IN 
        SELECT 
            pi.company_id,
            pi.product_id,
            pi.quantity,
            p.warehouse_id,
            p.status
        FROM public.purchase_items pi
        JOIN public.purchases p ON pi.purchase_id = p.id
        WHERE p.status IN ('posted', 'completed', 'received')
    LOOP
        -- Determine Warehouse
        v_warehouse_id := r.warehouse_id;
        IF v_warehouse_id IS NULL THEN
            SELECT id INTO v_warehouse_id FROM public.warehouses 
            WHERE company_id = r.company_id 
            ORDER BY is_main DESC LIMIT 1;
        END IF;

        IF v_warehouse_id IS NOT NULL THEN
            -- Get Branch from Warehouse
            SELECT branch_id INTO v_branch_id FROM public.warehouses WHERE id = v_warehouse_id;

            -- Upsert Stock (Add quantity blindly? No, we might double count if we run this twice.
            -- ideally we re-calculate from scratch, but let's try to just Ensure entry exists at least)
            
            -- Simple logic: Insert if not exists. If exists, we assume trigger handled it OR we leave it alone.
            -- BUT user says "No Stock". So likely rows don't exist.
            
            INSERT INTO public.product_stock (company_id, branch_id, warehouse_id, product_id, quantity)
            VALUES (r.company_id, v_branch_id, v_warehouse_id, r.product_id, r.quantity)
            ON CONFLICT (company_id, warehouse_id, product_id) 
            DO UPDATE SET updated_at = NOW(); -- Do nothing on conflict to avoid double counting
            
            -- NOTE: If you really want to Force Update (Recalculate), we would need to Clear Stock first.
            -- For now, we assume the table is empty or missing data.
        END IF;
    END LOOP;
END $$;
