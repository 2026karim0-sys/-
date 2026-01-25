-- =====================================================
-- COMPREHENSIVE TRIGGERS FOR REAL-TIME DATA SYNC
-- تريجرات للتحديث الفوري للبيانات
-- Date: 2026-01-25
-- =====================================================
-- This file contains triggers for:
-- 1. Partner balance updates (sales, purchases, payments)
-- 2. Product stock updates (movements, sales, purchases)
-- 3. Document totals (items → header totals)
-- 4. Audit logging
-- 5. Timestamp updates
-- =====================================================

-- =====================================================
-- SECTION 1: HELPER FUNCTIONS
-- =====================================================

-- Ensure search_path is set for all functions
SET search_path TO public;

-- =====================================================
-- SECTION 2: PARTNER BALANCE TRIGGERS
-- تحديث رصيد العميل/المورد تلقائياً
-- =====================================================

-- Function: Update partner balance
CREATE OR REPLACE FUNCTION update_partner_balance()
RETURNS TRIGGER
SET search_path = public
AS $$
DECLARE
    v_partner_id UUID;
    v_amount_change NUMERIC;
    v_is_credit BOOLEAN; -- true for customer receivable, false for supplier payable
BEGIN
    -- Determine which partner and amount based on table
    IF TG_TABLE_NAME = 'sales' THEN
        IF TG_OP = 'INSERT' THEN
            v_partner_id := NEW.customer_id;
            v_amount_change := COALESCE(NEW.grand_total, 0) - COALESCE(NEW.paid_amount, 0);
        ELSIF TG_OP = 'UPDATE' THEN
            -- Only update if amounts changed
            IF OLD.customer_id = NEW.customer_id THEN
                v_partner_id := NEW.customer_id;
                v_amount_change := (COALESCE(NEW.grand_total, 0) - COALESCE(NEW.paid_amount, 0)) 
                                 - (COALESCE(OLD.grand_total, 0) - COALESCE(OLD.paid_amount, 0));
            ELSE
                -- Customer changed, update both
                IF OLD.customer_id IS NOT NULL THEN
                    UPDATE partners 
                    SET current_balance = current_balance - (COALESCE(OLD.grand_total, 0) - COALESCE(OLD.paid_amount, 0)),
                        updated_at = CURRENT_TIMESTAMP
                    WHERE id = OLD.customer_id;
                END IF;
                v_partner_id := NEW.customer_id;
                v_amount_change := COALESCE(NEW.grand_total, 0) - COALESCE(NEW.paid_amount, 0);
            END IF;
        ELSIF TG_OP = 'DELETE' THEN
            v_partner_id := OLD.customer_id;
            v_amount_change := -(COALESCE(OLD.grand_total, 0) - COALESCE(OLD.paid_amount, 0));
        END IF;
        v_is_credit := true; -- Customers owe us (positive balance)
        
    ELSIF TG_TABLE_NAME = 'purchases' THEN
        IF TG_OP = 'INSERT' THEN
            v_partner_id := NEW.supplier_id;
            v_amount_change := COALESCE(NEW.grand_total, 0) - COALESCE(NEW.paid_amount, 0);
        ELSIF TG_OP = 'UPDATE' THEN
            IF OLD.supplier_id = NEW.supplier_id THEN
                v_partner_id := NEW.supplier_id;
                v_amount_change := (COALESCE(NEW.grand_total, 0) - COALESCE(NEW.paid_amount, 0)) 
                                 - (COALESCE(OLD.grand_total, 0) - COALESCE(OLD.paid_amount, 0));
            ELSE
                IF OLD.supplier_id IS NOT NULL THEN
                    UPDATE partners 
                    SET current_balance = current_balance + (COALESCE(OLD.grand_total, 0) - COALESCE(OLD.paid_amount, 0)),
                        updated_at = CURRENT_TIMESTAMP
                    WHERE id = OLD.supplier_id;
                END IF;
                v_partner_id := NEW.supplier_id;
                v_amount_change := COALESCE(NEW.grand_total, 0) - COALESCE(NEW.paid_amount, 0);
            END IF;
        ELSIF TG_OP = 'DELETE' THEN
            v_partner_id := OLD.supplier_id;
            v_amount_change := -(COALESCE(OLD.grand_total, 0) - COALESCE(OLD.paid_amount, 0));
        END IF;
        v_is_credit := false; -- We owe suppliers (negative balance)
        
    ELSIF TG_TABLE_NAME = 'payments' THEN
        IF TG_OP = 'INSERT' THEN
            v_partner_id := NEW.partner_id;
            v_amount_change := COALESCE(NEW.amount, 0);
            v_is_credit := (NEW.payment_type = 'receipt'); -- Receipt from customer reduces their balance
        ELSIF TG_OP = 'UPDATE' THEN
            v_partner_id := NEW.partner_id;
            v_amount_change := COALESCE(NEW.amount, 0) - COALESCE(OLD.amount, 0);
            v_is_credit := (NEW.payment_type = 'receipt');
        ELSIF TG_OP = 'DELETE' THEN
            v_partner_id := OLD.partner_id;
            v_amount_change := -COALESCE(OLD.amount, 0);
            v_is_credit := (OLD.payment_type = 'receipt');
        END IF;
    END IF;
    
    -- Update partner balance if partner exists
    IF v_partner_id IS NOT NULL AND v_amount_change != 0 THEN
        IF TG_TABLE_NAME = 'sales' THEN
            -- Sales increase customer balance (they owe us)
            UPDATE partners 
            SET current_balance = current_balance + v_amount_change,
                updated_at = CURRENT_TIMESTAMP
            WHERE id = v_partner_id;
        ELSIF TG_TABLE_NAME = 'purchases' THEN
            -- Purchases decrease balance (we owe them, stored as negative)
            UPDATE partners 
            SET current_balance = current_balance - v_amount_change,
                updated_at = CURRENT_TIMESTAMP
            WHERE id = v_partner_id;
        ELSIF TG_TABLE_NAME = 'payments' THEN
            IF v_is_credit THEN
                -- Receipt from customer reduces their balance
                UPDATE partners 
                SET current_balance = current_balance - v_amount_change,
                    updated_at = CURRENT_TIMESTAMP
                WHERE id = v_partner_id;
            ELSE
                -- Payment to supplier reduces our debt (increases balance)
                UPDATE partners 
                SET current_balance = current_balance + v_amount_change,
                    updated_at = CURRENT_TIMESTAMP
                WHERE id = v_partner_id;
            END IF;
        END IF;
    END IF;
    
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Create triggers for partner balance
DROP TRIGGER IF EXISTS trg_sales_partner_balance ON sales;
CREATE TRIGGER trg_sales_partner_balance
    AFTER INSERT OR UPDATE OR DELETE ON sales
    FOR EACH ROW
    EXECUTE FUNCTION update_partner_balance();

