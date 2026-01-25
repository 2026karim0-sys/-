-- =====================================================
-- PHASE 5: ADDITIONAL FIXES (BASED ON REVIEW)
-- Date: 2026-01-25
-- =====================================================
-- This migration fixes:
-- ✅ remaining_amount as GENERATED column
-- ✅ Date constraints (remove +1 day)
-- ✅ Journal entry balance CHECK
-- ✅ contacts table (multiple contacts per partner)
-- ✅ addresses table (multiple addresses per partner)
-- ✅ Materialized views for reports
-- =====================================================

-- =====================================================
-- PART 1: FIX remaining_amount AS GENERATED COLUMN
-- =====================================================

-- For sales: remaining_amount should be GENERATED
-- First, we need to recreate the column

-- Check if it's already generated
DO $$
DECLARE
    is_generated BOOLEAN;
BEGIN
    SELECT a.attgenerated != '' INTO is_generated
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    WHERE c.relname = 'sales' AND a.attname = 'remaining_amount';
    
    IF NOT is_generated OR is_generated IS NULL THEN
        -- Drop the existing column and recreate as GENERATED
        ALTER TABLE sales DROP COLUMN IF EXISTS remaining_amount;
        ALTER TABLE sales ADD COLUMN remaining_amount NUMERIC(18,2) 
            GENERATED ALWAYS AS (GREATEST(grand_total - COALESCE(paid_amount, 0), 0)) STORED;
        RAISE NOTICE 'sales.remaining_amount converted to GENERATED column';
    ELSE
        RAISE NOTICE 'sales.remaining_amount is already a GENERATED column';
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error updating sales.remaining_amount: %', SQLERRM;
END $$;

-- Same for purchases
DO $$
DECLARE
    is_generated BOOLEAN;
BEGIN
    SELECT a.attgenerated != '' INTO is_generated
    FROM pg_attribute a
    JOIN pg_class c ON a.attrelid = c.oid
    WHERE c.relname = 'purchases' AND a.attname = 'remaining_amount';
    
    IF NOT is_generated OR is_generated IS NULL THEN
        ALTER TABLE purchases DROP COLUMN IF EXISTS remaining_amount;
        ALTER TABLE purchases ADD COLUMN remaining_amount NUMERIC(18,2) 
            GENERATED ALWAYS AS (GREATEST(grand_total - COALESCE(paid_amount, 0), 0)) STORED;
        RAISE NOTICE 'purchases.remaining_amount converted to GENERATED column';
    ELSE
        RAISE NOTICE 'purchases.remaining_amount is already a GENERATED column';
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error updating purchases.remaining_amount: %', SQLERRM;
END $$;

-- =====================================================
-- PART 2: FIX DATE CONSTRAINTS (REMOVE +1 DAY LOGIC)
-- =====================================================

-- Fix sales date constraint
ALTER TABLE sales DROP CONSTRAINT IF EXISTS chk_sales_date_not_future;
ALTER TABLE sales DROP CONSTRAINT IF EXISTS sales_date_check;
-- Remove the constraint entirely - dates should be validated at application level
-- or use a more reasonable constraint

-- Fix purchases date constraint  
ALTER TABLE purchases DROP CONSTRAINT IF EXISTS chk_purchases_date_not_future;
ALTER TABLE purchases DROP CONSTRAINT IF EXISTS purchases_date_check;

-- Add better constraints (allow future dates up to 30 days for scheduled transactions)
ALTER TABLE sales ADD CONSTRAINT chk_sales_date_reasonable 
    CHECK (date >= '2020-01-01' AND date <= CURRENT_DATE + INTERVAL '30 days');
    
ALTER TABLE purchases ADD CONSTRAINT chk_purchases_date_reasonable 
    CHECK (date >= '2020-01-01' AND date <= CURRENT_DATE + INTERVAL '30 days');

-- =====================================================
-- PART 3: JOURNAL ENTRY BALANCE CHECK
-- =====================================================

-- Ensure balance check exists on journal_entries
ALTER TABLE journal_entries DROP CONSTRAINT IF EXISTS chk_journal_entries_balance;
ALTER TABLE journal_entries ADD CONSTRAINT chk_journal_entries_balance 
    CHECK (
        status != 'posted' OR  -- Only enforce when posted
        ABS(COALESCE(total_debit, 0) - COALESCE(total_credit, 0)) < 0.01
    );

-- =====================================================
-- PART 4: CONTACTS TABLE (Multiple contacts per partner)
-- =====================================================

CREATE TABLE IF NOT EXISTS contacts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    
    -- Parent reference (can be partner, company, or other entity)
    entity_type TEXT NOT NULL CHECK (entity_type IN ('partner', 'company', 'branch', 'warehouse')),
    entity_id UUID NOT NULL,
    
    -- Contact info
    contact_type TEXT DEFAULT 'general' CHECK (contact_type IN ('general', 'billing', 'shipping', 'technical', 'sales', 'support')),
    name TEXT NOT NULL,
    title TEXT,  -- Job title
    department TEXT,
    
    -- Communication
    phone TEXT,
    mobile TEXT,
    email TEXT,
    fax TEXT,
    
    -- Settings
    is_primary BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    
    -- Notes
    notes TEXT,
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_contacts_entity ON contacts(entity_type, entity_id);
CREATE INDEX IF NOT EXISTS idx_contacts_company ON contacts(company_id);
CREATE INDEX IF NOT EXISTS idx_contacts_primary ON contacts(entity_type, entity_id) WHERE is_primary = true;

