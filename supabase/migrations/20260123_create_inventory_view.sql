-- Create a comprehensive view for Inventory Items
-- This solves the issue of missing Category Names and Stock Quantities on the frontend
-- by doing the JOINs on the database side.

create or replace view inventory_items_view as
select 
    p.id,
    p.company_id,
    p.name,
    p.sku,
    p.barcode,
    p.description,
    p.image_url,
    p.cost_price,
    p.sale_price,
    p.min_quantity,
    p.is_active,
    p.created_at,
    p.updated_at,
    
    -- Category Details
    p.category_id,
    c.name as category_name,
    
    -- Stock Calculation (Sum of all warehouses)
    coalesce(sum(ps.quantity), 0) as total_quantity

from public.products p
left join public.categories c on p.category_id = c.id
left join public.product_stock ps on p.id = ps.product_id

group by 
    p.id, 
    p.company_id, 
    p.name, 
    p.sku, 
    p.barcode, 
    p.description, 
    p.image_url, 
    p.cost_price, 
    p.sale_price, 
    p.min_quantity, 
    p.is_active, 
    p.created_at, 
    p.updated_at, 
    p.category_id, 
    c.name;

-- Grant access to authenticated users
grant select on inventory_items_view to authenticated;

-- Comment: Now you can select from 'inventory_items_view' instead of 'products' 
-- and you will get 'category_name' and 'total_quantity' automatically.