DROP TRIGGER IF EXISTS trg_purchases_partner_balance ON purchases;
CREATE TRIGGER trg_purchases_partner_balance
    AFTER INSERT OR UPDATE OR DELETE ON purchases
    FOR EACH ROW
    EXECUTE FUNCTION update_partner_balance();

DROP TRIGGER IF EXISTS trg_payments_partner_balance ON payments;
CREATE TRIGGER trg_payments_partner_balance
    AFTER INSERT OR UPDATE OR DELETE ON payments
    FOR EACH ROW
    EXECUTE FUNCTION update_partner_balance();

-- =====================================================
-- SECTION 3: PRODUCT STOCK TRIGGERS
-- تحديث المخزون تلقائياً
-- =====================================================

-- Function: Update product stock from movements
CREATE OR REPLACE FUNCTION update_product_stock()
RETURNS TRIGGER
SET search_path = public
AS $$
DECLARE
    v_product_id UUID;
    v_quantity_change NUMERIC;
BEGIN
    IF TG_TABLE_NAME = 'stock_movements' THEN
        IF TG_OP = 'INSERT' THEN
            v_product_id := NEW.product_id;
            v_quantity_change := CASE 
                WHEN NEW.movement_type IN ('in', 'adjustment') AND NEW.quantity > 0 THEN NEW.quantity
                WHEN NEW.movement_type = 'out' THEN -ABS(NEW.quantity)
                WHEN NEW.movement_type = 'adjustment' AND NEW.quantity < 0 THEN NEW.quantity
                ELSE NEW.quantity
            END;
        ELSIF TG_OP = 'UPDATE' THEN
            -- Reverse old, apply new
            v_product_id := NEW.product_id;
            v_quantity_change := (CASE 
                WHEN NEW.movement_type IN ('in', 'adjustment') AND NEW.quantity > 0 THEN NEW.quantity
                WHEN NEW.movement_type = 'out' THEN -ABS(NEW.quantity)
                ELSE NEW.quantity
            END) - (CASE 
                WHEN OLD.movement_type IN ('in', 'adjustment') AND OLD.quantity > 0 THEN OLD.quantity
                WHEN OLD.movement_type = 'out' THEN -ABS(OLD.quantity)
                ELSE OLD.quantity
            END);
        ELSIF TG_OP = 'DELETE' THEN
            v_product_id := OLD.product_id;
            v_quantity_change := -CASE 
                WHEN OLD.movement_type IN ('in', 'adjustment') AND OLD.quantity > 0 THEN OLD.quantity
                WHEN OLD.movement_type = 'out' THEN -ABS(OLD.quantity)
                ELSE OLD.quantity
            END;
        END IF;
        
    ELSIF TG_TABLE_NAME = 'sale_items' THEN
        IF TG_OP = 'INSERT' THEN
            v_product_id := NEW.product_id;
            v_quantity_change := -COALESCE(NEW.quantity, 0); -- Sales reduce stock
        ELSIF TG_OP = 'UPDATE' THEN
            v_product_id := NEW.product_id;
            v_quantity_change := COALESCE(OLD.quantity, 0) - COALESCE(NEW.quantity, 0);
        ELSIF TG_OP = 'DELETE' THEN
            v_product_id := OLD.product_id;
            v_quantity_change := COALESCE(OLD.quantity, 0); -- Restore stock
        END IF;
        
    ELSIF TG_TABLE_NAME = 'purchase_items' THEN
        IF TG_OP = 'INSERT' THEN
            v_product_id := NEW.product_id;
            v_quantity_change := COALESCE(NEW.quantity, 0); -- Purchases add stock
        ELSIF TG_OP = 'UPDATE' THEN
            v_product_id := NEW.product_id;
            v_quantity_change := COALESCE(NEW.quantity, 0) - COALESCE(OLD.quantity, 0);
        ELSIF TG_OP = 'DELETE' THEN
            v_product_id := OLD.product_id;
            v_quantity_change := -COALESCE(OLD.quantity, 0); -- Remove added stock
        END IF;
    END IF;
    
    -- Update product stock
    IF v_product_id IS NOT NULL AND v_quantity_change != 0 THEN
        UPDATE products 
        SET current_stock = COALESCE(current_stock, 0) + v_quantity_change,
            updated_at = CURRENT_TIMESTAMP
        WHERE id = v_product_id 
        AND track_inventory = true;
    END IF;
    
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Create triggers for stock updates
DROP TRIGGER IF EXISTS trg_stock_movements_update ON stock_movements;
CREATE TRIGGER trg_stock_movements_update
    AFTER INSERT OR UPDATE OR DELETE ON stock_movements
    FOR EACH ROW
    EXECUTE FUNCTION update_product_stock();