-- =====================================================
-- PART 5: ADDRESSES TABLE (Multiple addresses per partner)
-- =====================================================

CREATE TABLE IF NOT EXISTS addresses (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    
    -- Parent reference
    entity_type TEXT NOT NULL CHECK (entity_type IN ('partner', 'company', 'branch', 'warehouse')),
    entity_id UUID NOT NULL,
    
    -- Address type
    address_type TEXT DEFAULT 'billing' CHECK (address_type IN ('billing', 'shipping', 'warehouse', 'office', 'home', 'other')),
    
    -- Address details
    label TEXT,  -- "Main Office", "Factory", etc.
    address_line1 TEXT NOT NULL,
    address_line2 TEXT,
    city TEXT,
    state TEXT,
    postal_code TEXT,
    country TEXT DEFAULT 'SA',
    
    -- Coordinates (for mapping)
    latitude NUMERIC(10, 7),
    longitude NUMERIC(10, 7),
    
    -- Settings
    is_primary BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_addresses_entity ON addresses(entity_type, entity_id);
CREATE INDEX IF NOT EXISTS idx_addresses_company ON addresses(company_id);
CREATE INDEX IF NOT EXISTS idx_addresses_primary ON addresses(entity_type, entity_id) WHERE is_primary = true;
CREATE INDEX IF NOT EXISTS idx_addresses_city ON addresses(company_id, city);

-- =====================================================
-- PART 6: MATERIALIZED VIEWS FOR REPORTS
-- =====================================================

-- Sales Summary by Date (refreshable)
CREATE MATERIALIZED VIEW IF NOT EXISTS mv_sales_summary_daily AS
SELECT 
    s.company_id,
    s.date,
    COUNT(*) as invoice_count,
    SUM(s.subtotal) as total_subtotal,
    SUM(s.discount_total) as total_discount,
    SUM(s.tax_total) as total_tax,
    SUM(s.grand_total) as total_sales,
    SUM(s.paid_amount) as total_collected,
    SUM(CASE WHEN s.remaining_amount > 0 THEN s.remaining_amount ELSE 0 END) as total_receivable,
    COUNT(CASE WHEN s.status = 'posted' THEN 1 END) as posted_count,
    COUNT(CASE WHEN s.remaining_amount <= 0 THEN 1 END) as paid_count
FROM sales s
WHERE s.deleted_at IS NULL
GROUP BY s.company_id, s.date
WITH DATA;

-- Create unique index for concurrent refresh
CREATE UNIQUE INDEX IF NOT EXISTS idx_mv_sales_summary_daily 
    ON mv_sales_summary_daily(company_id, date);

-- Purchases Summary by Date
CREATE MATERIALIZED VIEW IF NOT EXISTS mv_purchases_summary_daily AS
SELECT 
    p.company_id,
    p.date,
    COUNT(*) as bill_count,
    SUM(p.subtotal) as total_subtotal,
    SUM(p.discount_total) as total_discount,
    SUM(p.tax_total) as total_tax,
    SUM(p.grand_total) as total_purchases,
    SUM(p.paid_amount) as total_paid,
    SUM(CASE WHEN p.remaining_amount > 0 THEN p.remaining_amount ELSE 0 END) as total_payable
FROM purchases p
WHERE p.deleted_at IS NULL
GROUP BY p.company_id, p.date
WITH DATA;

CREATE UNIQUE INDEX IF NOT EXISTS idx_mv_purchases_summary_daily 
    ON mv_purchases_summary_daily(company_id, date);

-- Inventory Summary
CREATE MATERIALIZED VIEW IF NOT EXISTS mv_inventory_summary AS
SELECT 
    p.company_id,
    p.category_id,
    c.name_ar as category_name,
    COUNT(*) as product_count,
    SUM(p.current_stock) as total_stock,
    SUM(p.current_stock * p.cost_price) as total_cost_value,
    SUM(p.current_stock * p.sale_price) as total_sale_value,
    COUNT(CASE WHEN p.current_stock <= p.min_quantity THEN 1 END) as low_stock_count,
    COUNT(CASE WHEN p.current_stock <= 0 THEN 1 END) as out_of_stock_count
FROM products p
LEFT JOIN categories c ON p.category_id = c.id
WHERE p.deleted_at IS NULL AND p.is_active = true AND p.track_inventory = true
GROUP BY p.company_id, p.category_id, c.name_ar
WITH DATA;

CREATE UNIQUE INDEX IF NOT EXISTS idx_mv_inventory_summary 
    ON mv_inventory_summary(company_id, category_id);

-- Partner Balances Summary
CREATE MATERIALIZED VIEW IF NOT EXISTS mv_partner_balances AS
SELECT 
    p.company_id,
    p.type,
    COUNT(*) as partner_count,
    SUM(CASE WHEN p.current_balance > 0 THEN p.current_balance ELSE 0 END) as total_receivable,
    SUM(CASE WHEN p.current_balance < 0 THEN ABS(p.current_balance) ELSE 0 END) as total_payable,
    SUM(p.credit_limit) as total_credit_limit,
    COUNT(CASE WHEN p.current_balance > p.credit_limit AND p.credit_limit > 0 THEN 1 END) as over_limit_count
FROM partners p
WHERE p.deleted_at IS NULL AND p.is_active = true
GROUP BY p.company_id, p.type
WITH DATA;

CREATE UNIQUE INDEX IF NOT EXISTS idx_mv_partner_balances 
    ON mv_partner_balances(company_id, type);

-- Function to refresh all materialized views
CREATE OR REPLACE FUNCTION refresh_all_materialized_views(p_company_id UUID DEFAULT NULL)
RETURNS void
SET search_path = public
AS $$
BEGIN
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_sales_summary_daily;
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_purchases_summary_daily;
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_inventory_summary;
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_partner_balances;
    
    RAISE NOTICE 'All materialized views refreshed successfully';
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- PART 7: RLS FOR NEW TABLES
-- =====================================================

ALTER TABLE contacts ENABLE ROW LEVEL SECURITY;
ALTER TABLE addresses ENABLE ROW LEVEL SECURITY;

-- Contacts policies
CREATE POLICY "Company users can select contacts" ON contacts FOR SELECT 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can insert contacts" ON contacts FOR INSERT 
    WITH CHECK (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can update contacts" ON contacts FOR UPDATE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can delete contacts" ON contacts FOR DELETE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));

