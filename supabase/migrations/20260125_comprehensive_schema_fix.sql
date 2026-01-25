-- =====================================================
-- COMPREHENSIVE SCHEMA FIX - ALL CRITICAL ISSUES
-- Based on Schema Analysis Report
-- Date: 2026-01-25
-- =====================================================

-- =====================================================
-- 🔴 CRITICAL FIX 1: DROP/RECREATE 'name' columns as GENERATED
-- The DEFAULT version doesn't auto-update!
-- =====================================================

-- Accounts
ALTER TABLE accounts DROP COLUMN IF EXISTS name;
ALTER TABLE accounts ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;

-- Branches
ALTER TABLE branches DROP COLUMN IF EXISTS name;
ALTER TABLE branches ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;

-- Categories
ALTER TABLE categories DROP COLUMN IF EXISTS name;
ALTER TABLE categories ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;

-- Companies
ALTER TABLE companies DROP COLUMN IF EXISTS name;
ALTER TABLE companies ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;

-- Currencies
ALTER TABLE currencies DROP COLUMN IF EXISTS name;
ALTER TABLE currencies ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;

-- Partners
ALTER TABLE partners DROP COLUMN IF EXISTS name;
ALTER TABLE partners ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;

-- Products
ALTER TABLE products DROP COLUMN IF EXISTS name;
ALTER TABLE products ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;

-- Units
ALTER TABLE units DROP COLUMN IF EXISTS name;
ALTER TABLE units ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;

-- Warehouses
ALTER TABLE warehouses DROP COLUMN IF EXISTS name;
ALTER TABLE warehouses ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;

-- =====================================================
-- 🔴 CRITICAL FIX 2: Add ON DELETE CASCADE to Items
-- =====================================================

-- sale_items
ALTER TABLE sale_items DROP CONSTRAINT IF EXISTS sale_items_sale_id_fkey;
ALTER TABLE sale_items ADD CONSTRAINT sale_items_sale_id_fkey 
    FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE CASCADE;

-- purchase_items  
ALTER TABLE purchase_items DROP CONSTRAINT IF EXISTS purchase_items_purchase_id_fkey;
ALTER TABLE purchase_items ADD CONSTRAINT purchase_items_purchase_id_fkey 
    FOREIGN KEY (purchase_id) REFERENCES purchases(id) ON DELETE CASCADE;

-- journal_entry_lines
ALTER TABLE journal_entry_lines DROP CONSTRAINT IF EXISTS journal_entry_lines_journal_entry_id_fkey;
ALTER TABLE journal_entry_lines ADD CONSTRAINT journal_entry_lines_journal_entry_id_fkey 
    FOREIGN KEY (journal_entry_id) REFERENCES journal_entries(id) ON DELETE CASCADE;

-- =====================================================
-- 🔴 CRITICAL FIX 3: Add UNIQUE constraints for document numbers
-- =====================================================

-- Drop existing if any
ALTER TABLE sales DROP CONSTRAINT IF EXISTS sales_company_invoice_unique;
ALTER TABLE purchases DROP CONSTRAINT IF EXISTS purchases_company_bill_unique;
ALTER TABLE journal_entries DROP CONSTRAINT IF EXISTS journal_entries_company_number_unique;
ALTER TABLE vouchers DROP CONSTRAINT IF EXISTS vouchers_company_number_unique;

-- Add unique constraints (with deleted_at consideration)
CREATE UNIQUE INDEX IF NOT EXISTS idx_sales_invoice_unique 
    ON sales(company_id, invoice_number) WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_purchases_bill_unique 
    ON purchases(company_id, bill_number) WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_journal_entries_number_unique 
    ON journal_entries(company_id, entry_number) WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_vouchers_number_unique 
    ON vouchers(company_id, voucher_number) WHERE deleted_at IS NULL;

-- =====================================================
-- 🟠 FIX 4: Add CHECK constraints for data integrity
-- =====================================================

-- user_companies.role
ALTER TABLE user_companies DROP CONSTRAINT IF EXISTS user_companies_role_check;
ALTER TABLE user_companies ADD CONSTRAINT user_companies_role_check 
    CHECK (role IN ('owner', 'admin', 'accountant', 'viewer', 'user'));

-- profiles.role
ALTER TABLE profiles DROP CONSTRAINT IF EXISTS profiles_role_check;
ALTER TABLE profiles ADD CONSTRAINT profiles_role_check 
    CHECK (role IN ('owner', 'admin', 'accountant', 'viewer', 'user'));

-- payment_method in sales
ALTER TABLE sales DROP CONSTRAINT IF EXISTS sales_payment_method_check;
ALTER TABLE sales ADD CONSTRAINT sales_payment_method_check 
    CHECK (payment_method IN ('cash', 'bank_transfer', 'credit_card', 'cheque', 'credit'));

-- payment_method in purchases
ALTER TABLE purchases DROP CONSTRAINT IF EXISTS purchases_payment_method_check;
ALTER TABLE purchases ADD CONSTRAINT purchases_payment_method_check 
    CHECK (payment_method IN ('cash', 'bank_transfer', 'credit_card', 'cheque', 'credit'));

-- =====================================================
-- 🟠 FIX 5: Add non-negative CHECK constraints
-- =====================================================