DROP TRIGGER IF EXISTS trg_sale_items_stock ON sale_items;
CREATE TRIGGER trg_sale_items_stock
    AFTER INSERT OR UPDATE OR DELETE ON sale_items
    FOR EACH ROW
    EXECUTE FUNCTION update_product_stock();

DROP TRIGGER IF EXISTS trg_purchase_items_stock ON purchase_items;
CREATE TRIGGER trg_purchase_items_stock
    AFTER INSERT OR UPDATE OR DELETE ON purchase_items
    FOR EACH ROW
    EXECUTE FUNCTION update_product_stock();

-- =====================================================
-- SECTION 4: DOCUMENT TOTALS TRIGGERS
-- تحديث إجماليات الفواتير تلقائياً
-- =====================================================

-- Function: Update sale totals from items
CREATE OR REPLACE FUNCTION update_sale_totals()
RETURNS TRIGGER
SET search_path = public
AS $$
DECLARE
    v_sale_id UUID;
    v_subtotal NUMERIC;
    v_tax_total NUMERIC;
    v_grand_total NUMERIC;
BEGIN
    -- Get the sale_id
    IF TG_OP = 'DELETE' THEN
        v_sale_id := OLD.sale_id;
    ELSE
        v_sale_id := NEW.sale_id;
    END IF;
    
    -- Calculate totals from items
    SELECT 
        COALESCE(SUM(quantity * unit_price - COALESCE(discount_amount, 0)), 0),
        COALESCE(SUM(tax_amount), 0),
        COALESCE(SUM(total), 0)
    INTO v_subtotal, v_tax_total, v_grand_total
    FROM sale_items
    WHERE sale_id = v_sale_id;
    
    -- Update the sale
    UPDATE sales 
    SET subtotal = v_subtotal,
        tax_total = v_tax_total,
        grand_total = v_grand_total,
        updated_at = CURRENT_TIMESTAMP
    WHERE id = v_sale_id;
    
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Function: Update purchase totals from items
CREATE OR REPLACE FUNCTION update_purchase_totals()
RETURNS TRIGGER
SET search_path = public
AS $$
DECLARE
    v_purchase_id UUID;
    v_subtotal NUMERIC;
    v_tax_total NUMERIC;
    v_grand_total NUMERIC;