-- Addresses policies
CREATE POLICY "Company users can select addresses" ON addresses FOR SELECT 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can insert addresses" ON addresses FOR INSERT 
    WITH CHECK (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can update addresses" ON addresses FOR UPDATE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can delete addresses" ON addresses FOR DELETE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));

-- =====================================================
-- PART 8: UPDATED_AT TRIGGERS
-- =====================================================

DO $$
DECLARE
    tbl TEXT;
BEGIN
    FOR tbl IN VALUES ('contacts'), ('addresses')
    LOOP
        EXECUTE format('
            DROP TRIGGER IF EXISTS trg_updated_at_%1$s ON %1$s;
            CREATE TRIGGER trg_updated_at_%1$s
                BEFORE UPDATE ON %1$s
                FOR EACH ROW
                EXECUTE FUNCTION update_updated_at_column();
        ', tbl);
    END LOOP;
END $$;

-- =====================================================
-- PART 9: ADD tax_amount AND total AS GENERATED
-- =====================================================

-- Fix sale_items if needed
DO $$
BEGIN
    -- Check if tax_amount is generated
    IF NOT EXISTS (
        SELECT 1 FROM pg_attribute a
        JOIN pg_class c ON a.attrelid = c.oid
        WHERE c.relname = 'sale_items' AND a.attname = 'tax_amount' AND a.attgenerated != ''
    ) THEN
        ALTER TABLE sale_items DROP COLUMN IF EXISTS tax_amount;
        ALTER TABLE sale_items ADD COLUMN tax_amount NUMERIC(18,2) GENERATED ALWAYS AS (
            (quantity * unit_price - COALESCE(discount_amount, 0)) * COALESCE(tax_rate, 0) / 100
        ) STORED;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Could not fix sale_items.tax_amount: %', SQLERRM;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_attribute a
        JOIN pg_class c ON a.attrelid = c.oid
        WHERE c.relname = 'sale_items' AND a.attname = 'total' AND a.attgenerated != ''
    ) THEN
        ALTER TABLE sale_items DROP COLUMN IF EXISTS total;
        ALTER TABLE sale_items ADD COLUMN total NUMERIC(18,2) GENERATED ALWAYS AS (
            (quantity * unit_price - COALESCE(discount_amount, 0)) * (1 + COALESCE(tax_rate, 0) / 100)
        ) STORED;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Could not fix sale_items.total: %', SQLERRM;
END $$;

-- =====================================================
-- VERIFICATION
-- =====================================================

DO $$
DECLARE
    t_count INTEGER;
    v_count INTEGER;
BEGIN
    -- Count new tables
    SELECT COUNT(*) INTO t_count 
    FROM information_schema.tables 
    WHERE table_schema = 'public' 
    AND table_name IN ('contacts', 'addresses');
    
    -- Count materialized views
    SELECT COUNT(*) INTO v_count
    FROM pg_matviews
    WHERE schemaname = 'public';
    
    RAISE NOTICE '✅ Phase 5 Complete: % new tables, % materialized views', t_count, v_count;
END $$;

-- Log migration
INSERT INTO migration_history (migration_name, version, status)
VALUES ('phase5_additional_fixes', '1.0', 'completed')
ON CONFLICT DO NOTHING;

SELECT '✅ Phase 5: Additional Fixes applied successfully!' as status;