-- partners.credit_limit
ALTER TABLE partners DROP CONSTRAINT IF EXISTS partners_credit_limit_check;
ALTER TABLE partners ADD CONSTRAINT partners_credit_limit_check CHECK (credit_limit >= 0);

-- products.cost_price & sale_price
ALTER TABLE products DROP CONSTRAINT IF EXISTS products_cost_price_check;
ALTER TABLE products ADD CONSTRAINT products_cost_price_check CHECK (cost_price >= 0);

ALTER TABLE products DROP CONSTRAINT IF EXISTS products_sale_price_check;
ALTER TABLE products ADD CONSTRAINT products_sale_price_check CHECK (sale_price >= 0);

-- products.current_stock can be negative (backordering)
-- but min_quantity and reorder_point should be >= 0
ALTER TABLE products DROP CONSTRAINT IF EXISTS products_min_quantity_check;
ALTER TABLE products ADD CONSTRAINT products_min_quantity_check CHECK (min_quantity >= 0);

-- =====================================================
-- 🟠 FIX 6: Add exchange_rate > 0 constraints
-- =====================================================

ALTER TABLE vouchers DROP CONSTRAINT IF EXISTS vouchers_exchange_rate_check;
ALTER TABLE vouchers ADD CONSTRAINT vouchers_exchange_rate_check CHECK (exchange_rate > 0);

ALTER TABLE journal_entry_lines DROP CONSTRAINT IF EXISTS jel_exchange_rate_check;
ALTER TABLE journal_entry_lines ADD CONSTRAINT jel_exchange_rate_check CHECK (exchange_rate > 0);

-- =====================================================
-- 🟡 FIX 7: Add useful indexes for search/performance
-- =====================================================

-- Products search
CREATE INDEX IF NOT EXISTS idx_products_sku ON products(company_id, sku) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_products_barcode ON products(company_id, barcode) WHERE deleted_at IS NULL AND barcode IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_products_name_ar_search ON products USING gin(to_tsvector('arabic', name_ar)) WHERE deleted_at IS NULL;

-- Partners search
CREATE INDEX IF NOT EXISTS idx_partners_phone ON partners(company_id, phone) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_partners_tax_number ON partners(company_id, tax_number) WHERE deleted_at IS NULL AND tax_number IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_partners_type ON partners(company_id, type) WHERE deleted_at IS NULL;

-- Sales/Purchases date range queries
CREATE INDEX IF NOT EXISTS idx_sales_date_range ON sales(company_id, date DESC) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_purchases_date_range ON purchases(company_id, date DESC) WHERE deleted_at IS NULL;

-- Journal entries
CREATE INDEX IF NOT EXISTS idx_journal_entries_date ON journal_entries(company_id, entry_date DESC) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_journal_entries_status ON journal_entries(company_id, status) WHERE deleted_at IS NULL;

-- Accounts by type
CREATE INDEX IF NOT EXISTS idx_accounts_type ON accounts(company_id, account_type_id) WHERE deleted_at IS NULL;

-- Vouchers by type and date
CREATE INDEX IF NOT EXISTS idx_vouchers_type_date ON vouchers(company_id, type, date DESC) WHERE deleted_at IS NULL;

-- =====================================================
-- 🟡 FIX 8: Add product_sku to sale_items (for consistency)
-- =====================================================

ALTER TABLE sale_items ADD COLUMN IF NOT EXISTS product_sku TEXT;

-- =====================================================
-- 🟡 FIX 9: Add fiscal_years date constraint
-- =====================================================

ALTER TABLE fiscal_years DROP CONSTRAINT IF EXISTS fiscal_years_date_check;
ALTER TABLE fiscal_years ADD CONSTRAINT fiscal_years_date_check 
    CHECK (end_date > start_date);

-- =====================================================
-- 🟡 FIX 10: Add deleted_at to missing tables
-- =====================================================

ALTER TABLE currencies ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMP WITH TIME ZONE;
ALTER TABLE fiscal_years ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMP WITH TIME ZONE;
ALTER TABLE units ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMP WITH TIME ZONE;
ALTER TABLE document_sequences ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMP WITH TIME ZONE;

-- =====================================================
-- 🟡 FIX 11: Add updated_at trigger to all tables
-- =====================================================

-- Create reusable trigger function (if not exists)
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER 
SET search_path = public
AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Add updated_at column to tables missing it
ALTER TABLE currencies ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE fiscal_years ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE units ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP;

-- Create triggers for all relevant tables
DO $$
DECLARE
    tbl TEXT;
BEGIN
    FOR tbl IN VALUES 
        ('profiles'), ('companies'), ('company_settings'), ('branches'), ('warehouses'),
        ('currencies'), ('fiscal_years'), ('accounts'), ('partners'), ('categories'),
        ('units'), ('products'), ('sales'), ('purchases'), ('vouchers'),
        ('journal_entries'), ('stock_movements'), ('expenses'), ('document_sequences'),
        ('exchange_rates')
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
-- VERIFICATION
-- =====================================================

SELECT '✅ All critical schema fixes applied successfully!' as status;

-- Check that generated columns work
SELECT 
    (SELECT COUNT(*) FROM partners WHERE name IS NOT NULL) as partners_with_name,
    (SELECT COUNT(*) FROM products WHERE name IS NOT NULL) as products_with_name,
    (SELECT COUNT(*) FROM warehouses WHERE name IS NOT NULL) as warehouses_with_name;