BEGIN
    -- Get the purchase_id
    IF TG_OP = 'DELETE' THEN
        v_purchase_id := OLD.purchase_id;
    ELSE
        v_purchase_id := NEW.purchase_id;
    END IF;
    
    -- Calculate totals from items
    SELECT 
        COALESCE(SUM(quantity * cost_price), 0),
        COALESCE(SUM(tax_amount), 0),
        COALESCE(SUM(total), 0)
    INTO v_subtotal, v_tax_total, v_grand_total
    FROM purchase_items
    WHERE purchase_id = v_purchase_id;
    
    -- Update the purchase
    UPDATE purchases 
    SET subtotal = v_subtotal,
        tax_total = v_tax_total,
        grand_total = v_grand_total,
        updated_at = CURRENT_TIMESTAMP
    WHERE id = v_purchase_id;
    
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Create triggers for document totals
DROP TRIGGER IF EXISTS trg_sale_items_totals ON sale_items;
CREATE TRIGGER trg_sale_items_totals
    AFTER INSERT OR UPDATE OR DELETE ON sale_items
    FOR EACH ROW
    EXECUTE FUNCTION update_sale_totals();

DROP TRIGGER IF EXISTS trg_purchase_items_totals ON purchase_items;
CREATE TRIGGER trg_purchase_items_totals
    AFTER INSERT OR UPDATE OR DELETE ON purchase_items
    FOR EACH ROW
    EXECUTE FUNCTION update_purchase_totals();

-- =====================================================
-- SECTION 5: JOURNAL ENTRY BALANCE TRIGGER
-- تحديث مجاميع القيود المحاسبية
-- =====================================================

CREATE OR REPLACE FUNCTION update_journal_totals()
RETURNS TRIGGER
SET search_path = public
AS $$
DECLARE
    v_journal_id UUID;
    v_total_debit NUMERIC;
    v_total_credit NUMERIC;
