-- ==========================================
-- 48. ENSURE INVENTORY VIEW (FIXED SECURITY)
-- ==========================================
-- Problem: Frontend relies on 'inventory_view' to show stock.
-- Fix: Create/Replace the view to properly aggregate 'product_stock'.
-- Update: Added WITH (security_invoker = true) to respect RLS and fix linter warning.

CREATE OR REPLACE VIEW public.inventory_view 
WITH (security_invoker = true) -- <--- This ensures RLS runs for the user calling the view
AS
SELECT 
    p.*,
    b.name as brand_name,
    pt.name as product_type_name,
    c.name as category_name,
    COALESCE(SUM(ps.quantity), 0) as stock_quantity, -- Aggregate from product_stock
    COALESCE(SUM(ps.quantity), 0) as total_quantity   -- Alias used by some components
FROM public.products p
LEFT JOIN public.brands b ON p.brand_id = b.id
LEFT JOIN public.product_types pt ON p.type_id = pt.id
LEFT JOIN public.categories c ON p.category_id = c.id
LEFT JOIN public.product_stock ps ON p.id = ps.product_id
GROUP BY p.id, b.name, pt.name, c.name;

-- Grant permissions
GRANT SELECT ON public.inventory_view TO authenticated;
GRANT SELECT ON public.inventory_view TO service_role;
