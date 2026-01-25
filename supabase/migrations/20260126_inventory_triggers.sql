-- Restore inventory_view if it doesn't exist or replace it
-- This view joins products with stock to show total quantity and category name
CREATE OR REPLACE VIEW inventory_view AS
SELECT 
    p.id,
    p.company_id,
    p.name,
    p.name_ar,
    p.name_en,
    p.sku,
    p.barcode,
    p.description,
    p.cost_price,
    p.sale_price,
    p.image_url,
    p.is_active,
    p.track_inventory,
    p.min_quantity,
    c.name as category_name,
    COALESCE(SUM(ps.quantity), 0) as quantity,
    p.created_at,
    p.updated_at
FROM products p
LEFT JOIN categories c ON p.category_id = c.id
LEFT JOIN product_stock ps ON p.id = ps.product_id
GROUP BY p.id, c.name;

-- Grant permissions on the view
GRANT SELECT ON inventory_view TO authenticated;
GRANT SELECT ON inventory_view TO service_role;

-- Function to update product_stock when stock_movements is changed
CREATE OR REPLACE FUNCTION update_stock_from_movement()
RETURNS TRIGGER AS $$
BEGIN
    IF (TG_OP = 'INSERT') THEN
        -- Calculate change amount
        -- If movement_type is 'in' (purchase, return_in, adjustment_in), add
        -- If movement_type is 'out' (sale, return_out, adjustment_out), subtract
        DECLARE
            qty_change decimal;
        BEGIN
            -- Determine sign based on movement type
            IF NEW.movement_type = 'in' THEN
                qty_change := NEW.quantity;
            ELSE -- 'out'
                qty_change := -1 * NEW.quantity;
            END IF;

            -- Update product_stock
            INSERT INTO product_stock (product_id, warehouse_id, quantity, updated_at)
            VALUES (NEW.product_id, NEW.warehouse_id, qty_change, NOW())
            ON CONFLICT (product_id, warehouse_id)
            DO UPDATE SET 
                quantity = product_stock.quantity + EXCLUDED.quantity,
                updated_at = NOW();
                
            RETURN NEW;
        END;
    ELSIF (TG_OP = 'DELETE') THEN
        -- Reverse the movement
        DECLARE
            qty_change decimal;
        BEGIN
             IF OLD.movement_type = 'in' THEN
                qty_change := -1 * OLD.quantity;
            ELSE -- 'out'
                qty_change := OLD.quantity;
            END IF;
            
            UPDATE product_stock
            SET quantity = quantity + qty_change,
                updated_at = NOW()
            WHERE product_id = OLD.product_id AND warehouse_id = OLD.warehouse_id;
            
            RETURN OLD;
        END;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger for stock_movements
DROP TRIGGER IF EXISTS on_stock_movement_change ON stock_movements;
CREATE TRIGGER on_stock_movement_change
AFTER INSERT OR DELETE ON stock_movements
FOR EACH ROW EXECUTE FUNCTION update_stock_from_movement();

-- Function to sync product_stock total to products.current_stock
CREATE OR REPLACE FUNCTION sync_product_total_stock()
RETURNS TRIGGER AS $$
BEGIN
    -- Update the parent product's current_stock sum
    UPDATE products
    SET current_stock = (
        SELECT COALESCE(SUM(quantity), 0)
        FROM product_stock
        WHERE product_id = NEW.product_id
    ),
    updated_at = NOW()
    WHERE id = NEW.product_id;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger for product_stock
DROP TRIGGER IF EXISTS on_product_stock_change ON product_stock;
CREATE TRIGGER on_product_stock_change
AFTER INSERT OR UPDATE OR DELETE ON product_stock
FOR EACH ROW EXECUTE FUNCTION sync_product_total_stock();