BEGIN
    IF TG_OP = 'DELETE' THEN
        v_journal_id := OLD.journal_entry_id;
    ELSE
        v_journal_id := NEW.journal_entry_id;
    END IF;
    
    SELECT 
        COALESCE(SUM(debit_amount), 0),
        COALESCE(SUM(credit_amount), 0)
    INTO v_total_debit, v_total_credit
    FROM journal_entry_lines
    WHERE journal_entry_id = v_journal_id;
    
    UPDATE journal_entries 
    SET total_debit = v_total_debit,
        total_credit = v_total_credit,
        updated_at = CURRENT_TIMESTAMP
    WHERE id = v_journal_id;
    
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_journal_lines_totals ON journal_entry_lines;
CREATE TRIGGER trg_journal_lines_totals
    AFTER INSERT OR UPDATE OR DELETE ON journal_entry_lines
    FOR EACH ROW
    EXECUTE FUNCTION update_journal_totals();

-- =====================================================
-- SECTION 6: ACCOUNT BALANCE TRIGGER
-- تحديث رصيد الحساب من القيود
-- =====================================================

CREATE OR REPLACE FUNCTION update_account_balance()
RETURNS TRIGGER
SET search_path = public
AS $$
DECLARE
    v_account_id UUID;
    v_balance_change NUMERIC;
BEGIN
    IF TG_OP = 'INSERT' THEN
        v_account_id := NEW.account_id;
        v_balance_change := COALESCE(NEW.debit_amount, 0) - COALESCE(NEW.credit_amount, 0);
    ELSIF TG_OP = 'UPDATE' THEN
        -- Handle account change
        IF OLD.account_id != NEW.account_id THEN
            -- Reverse from old account
            UPDATE accounts 
            SET current_balance = current_balance - (COALESCE(OLD.debit_amount, 0) - COALESCE(OLD.credit_amount, 0)),
                updated_at = CURRENT_TIMESTAMP
            WHERE id = OLD.account_id;
        END IF;
        v_account_id := NEW.account_id;
        IF OLD.account_id = NEW.account_id THEN
            v_balance_change := (COALESCE(NEW.debit_amount, 0) - COALESCE(NEW.credit_amount, 0))
                              - (COALESCE(OLD.debit_amount, 0) - COALESCE(OLD.credit_amount, 0));
        ELSE
            v_balance_change := COALESCE(NEW.debit_amount, 0) - COALESCE(NEW.credit_amount, 0);
        END IF;
    ELSIF TG_OP = 'DELETE' THEN
        v_account_id := OLD.account_id;
        v_balance_change := -(COALESCE(OLD.debit_amount, 0) - COALESCE(OLD.credit_amount, 0));
    END IF;
    
    IF v_account_id IS NOT NULL AND v_balance_change != 0 THEN
        UPDATE accounts 
        SET current_balance = COALESCE(current_balance, 0) + v_balance_change,
            updated_at = CURRENT_TIMESTAMP
        WHERE id = v_account_id;
    END IF;
    
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_journal_lines_account_balance ON journal_entry_lines;
CREATE TRIGGER trg_journal_lines_account_balance
    AFTER INSERT OR UPDATE OR DELETE ON journal_entry_lines
    FOR EACH ROW
    EXECUTE FUNCTION update_account_balance();

-- =====================================================
-- SECTION 7: AUDIT LOG TRIGGER
-- تسجيل التغييرات تلقائياً
-- =====================================================

CREATE OR REPLACE FUNCTION log_audit_changes()
RETURNS TRIGGER
SET search_path = public
AS $$
DECLARE
    v_old_values JSONB;
    v_new_values JSONB;
    v_changed_fields TEXT[];
    v_key TEXT;
BEGIN
    IF TG_OP = 'INSERT' THEN
        v_new_values := to_jsonb(NEW);
        v_old_values := NULL;
        v_changed_fields := ARRAY(SELECT jsonb_object_keys(v_new_values));
    ELSIF TG_OP = 'UPDATE' THEN
        v_old_values := to_jsonb(OLD);
        v_new_values := to_jsonb(NEW);
        -- Find changed fields
        v_changed_fields := ARRAY(
            SELECT key FROM jsonb_each(v_new_values) 
            WHERE (v_old_values -> key) IS DISTINCT FROM (v_new_values -> key)
            AND key NOT IN ('updated_at', 'created_at')
        );
        -- Skip if only updated_at changed
        IF array_length(v_changed_fields, 1) IS NULL OR array_length(v_changed_fields, 1) = 0 THEN
            RETURN NEW;
        END IF;
    ELSIF TG_OP = 'DELETE' THEN
        v_old_values := to_jsonb(OLD);
        v_new_values := NULL;
        v_changed_fields := ARRAY(SELECT jsonb_object_keys(v_old_values));
    END IF;
    
    INSERT INTO audit_logs (
        table_name, 
        record_id, 
        operation, 
        old_values, 
        new_values, 
        changed_fields,
        user_id,
        created_at
    ) VALUES (
        TG_TABLE_NAME,
        COALESCE(NEW.id::TEXT, OLD.id::TEXT),
        TG_OP,
        v_old_values,
        v_new_values,
        v_changed_fields,
        auth.uid(),
        CURRENT_TIMESTAMP
    );
    
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Apply audit triggers to important tables
DO $$
DECLARE
    tbl TEXT;
BEGIN
    FOR tbl IN VALUES 
        ('sales'), ('purchases'), ('vouchers'), ('journal_entries'),
        ('payments'), ('partners'), ('products'), ('accounts'),
        ('expenses'), ('stock_movements')
    LOOP
        EXECUTE format('DROP TRIGGER IF EXISTS trg_audit_%1$s ON %1$s', tbl);
        EXECUTE format('
            CREATE TRIGGER trg_audit_%1$s
                AFTER INSERT OR UPDATE OR DELETE ON %1$s
                FOR EACH ROW
                EXECUTE FUNCTION log_audit_changes()
        ', tbl);
    END LOOP;
END $$;

-- =====================================================
-- SECTION 8: UPDATED_AT AUTO-UPDATE
-- تحديث تاريخ التعديل تلقائياً
-- =====================================================

CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER
SET search_path = public
AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Apply to all TABLES (not views) with updated_at
DO $$
DECLARE
    tbl TEXT;
BEGIN
    FOR tbl IN 
        SELECT c.table_name 
        FROM information_schema.columns c
        JOIN information_schema.tables t ON c.table_name = t.table_name AND c.table_schema = t.table_schema
        WHERE c.table_schema = 'public' 
        AND c.column_name = 'updated_at'
        AND t.table_type = 'BASE TABLE'  -- Exclude views
    LOOP
        EXECUTE format('DROP TRIGGER IF EXISTS trg_updated_at_%1$s ON %1$s', tbl);
        EXECUTE format('
            CREATE TRIGGER trg_updated_at_%1$s
                BEFORE UPDATE ON %1$s
                FOR EACH ROW
                EXECUTE FUNCTION update_updated_at_column()
        ', tbl);
    END LOOP;
END $$;

-- =====================================================
-- SECTION 9: LOW STOCK NOTIFICATION
-- تنبيه انخفاض المخزون
-- =====================================================

CREATE OR REPLACE FUNCTION check_low_stock()
RETURNS TRIGGER
SET search_path = public
AS $$
BEGIN
    -- Check if stock fell below minimum
    IF NEW.current_stock <= NEW.min_quantity AND NEW.track_inventory = true THEN
        -- Create notification for low stock
        INSERT INTO notifications (
            user_id,
            company_id,
            type,
            title,
            message,
            data,
            created_at
        )
        SELECT 
            uc.user_id,
            NEW.company_id,
            'low_stock',
            'تنبيه: مخزون منخفض',
            format('المنتج "%s" وصل للحد الأدنى. الكمية الحالية: %s', 
                   COALESCE(NEW.name_ar, NEW.name_en), NEW.current_stock),
            jsonb_build_object(
                'product_id', NEW.id,
                'product_name', COALESCE(NEW.name_ar, NEW.name_en),
                'current_stock', NEW.current_stock,
                'min_quantity', NEW.min_quantity
            ),
            CURRENT_TIMESTAMP
        FROM user_companies uc
        WHERE uc.company_id = NEW.company_id 
        AND uc.role IN ('owner', 'admin');
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_low_stock_alert ON products;
CREATE TRIGGER trg_low_stock_alert
    AFTER UPDATE OF current_stock ON products
    FOR EACH ROW
    WHEN (NEW.current_stock <= NEW.min_quantity AND OLD.current_stock > OLD.min_quantity)
    EXECUTE FUNCTION check_low_stock();

-- =====================================================
-- SECTION 10: DOCUMENT NUMBER AUTO-GENERATION
-- ترقيم المستندات تلقائياً
-- =====================================================

CREATE OR REPLACE FUNCTION generate_document_number(
    p_company_id UUID,
    p_prefix TEXT,
    p_date DATE DEFAULT CURRENT_DATE
)
RETURNS TEXT
SET search_path = public
AS $$
DECLARE
    v_year INTEGER;
    v_sequence INTEGER;
    v_number TEXT;
BEGIN
    v_year := EXTRACT(YEAR FROM p_date);
    
    -- Get or create sequence for this company/prefix/year
    INSERT INTO document_sequences (company_id, prefix, year, sequence)
    VALUES (p_company_id, p_prefix, v_year, 1)
    ON CONFLICT (company_id, prefix, year) 
    DO UPDATE SET sequence = document_sequences.sequence + 1
    RETURNING sequence INTO v_sequence;
    
    -- If no conflict, sequence is 1, otherwise it's incremented
    IF v_sequence IS NULL THEN
        v_sequence := 1;
    END IF;
    
    -- Format: PREFIX-YYYY-0001
    v_number := format('%s-%s-%s', p_prefix, v_year, LPAD(v_sequence::TEXT, 4, '0'));
    
    RETURN v_number;
END;
$$ LANGUAGE plpgsql;

-- Add unique constraint to document_sequences
ALTER TABLE document_sequences DROP CONSTRAINT IF EXISTS document_sequences_company_prefix_year_unique;
ALTER TABLE document_sequences ADD CONSTRAINT document_sequences_company_prefix_year_unique 
    UNIQUE (company_id, prefix, year);

-- =====================================================
-- SECTION 11: MATERIALIZED VIEW REFRESH
-- تحديث الـ Views المادية
-- =====================================================

CREATE OR REPLACE FUNCTION refresh_materialized_views()
RETURNS void
SET search_path = public
AS $$
BEGIN
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_sales_summary_daily;
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_purchases_summary_daily;
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_inventory_summary;
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_partner_balances;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error refreshing views: %', SQLERRM;
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- VERIFICATION
-- =====================================================

SELECT 'Triggers created' as check_type,
       COUNT(*) as count
FROM pg_trigger t
JOIN pg_class c ON t.tgrelid = c.oid
JOIN pg_namespace n ON c.relnamespace = n.oid
WHERE n.nspname = 'public' AND NOT t.tgisinternal;

SELECT 'Functions created' as check_type,
       COUNT(*) as count
FROM pg_proc p
JOIN pg_namespace n ON p.pronamespace = n.oid
WHERE n.nspname = 'public';

-- Log migration
INSERT INTO migration_history (migration_name, version, status)
VALUES ('comprehensive_triggers', '1.0', 'completed')
ON CONFLICT DO NOTHING;

SELECT '✅ All triggers created successfully!' as status;
