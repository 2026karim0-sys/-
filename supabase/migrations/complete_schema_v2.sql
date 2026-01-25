-- =====================================================
-- ALZHRA ACCOUNTING SYSTEM - COMPLETE DATABASE SCHEMA
-- Version: 2.0 | Enhanced Production Ready
-- Date: 2026-01-24
-- =====================================================
-- ENHANCEMENTS in v2.0:
-- ✅ Soft delete (deleted_at) for all main tables
-- ✅ Document sequences for invoice/bill numbering
-- ✅ Audit logs for tracking changes
-- ✅ Company settings table
-- ✅ Enhanced helper functions
-- ✅ System metrics for monitoring
-- ✅ Additional constraints and indexes
-- =====================================================

-- =====================================================
-- PART 1: ENABLE EXTENSIONS
-- =====================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- =====================================================
-- PART 2: HELPER FUNCTIONS
-- =====================================================

-- Check if column exists
CREATE OR REPLACE FUNCTION column_exists(p_table_name text, p_column_name text)
RETURNS boolean AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = p_table_name 
        AND column_name = p_column_name
    );
END;
$$ LANGUAGE plpgsql;

-- Check if index exists
CREATE OR REPLACE FUNCTION index_exists(p_index_name text)
RETURNS boolean AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM pg_indexes 
        WHERE schemaname = 'public' 
        AND indexname = p_index_name
    );
END;
$$ LANGUAGE plpgsql;

-- Check if constraint exists
CREATE OR REPLACE FUNCTION constraint_exists(p_constraint_name text)
RETURNS boolean AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM pg_constraint 
        WHERE conname = p_constraint_name
    );
END;
$$ LANGUAGE plpgsql;

-- Get current user ID safely
CREATE OR REPLACE FUNCTION get_current_user_id()
RETURNS UUID AS $$
BEGIN
    RETURN COALESCE(auth.uid(), NULL);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Get user's company ID
CREATE OR REPLACE FUNCTION get_user_company_id()
RETURNS UUID AS $$
DECLARE
    company_id UUID;
BEGIN
    SELECT uc.company_id INTO company_id
    FROM user_companies uc
    WHERE uc.user_id = auth.uid()
    AND uc.is_default = true
    LIMIT 1;
    RETURN company_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Get account balance
CREATE OR REPLACE FUNCTION get_account_balance(p_account_id UUID)
RETURNS NUMERIC AS $$
DECLARE
    v_balance NUMERIC;
BEGIN
    SELECT current_balance INTO v_balance
    FROM accounts 
    WHERE id = p_account_id;
    
    RETURN COALESCE(v_balance, 0);
EXCEPTION WHEN OTHERS THEN
    RETURN 0;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =====================================================
-- PART 3: DROP EXISTING TABLES (CLEAN START)
-- =====================================================

-- Drop in reverse order of dependencies
DROP TABLE IF EXISTS system_metrics CASCADE;
DROP TABLE IF EXISTS audit_logs CASCADE;
DROP TABLE IF EXISTS document_sequences CASCADE;
DROP TABLE IF EXISTS company_settings CASCADE;
DROP TABLE IF EXISTS error_logs CASCADE;
DROP TABLE IF EXISTS migration_history CASCADE;
DROP TABLE IF EXISTS perf_baseline_pre CASCADE;
DROP TABLE IF EXISTS perf_baseline_post CASCADE;
DROP TABLE IF EXISTS notifications CASCADE;
DROP TABLE IF EXISTS stock_movements CASCADE;
DROP TABLE IF EXISTS sale_items CASCADE;
DROP TABLE IF EXISTS sales CASCADE;
DROP TABLE IF EXISTS purchase_items CASCADE;
DROP TABLE IF EXISTS purchases CASCADE;
DROP TABLE IF EXISTS journal_entry_lines CASCADE;
DROP TABLE IF EXISTS journal_entries CASCADE;
DROP TABLE IF EXISTS vouchers CASCADE;
DROP TABLE IF EXISTS expenses CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS categories CASCADE;
DROP TABLE IF EXISTS units CASCADE;
DROP TABLE IF EXISTS partners CASCADE;
DROP TABLE IF EXISTS accounts CASCADE;
DROP TABLE IF EXISTS account_types CASCADE;
DROP TABLE IF EXISTS fiscal_years CASCADE;
DROP TABLE IF EXISTS warehouses CASCADE;
DROP TABLE IF EXISTS branches CASCADE;
DROP TABLE IF EXISTS currencies CASCADE;
DROP TABLE IF EXISTS user_companies CASCADE;
DROP TABLE IF EXISTS companies CASCADE;
DROP TABLE IF EXISTS profiles CASCADE;

-- =====================================================
-- PART 4: CORE TABLES
-- =====================================================

-- 4.1 Profiles (linked to auth.users)
CREATE TABLE profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT UNIQUE NOT NULL,
    full_name TEXT,
    phone TEXT,
    avatar_url TEXT,
    role TEXT DEFAULT 'user',
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 4.2 Companies
CREATE TABLE companies (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name_ar TEXT NOT NULL,
    name_en TEXT,
    logo_url TEXT,
    tax_number TEXT,
    commercial_register TEXT,
    address TEXT,
    city TEXT,
    country TEXT DEFAULT 'SA',
    phone TEXT,
    email TEXT,
    website TEXT,
    default_currency TEXT DEFAULT 'SAR',
    fiscal_year_start INTEGER DEFAULT 1,
    settings JSONB DEFAULT '{}'::jsonb,
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 4.3 Company Settings (separate for performance)
CREATE TABLE company_settings (
    company_id UUID PRIMARY KEY REFERENCES companies(id) ON DELETE CASCADE,
    invoice_prefix TEXT DEFAULT 'INV',
    purchase_prefix TEXT DEFAULT 'PUR',
    voucher_prefix TEXT DEFAULT 'VCH',
    journal_prefix TEXT DEFAULT 'JRN',
    default_warehouse_id UUID,
    default_branch_id UUID,
    default_tax_rate NUMERIC(5, 2) DEFAULT 15,
    fiscal_year_start_month INTEGER DEFAULT 1,
    number_format JSONB DEFAULT '{
        "decimal_places": 2,
        "thousands_separator": ",",
        "decimal_separator": "."
    }'::jsonb,
    invoice_settings JSONB DEFAULT '{
        "show_logo": true,
        "show_tax_details": true,
        "footer_text": ""
    }'::jsonb,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 4.4 User-Company Link (Many-to-Many)
CREATE TABLE user_companies (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    role TEXT DEFAULT 'owner',
    is_default BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    -- Prevent duplicate user-company pairs
    UNIQUE(user_id, company_id)
);

-- 4.5 Currencies
CREATE TABLE currencies (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    code TEXT NOT NULL,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    symbol TEXT,
    exchange_rate NUMERIC(18, 6) DEFAULT 1,
    is_base BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    -- Prevent duplicate currency codes per company
    UNIQUE(company_id, code)
);

-- 4.6 Branches
CREATE TABLE branches (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    code TEXT,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    address TEXT,
    phone TEXT,
    is_main BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    -- Prevent duplicate branch codes per company
    UNIQUE(company_id, code)
);

-- 4.7 Warehouses
CREATE TABLE warehouses (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    branch_id UUID REFERENCES branches(id),
    code TEXT,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    address TEXT,
    is_main BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    -- Prevent duplicate warehouse codes per company
    UNIQUE(company_id, code)
);

-- =====================================================
-- PART 5: DOCUMENT SEQUENCES
-- =====================================================

CREATE TABLE document_sequences (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    prefix TEXT NOT NULL,
    year INTEGER NOT NULL,
    sequence INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, prefix, year)
);

-- Function to generate sequence numbers
CREATE OR REPLACE FUNCTION generate_sequence_number(
    p_prefix TEXT,
    p_company_id UUID
)
RETURNS TEXT AS $$
DECLARE
    v_next_num INTEGER;
    v_year INTEGER;
BEGIN
    v_year := EXTRACT(YEAR FROM CURRENT_DATE);
    
    -- Lock and get next sequence
    INSERT INTO document_sequences (company_id, prefix, year, sequence)
    VALUES (p_company_id, p_prefix, v_year, 1)
    ON CONFLICT (company_id, prefix, year) 
    DO UPDATE SET 
        sequence = document_sequences.sequence + 1,
        updated_at = CURRENT_TIMESTAMP
    RETURNING sequence INTO v_next_num;
    
    RETURN p_prefix || '-' || v_year || '-' || LPAD(v_next_num::TEXT, 6, '0');
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- PART 6: ACCOUNTING TABLES
-- =====================================================

-- 6.1 Fiscal Years
CREATE TABLE fiscal_years (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    is_closed BOOLEAN DEFAULT false,
    is_current BOOLEAN DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_fiscal_years_dates CHECK (end_date > start_date),
    UNIQUE(company_id, start_date)
);

-- 6.2 Account Types
CREATE TABLE account_types (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    code TEXT UNIQUE NOT NULL,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    nature TEXT CHECK (nature IN ('debit', 'credit')),
    category TEXT CHECK (category IN ('assets', 'liabilities', 'equity', 'revenue', 'expenses')),
    sort_order INTEGER DEFAULT 0
);

-- 6.3 Accounts (Chart of Accounts)
CREATE TABLE accounts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    account_type_id UUID REFERENCES account_types(id),
    parent_id UUID REFERENCES accounts(id),
    code TEXT NOT NULL,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    description TEXT,
    current_balance NUMERIC(18, 2) DEFAULT 0,
    is_active BOOLEAN DEFAULT true,
    is_system BOOLEAN DEFAULT false,
    level INTEGER DEFAULT 1,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    updated_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, code),
    CONSTRAINT chk_account_no_self_parent CHECK (parent_id IS NULL OR parent_id != id)
);

-- =====================================================
-- PART 7: BUSINESS TABLES
-- =====================================================

-- 7.1 Partners (Customers & Suppliers)
CREATE TABLE partners (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    type TEXT NOT NULL CHECK (type IN ('customer', 'supplier', 'both')),
    code TEXT,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    tax_number TEXT,
    phone TEXT,
    email TEXT,
    address TEXT,
    city TEXT,
    country TEXT,
    credit_limit NUMERIC(18, 2) DEFAULT 0,
    current_balance NUMERIC(18, 2) DEFAULT 0,
    account_id UUID REFERENCES accounts(id),
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    updated_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, code)
);

-- 7.2 Categories
CREATE TABLE categories (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    parent_id UUID REFERENCES categories(id),
    code TEXT,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    description TEXT,
    image_url TEXT,
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP WITH TIME ZONE,
    sort_order INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, code)
);

-- 7.3 Units of Measurement
CREATE TABLE units (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    code TEXT NOT NULL,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    conversion_factor NUMERIC(18, 6) DEFAULT 1,
    base_unit_id UUID REFERENCES units(id),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, code)
);

-- 7.4 Products
CREATE TABLE products (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    category_id UUID REFERENCES categories(id),
    unit_id UUID REFERENCES units(id),
    sku TEXT,
    barcode TEXT,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    description TEXT,
    cost_price NUMERIC(18, 2) DEFAULT 0,
    sale_price NUMERIC(18, 2) DEFAULT 0,
    tax_rate NUMERIC(5, 2) DEFAULT 15,
    current_stock NUMERIC(18, 3) DEFAULT 0,
    min_quantity INTEGER DEFAULT 0,
    reorder_point INTEGER DEFAULT 0,
    image_url TEXT,
    is_active BOOLEAN DEFAULT true,
    is_service BOOLEAN DEFAULT false,
    track_inventory BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    updated_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, sku),
    CONSTRAINT chk_products_prices CHECK (cost_price >= 0 AND sale_price >= 0),
    CONSTRAINT chk_products_quantities CHECK (min_quantity >= 0 AND reorder_point >= 0),
    CONSTRAINT chk_sale_price_gte_cost CHECK (sale_price >= cost_price OR is_service = true)
);

-- =====================================================
-- PART 8: TRANSACTION TABLES
-- =====================================================

-- 8.1 Sales
CREATE TABLE sales (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    branch_id UUID REFERENCES branches(id),
    warehouse_id UUID REFERENCES warehouses(id),
    customer_id UUID REFERENCES partners(id),
    invoice_number TEXT NOT NULL,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date DATE,
    currency_code TEXT DEFAULT 'SAR',
    exchange_rate NUMERIC(18, 6) DEFAULT 1,
    subtotal NUMERIC(18, 2) DEFAULT 0,
    discount_total NUMERIC(18, 2) DEFAULT 0,
    tax_total NUMERIC(18, 2) DEFAULT 0,
    grand_total NUMERIC(18, 2) DEFAULT 0,
    paid_amount NUMERIC(18, 2) DEFAULT 0,
    remaining_amount NUMERIC(18, 2) GENERATED ALWAYS AS (grand_total - paid_amount) STORED,
    payment_method TEXT DEFAULT 'cash',
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'confirmed', 'posted', 'cancelled', 'void')),
    notes TEXT,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    updated_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, invoice_number),
    CONSTRAINT chk_sales_totals CHECK (grand_total >= 0 AND paid_amount >= 0),
    CONSTRAINT chk_sales_paid_amount CHECK (paid_amount <= grand_total),
    CONSTRAINT chk_sales_dates CHECK (due_date IS NULL OR due_date >= date),
    CONSTRAINT chk_sales_exchange_rate CHECK (exchange_rate > 0),
    CONSTRAINT chk_sales_date_not_future CHECK (date <= CURRENT_DATE + INTERVAL '1 day')
);

-- 8.2 Sale Items
CREATE TABLE sale_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    sale_id UUID NOT NULL REFERENCES sales(id) ON DELETE CASCADE,
    product_id UUID REFERENCES products(id),
    product_name TEXT NOT NULL,
    quantity NUMERIC(18, 3) NOT NULL,
    unit_price NUMERIC(18, 2) NOT NULL,
    discount_amount NUMERIC(18, 2) DEFAULT 0,
    tax_rate NUMERIC(5, 2) DEFAULT 15,
    tax_amount NUMERIC(18, 2) GENERATED ALWAYS AS (
        (quantity * unit_price - discount_amount) * tax_rate / 100
    ) STORED,
    total NUMERIC(18, 2) GENERATED ALWAYS AS (
        (quantity * unit_price - discount_amount) * (1 + tax_rate / 100)
    ) STORED,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_sale_items_quantity CHECK (quantity > 0 AND unit_price >= 0)
);

-- 8.3 Purchases
CREATE TABLE purchases (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    branch_id UUID REFERENCES branches(id),
    warehouse_id UUID REFERENCES warehouses(id),
    supplier_id UUID REFERENCES partners(id),
    bill_number TEXT NOT NULL,
    supplier_invoice_ref TEXT,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date DATE,
    currency_code TEXT DEFAULT 'SAR',
    exchange_rate NUMERIC(18, 6) DEFAULT 1,
    subtotal NUMERIC(18, 2) DEFAULT 0,
    discount_total NUMERIC(18, 2) DEFAULT 0,
    tax_total NUMERIC(18, 2) DEFAULT 0,
    shipping_cost NUMERIC(18, 2) DEFAULT 0,
    grand_total NUMERIC(18, 2) DEFAULT 0,
    paid_amount NUMERIC(18, 2) DEFAULT 0,
    remaining_amount NUMERIC(18, 2) GENERATED ALWAYS AS (grand_total - paid_amount) STORED,
    payment_method TEXT DEFAULT 'cash',
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'confirmed', 'received', 'posted', 'cancelled', 'void')),
    notes TEXT,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    updated_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, bill_number),
    CONSTRAINT chk_purchases_totals CHECK (grand_total >= 0 AND paid_amount >= 0),
    CONSTRAINT chk_purchases_paid_amount CHECK (paid_amount <= grand_total),
    CONSTRAINT chk_purchases_dates CHECK (due_date IS NULL OR due_date >= date),
    CONSTRAINT chk_purchases_exchange_rate CHECK (exchange_rate > 0),
    CONSTRAINT chk_purchases_date_not_future CHECK (date <= CURRENT_DATE + INTERVAL '1 day')
);

-- 8.4 Purchase Items
CREATE TABLE purchase_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    purchase_id UUID NOT NULL REFERENCES purchases(id) ON DELETE CASCADE,
    product_id UUID REFERENCES products(id),
    product_name TEXT NOT NULL,
    product_sku TEXT,
    quantity NUMERIC(18, 3) NOT NULL,
    unit_id UUID REFERENCES units(id),
    cost_price NUMERIC(18, 2) NOT NULL,
    tax_rate NUMERIC(5, 2) DEFAULT 15,
    tax_amount NUMERIC(18, 2) GENERATED ALWAYS AS (
        (quantity * cost_price) * tax_rate / 100
    ) STORED,
    total NUMERIC(18, 2) GENERATED ALWAYS AS (
        (quantity * cost_price) * (1 + tax_rate / 100)
    ) STORED,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_purchase_items_quantity CHECK (quantity > 0 AND cost_price >= 0)
);

-- =====================================================
-- PART 9: ACCOUNTING ENTRIES
-- =====================================================

-- 9.1 Vouchers (Cash/Bank Receipts & Payments)
CREATE TABLE vouchers (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    voucher_number TEXT NOT NULL,
    type TEXT NOT NULL CHECK (type IN ('receipt', 'payment', 'journal')),
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    partner_id UUID REFERENCES partners(id),
    account_id UUID REFERENCES accounts(id),
    amount NUMERIC(18, 2) NOT NULL,
    currency_code TEXT DEFAULT 'SAR',
    exchange_rate NUMERIC(18, 6) DEFAULT 1,
    description TEXT,
    reference_type TEXT,
    reference_id UUID,
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'posted', 'cancelled')),
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, voucher_number),
    CONSTRAINT chk_vouchers_amount CHECK (amount > 0)
);

-- 9.2 Journal Entries
CREATE TABLE journal_entries (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    fiscal_year_id UUID REFERENCES fiscal_years(id),
    entry_number TEXT NOT NULL,
    entry_date DATE NOT NULL DEFAULT CURRENT_DATE,
    reference_type TEXT,
    reference_id UUID,
    description TEXT,
    total_debit NUMERIC(18, 2) DEFAULT 0,
    total_credit NUMERIC(18, 2) DEFAULT 0,
    currency_code TEXT DEFAULT 'SAR',
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'posted', 'cancelled')),
    is_auto BOOLEAN DEFAULT false,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, entry_number),
    CONSTRAINT chk_journal_entries_balance CHECK (ABS(COALESCE(total_debit, 0) - COALESCE(total_credit, 0)) < 0.01)
);

-- 9.3 Journal Entry Lines
CREATE TABLE journal_entry_lines (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    journal_entry_id UUID NOT NULL REFERENCES journal_entries(id) ON DELETE CASCADE,
    account_id UUID NOT NULL REFERENCES accounts(id),
    partner_id UUID REFERENCES partners(id),
    description TEXT,
    debit_amount NUMERIC(18, 2) DEFAULT 0,
    credit_amount NUMERIC(18, 2) DEFAULT 0,
    currency_code TEXT DEFAULT 'SAR',
    exchange_rate NUMERIC(18, 6) DEFAULT 1,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_entry_line_amount CHECK (
        (debit_amount > 0 AND credit_amount = 0) OR
        (credit_amount > 0 AND debit_amount = 0) OR
        (debit_amount = 0 AND credit_amount = 0)
    )
);

-- =====================================================
-- PART 10: INVENTORY & OTHER TABLES
-- =====================================================

-- 10.1 Stock Movements
CREATE TABLE stock_movements (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES products(id),
    warehouse_id UUID REFERENCES warehouses(id),
    movement_type TEXT NOT NULL CHECK (movement_type IN ('in', 'out', 'transfer', 'adjustment')),
    quantity NUMERIC(18, 3) NOT NULL,
    unit_cost NUMERIC(18, 2) DEFAULT 0,
    reference_type TEXT,
    reference_id UUID,
    notes TEXT,
    created_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_stock_movements_quantity CHECK (quantity != 0)
);

-- 10.2 Expenses
CREATE TABLE expenses (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    account_id UUID REFERENCES accounts(id),
    category TEXT,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    amount NUMERIC(18, 2) NOT NULL,
    currency_code TEXT DEFAULT 'SAR',
    description TEXT,
    receipt_url TEXT,
    is_recurring BOOLEAN DEFAULT false,
    recurring_interval TEXT,
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'paid', 'cancelled')),
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_expenses_amount CHECK (amount > 0)
);

-- 10.3 Notifications
CREATE TABLE notifications (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    type TEXT NOT NULL,
    title TEXT NOT NULL,
    message TEXT,
    data JSONB DEFAULT '{}'::jsonb,
    is_read BOOLEAN DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- =====================================================
-- PART 11: SYSTEM & AUDIT TABLES
-- =====================================================

-- 11.1 Migration History
CREATE TABLE migration_history (
    id SERIAL PRIMARY KEY,
    migration_name TEXT NOT NULL,
    version TEXT,
    applied_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    status TEXT,
    error_message TEXT
);

-- 11.2 Error Logs
CREATE TABLE error_logs (
    id SERIAL PRIMARY KEY,
    table_name TEXT,
    record_id TEXT,
    error_type TEXT,
    message TEXT,
    stack_trace TEXT,
    user_id UUID,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 11.3 Audit Logs
CREATE TABLE audit_logs (
    id SERIAL PRIMARY KEY,
    table_name TEXT NOT NULL,
    record_id TEXT NOT NULL,
    operation TEXT NOT NULL CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
    old_values JSONB,
    new_values JSONB,
    changed_fields TEXT[],
    user_id UUID REFERENCES profiles(id),
    ip_address TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 11.4 System Metrics
CREATE TABLE system_metrics (
    id SERIAL PRIMARY KEY,
    metric_name TEXT NOT NULL,
    metric_value NUMERIC,
    labels JSONB DEFAULT '{}'::jsonb,
    recorded_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- =====================================================
-- PART 12: DEFAULT DATA (Account Types)
-- =====================================================

INSERT INTO account_types (code, name_ar, name_en, nature, category, sort_order) VALUES
('1', 'الأصول', 'Assets', 'debit', 'assets', 1),
('2', 'الخصوم', 'Liabilities', 'credit', 'liabilities', 2),
('3', 'حقوق الملكية', 'Equity', 'credit', 'equity', 3),
('4', 'الإيرادات', 'Revenue', 'credit', 'revenue', 4),
('5', 'المصروفات', 'Expenses', 'debit', 'expenses', 5);

-- =====================================================
-- PART 13: AUTO-CREATION TRIGGER (NEW USER SIGNUP)
-- =====================================================

CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
    new_company_id UUID;
    new_branch_id UUID;
    new_warehouse_id UUID;
    new_fiscal_year_id UUID;
    current_year INTEGER;
    v_error_context TEXT;
BEGIN
    current_year := EXTRACT(YEAR FROM CURRENT_DATE);
    
    BEGIN
        -- 1. Create Profile
        INSERT INTO profiles (id, email, full_name, role)
        VALUES (
            NEW.id,
            NEW.email,
            COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email, '@', 1)),
            'owner'
        )
        ON CONFLICT (id) DO UPDATE SET 
            email = EXCLUDED.email,
            updated_at = CURRENT_TIMESTAMP;
        
        -- 2. Create Company
        INSERT INTO companies (name_ar, name_en, created_by)
        VALUES (
            'شركتي',
            'My Company',
            NEW.id
        )
        RETURNING id INTO new_company_id;
        
        -- 3. Create Company Settings
        INSERT INTO company_settings (company_id)
        VALUES (new_company_id);
        
        -- 4. Link User to Company
        INSERT INTO user_companies (user_id, company_id, role, is_default)
        VALUES (NEW.id, new_company_id, 'owner', true)
        ON CONFLICT (user_id, company_id) DO NOTHING;
        
        -- 5. Create Default Currencies
        INSERT INTO currencies (company_id, code, name_ar, name_en, symbol, exchange_rate, is_base) VALUES
        (new_company_id, 'SAR', 'ريال سعودي', 'Saudi Riyal', 'ر.س', 1, true),
        (new_company_id, 'USD', 'دولار أمريكي', 'US Dollar', '$', 3.75, false),
        (new_company_id, 'YER', 'ريال يمني', 'Yemeni Rial', '﷼', 0.015, false)
        ON CONFLICT (company_id, code) DO NOTHING;
        
        -- 6. Create Default Branch
        INSERT INTO branches (company_id, code, name_ar, name_en, is_main)
        VALUES (new_company_id, 'MAIN', 'الفرع الرئيسي', 'Main Branch', true)
        RETURNING id INTO new_branch_id;
        
        -- 7. Create Default Warehouse
        INSERT INTO warehouses (company_id, branch_id, code, name_ar, name_en, is_main)
        VALUES (new_company_id, new_branch_id, 'WH-001', 'المستودع الرئيسي', 'Main Warehouse', true)
        RETURNING id INTO new_warehouse_id;
        
        -- 8. Update Company Settings with defaults
        UPDATE company_settings 
        SET default_warehouse_id = new_warehouse_id,
            default_branch_id = new_branch_id
        WHERE company_id = new_company_id;
        
        -- 9. Create Fiscal Year
        INSERT INTO fiscal_years (company_id, name, start_date, end_date, is_current)
        VALUES (
            new_company_id,
            current_year::TEXT,
            make_date(current_year, 1, 1),
            make_date(current_year, 12, 31),
            true
        )
        RETURNING id INTO new_fiscal_year_id;
        
        -- 10. Create Default Chart of Accounts
        -- Assets
        INSERT INTO accounts (company_id, account_type_id, code, name_ar, name_en, is_system, level) VALUES
        (new_company_id, (SELECT id FROM account_types WHERE code = '1'), '1', 'الأصول', 'Assets', true, 1);
        
        INSERT INTO accounts (company_id, account_type_id, parent_id, code, name_ar, name_en, is_system, level) VALUES
        (new_company_id, (SELECT id FROM account_types WHERE code = '1'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '1'),
         '1.1', 'الأصول المتداولة', 'Current Assets', true, 2);
        
        INSERT INTO accounts (company_id, account_type_id, parent_id, code, name_ar, name_en, is_system, level) VALUES
        (new_company_id, (SELECT id FROM account_types WHERE code = '1'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '1.1'),
         '1.1.1', 'الصندوق', 'Cash', true, 3),
        (new_company_id, (SELECT id FROM account_types WHERE code = '1'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '1.1'),
         '1.1.2', 'البنك', 'Bank', true, 3),
        (new_company_id, (SELECT id FROM account_types WHERE code = '1'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '1.1'),
         '1.1.3', 'العملاء (المدينون)', 'Accounts Receivable', true, 3),
        (new_company_id, (SELECT id FROM account_types WHERE code = '1'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '1.1'),
         '1.1.4', 'المخزون', 'Inventory', true, 3);
        
        -- Liabilities
        INSERT INTO accounts (company_id, account_type_id, code, name_ar, name_en, is_system, level) VALUES
        (new_company_id, (SELECT id FROM account_types WHERE code = '2'), '2', 'الخصوم', 'Liabilities', true, 1);
        
        INSERT INTO accounts (company_id, account_type_id, parent_id, code, name_ar, name_en, is_system, level) VALUES
        (new_company_id, (SELECT id FROM account_types WHERE code = '2'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '2'),
         '2.1', 'الموردون (الدائنون)', 'Accounts Payable', true, 2),
        (new_company_id, (SELECT id FROM account_types WHERE code = '2'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '2'),
         '2.2', 'ضريبة القيمة المضافة', 'VAT Payable', true, 2);
        
        -- Equity
        INSERT INTO accounts (company_id, account_type_id, code, name_ar, name_en, is_system, level) VALUES
        (new_company_id, (SELECT id FROM account_types WHERE code = '3'), '3', 'حقوق الملكية', 'Equity', true, 1);
        
        INSERT INTO accounts (company_id, account_type_id, parent_id, code, name_ar, name_en, is_system, level) VALUES
        (new_company_id, (SELECT id FROM account_types WHERE code = '3'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '3'),
         '3.1', 'رأس المال', 'Capital', true, 2),
        (new_company_id, (SELECT id FROM account_types WHERE code = '3'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '3'),
         '3.2', 'الأرباح المحتجزة', 'Retained Earnings', true, 2);
        
        -- Revenue
        INSERT INTO accounts (company_id, account_type_id, code, name_ar, name_en, is_system, level) VALUES
        (new_company_id, (SELECT id FROM account_types WHERE code = '4'), '4', 'الإيرادات', 'Revenue', true, 1);
        
        INSERT INTO accounts (company_id, account_type_id, parent_id, code, name_ar, name_en, is_system, level) VALUES
        (new_company_id, (SELECT id FROM account_types WHERE code = '4'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '4'),
         '4.1', 'إيرادات المبيعات', 'Sales Revenue', true, 2),
        (new_company_id, (SELECT id FROM account_types WHERE code = '4'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '4'),
         '4.2', 'إيرادات أخرى', 'Other Revenue', true, 2);
        
        -- Expenses
        INSERT INTO accounts (company_id, account_type_id, code, name_ar, name_en, is_system, level) VALUES
        (new_company_id, (SELECT id FROM account_types WHERE code = '5'), '5', 'المصروفات', 'Expenses', true, 1);
        
        INSERT INTO accounts (company_id, account_type_id, parent_id, code, name_ar, name_en, is_system, level) VALUES
        (new_company_id, (SELECT id FROM account_types WHERE code = '5'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '5'),
         '5.1', 'تكلفة البضاعة المباعة', 'Cost of Goods Sold', true, 2),
        (new_company_id, (SELECT id FROM account_types WHERE code = '5'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '5'),
         '5.2', 'مصروفات تشغيلية', 'Operating Expenses', true, 2),
        (new_company_id, (SELECT id FROM account_types WHERE code = '5'), 
         (SELECT id FROM accounts WHERE company_id = new_company_id AND code = '5'),
         '5.3', 'مصروفات إدارية', 'Administrative Expenses', true, 2);
        
        -- 11. Create Default Units
        INSERT INTO units (company_id, code, name_ar, name_en) VALUES
        (new_company_id, 'PCS', 'قطعة', 'Piece'),
        (new_company_id, 'KG', 'كيلوجرام', 'Kilogram'),
        (new_company_id, 'M', 'متر', 'Meter'),
        (new_company_id, 'L', 'لتر', 'Liter'),
        (new_company_id, 'BOX', 'صندوق', 'Box')
        ON CONFLICT (company_id, code) DO NOTHING;
        
        -- 12. Initialize Document Sequences
        INSERT INTO document_sequences (company_id, prefix, year, sequence) VALUES
        (new_company_id, 'INV', current_year, 0),
        (new_company_id, 'PUR', current_year, 0),
        (new_company_id, 'VCH', current_year, 0),
        (new_company_id, 'JRN', current_year, 0)
        ON CONFLICT (company_id, prefix, year) DO NOTHING;
        
    EXCEPTION 
        WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS v_error_context = PG_EXCEPTION_CONTEXT;
            
            -- Log error
            INSERT INTO error_logs (table_name, record_id, error_type, message, stack_trace, user_id)
            VALUES ('auth.users', NEW.id::TEXT, 'new_user_setup', SQLERRM, v_error_context, NEW.id);
            
            -- At minimum, create profile
            INSERT INTO profiles (id, email, full_name, role)
            VALUES (
                NEW.id,
                NEW.email,
                COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email, '@', 1)),
                'user'
            )
            ON CONFLICT (id) DO NOTHING;
    END;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Drop existing trigger and create new one
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- =====================================================
-- PART 14: AUTO-UPDATE & AUDIT TRIGGERS
-- =====================================================

-- Auto-update updated_at column
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Audit log trigger function
CREATE OR REPLACE FUNCTION log_changes()
RETURNS TRIGGER AS $$
DECLARE
    old_values JSONB;
    new_values JSONB;
    changed_fields TEXT[];
    key TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        old_values := to_jsonb(OLD);
        new_values := NULL;
    ELSIF TG_OP = 'INSERT' THEN
        old_values := NULL;
        new_values := to_jsonb(NEW);
    ELSIF TG_OP = 'UPDATE' THEN
        old_values := to_jsonb(OLD);
        new_values := to_jsonb(NEW);
        -- Find changed fields
        FOR key IN SELECT jsonb_object_keys(new_values)
        LOOP
            IF old_values->key IS DISTINCT FROM new_values->key THEN
                changed_fields := array_append(changed_fields, key);
            END IF;
        END LOOP;
    END IF;
    
    -- Only log important tables
    INSERT INTO audit_logs (table_name, record_id, operation, old_values, new_values, changed_fields, user_id)
    VALUES (
        TG_TABLE_NAME,
        COALESCE(NEW.id::TEXT, OLD.id::TEXT),
        TG_OP,
        old_values,
        new_values,
        changed_fields,
        auth.uid()
    );
    
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Apply triggers
DO $$ 
DECLARE
    tbl TEXT;
BEGIN
    -- Updated_at triggers
    FOR tbl IN 
        SELECT table_name 
        FROM information_schema.columns 
        WHERE column_name = 'updated_at' 
        AND table_schema = 'public'
        AND table_name NOT IN ('migration_history', 'error_logs', 'audit_logs', 'system_metrics')
    LOOP
        EXECUTE format('DROP TRIGGER IF EXISTS trg_%1$s_updated_at ON %1$s', tbl);
        EXECUTE format('
            CREATE TRIGGER trg_%1$s_updated_at
            BEFORE UPDATE ON %1$s
            FOR EACH ROW 
            WHEN (OLD.* IS DISTINCT FROM NEW.*)
            EXECUTE FUNCTION update_updated_at_column()
        ', tbl);
    END LOOP;
    
    -- Audit triggers for important tables
    FOR tbl IN VALUES 
        ('accounts'), ('sales'), ('purchases'), ('journal_entries'), ('vouchers')
    LOOP
        EXECUTE format('DROP TRIGGER IF EXISTS trg_%1$s_audit ON %1$s', tbl);
        EXECUTE format('
            CREATE TRIGGER trg_%1$s_audit
            AFTER INSERT OR UPDATE OR DELETE ON %1$s
            FOR EACH ROW EXECUTE FUNCTION log_changes()
        ', tbl);
    END LOOP;
END $$;

-- =====================================================
-- PART 15: JOURNAL ENTRY & STOCK TRIGGERS
-- =====================================================

CREATE OR REPLACE FUNCTION validate_journal_balance()
RETURNS TRIGGER AS $$
DECLARE
    entry_total_debit NUMERIC;
    entry_total_credit NUMERIC;
    entry_id UUID;
BEGIN
    IF TG_OP = 'DELETE' THEN
        entry_id := OLD.journal_entry_id;
    ELSE
        entry_id := NEW.journal_entry_id;
    END IF;
    
    SELECT 
        COALESCE(SUM(debit_amount), 0),
        COALESCE(SUM(credit_amount), 0)
    INTO entry_total_debit, entry_total_credit
    FROM journal_entry_lines
    WHERE journal_entry_id = entry_id;
    
    UPDATE journal_entries 
    SET total_debit = entry_total_debit,
        total_credit = entry_total_credit,
        updated_at = CURRENT_TIMESTAMP
    WHERE id = entry_id;
    
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_journal_lines_balance ON journal_entry_lines;
CREATE TRIGGER trg_journal_lines_balance
AFTER INSERT OR UPDATE OR DELETE ON journal_entry_lines
FOR EACH ROW EXECUTE FUNCTION validate_journal_balance();

-- Stock movement trigger
CREATE OR REPLACE FUNCTION update_product_stock()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE products 
        SET current_stock = current_stock + NEW.quantity,
            updated_at = CURRENT_TIMESTAMP
        WHERE id = NEW.product_id;
    ELSIF TG_OP = 'DELETE' THEN
        UPDATE products 
        SET current_stock = current_stock - OLD.quantity,
            updated_at = CURRENT_TIMESTAMP
        WHERE id = OLD.product_id;
    ELSIF TG_OP = 'UPDATE' THEN
        UPDATE products 
        SET current_stock = current_stock - OLD.quantity + NEW.quantity,
            updated_at = CURRENT_TIMESTAMP
        WHERE id = NEW.product_id;
    END IF;
    
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_stock_movement ON stock_movements;
CREATE TRIGGER trg_stock_movement
AFTER INSERT OR UPDATE OR DELETE ON stock_movements
FOR EACH ROW EXECUTE FUNCTION update_product_stock();

-- =====================================================
-- PART 16: ROW LEVEL SECURITY (RLS)
-- =====================================================

-- Enable RLS
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE company_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE currencies ENABLE ROW LEVEL SECURITY;
ALTER TABLE branches ENABLE ROW LEVEL SECURITY;
ALTER TABLE warehouses ENABLE ROW LEVEL SECURITY;
ALTER TABLE fiscal_years ENABLE ROW LEVEL SECURITY;
ALTER TABLE accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE partners ENABLE ROW LEVEL SECURITY;
ALTER TABLE categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE units ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE sales ENABLE ROW LEVEL SECURITY;
ALTER TABLE sale_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchases ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchase_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE vouchers ENABLE ROW LEVEL SECURITY;
ALTER TABLE journal_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE journal_entry_lines ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_movements ENABLE ROW LEVEL SECURITY;
ALTER TABLE expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE document_sequences ENABLE ROW LEVEL SECURITY;

-- Profiles policies
CREATE POLICY "Users can view own profile" ON profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Users can update own profile" ON profiles FOR UPDATE USING (auth.uid() = id);

-- Companies policies
CREATE POLICY "Users can view their companies" ON companies FOR SELECT 
    USING (id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Users can insert companies" ON companies FOR INSERT WITH CHECK (true);
CREATE POLICY "Users can update their companies" ON companies FOR UPDATE 
    USING (id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));

-- Company settings policies
CREATE POLICY "Users can access company settings" ON company_settings FOR ALL
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));

-- User companies policies
CREATE POLICY "Users can view own links" ON user_companies FOR SELECT USING (user_id = auth.uid());
CREATE POLICY "Users can insert own links" ON user_companies FOR INSERT WITH CHECK (user_id = auth.uid());

-- Company data policies
DO $$ 
DECLARE
    tbl TEXT;
BEGIN
    FOR tbl IN VALUES 
        ('currencies'), ('branches'), ('warehouses'), ('fiscal_years'),
        ('accounts'), ('partners'), ('categories'), ('units'), ('products'),
        ('sales'), ('purchases'), ('vouchers'), ('journal_entries'),
        ('stock_movements'), ('expenses'), ('document_sequences')
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS "Company users can select" ON %1$s', tbl);
        EXECUTE format('DROP POLICY IF EXISTS "Company users can insert" ON %1$s', tbl);
        EXECUTE format('DROP POLICY IF EXISTS "Company users can update" ON %1$s', tbl);
        EXECUTE format('DROP POLICY IF EXISTS "Company users can delete" ON %1$s', tbl);
        
        EXECUTE format('
            CREATE POLICY "Company users can select" ON %1$s FOR SELECT 
            USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()))
        ', tbl);
        
        EXECUTE format('
            CREATE POLICY "Company users can insert" ON %1$s FOR INSERT 
            WITH CHECK (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()))
        ', tbl);
        
        EXECUTE format('
            CREATE POLICY "Company users can update" ON %1$s FOR UPDATE 
            USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()))
        ', tbl);
        
        EXECUTE format('
            CREATE POLICY "Company users can delete" ON %1$s FOR DELETE 
            USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()))
        ', tbl);
    END LOOP;
END $$;

-- Child table policies
CREATE POLICY "Users can access sale items" ON sale_items FOR ALL 
    USING (sale_id IN (SELECT id FROM sales WHERE company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid())));

CREATE POLICY "Users can access purchase items" ON purchase_items FOR ALL 
    USING (purchase_id IN (SELECT id FROM purchases WHERE company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid())));

CREATE POLICY "Users can access journal lines" ON journal_entry_lines FOR ALL 
    USING (journal_entry_id IN (SELECT id FROM journal_entries WHERE company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid())));

-- Notifications policies
CREATE POLICY "Users can view own notifications" ON notifications FOR SELECT USING (user_id = auth.uid());
CREATE POLICY "Users can update own notifications" ON notifications FOR UPDATE USING (user_id = auth.uid());

-- =====================================================
-- PART 17: PERFORMANCE INDEXES
-- =====================================================

-- Core lookups
CREATE INDEX idx_user_companies_user ON user_companies(user_id);
CREATE INDEX idx_user_companies_company ON user_companies(company_id);

-- Accounts
CREATE INDEX idx_accounts_company_code ON accounts(company_id, code);
CREATE INDEX idx_accounts_company_parent ON accounts(company_id, parent_id) WHERE parent_id IS NOT NULL;
CREATE INDEX idx_accounts_company_type ON accounts(company_id, account_type_id);
CREATE INDEX idx_accounts_active ON accounts(company_id, code) WHERE is_active = true AND deleted_at IS NULL;

-- Products with soft delete
CREATE INDEX idx_products_company_sku ON products(company_id, sku) WHERE sku IS NOT NULL AND deleted_at IS NULL;
CREATE INDEX idx_products_company_barcode ON products(company_id, barcode) WHERE barcode IS NOT NULL AND deleted_at IS NULL;
CREATE INDEX idx_products_category ON products(category_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_products_active_stock ON products(company_id, current_stock) WHERE is_active = true AND track_inventory = true AND deleted_at IS NULL;

-- Partners
CREATE INDEX idx_partners_company_type ON partners(company_id, type) WHERE deleted_at IS NULL;
CREATE INDEX idx_partners_company_code ON partners(company_id, code) WHERE code IS NOT NULL AND deleted_at IS NULL;

-- Sales (comprehensive)
CREATE INDEX idx_sales_comprehensive ON sales(company_id, date DESC, status) WHERE deleted_at IS NULL;
CREATE INDEX idx_sales_customer ON sales(customer_id) WHERE customer_id IS NOT NULL AND deleted_at IS NULL;
CREATE INDEX idx_sales_invoice_number ON sales(company_id, invoice_number);
CREATE INDEX idx_sales_unpaid ON sales(company_id, customer_id, due_date) 
    WHERE remaining_amount > 0 AND status IN ('posted', 'confirmed') AND deleted_at IS NULL;

-- Purchases
CREATE INDEX idx_purchases_comprehensive ON purchases(company_id, date DESC, status) WHERE deleted_at IS NULL;
CREATE INDEX idx_purchases_supplier ON purchases(supplier_id) WHERE supplier_id IS NOT NULL AND deleted_at IS NULL;
CREATE INDEX idx_purchases_bill_number ON purchases(company_id, bill_number);

-- Journal entries
CREATE INDEX idx_journal_entries_company_date ON journal_entries(company_id, entry_date DESC) WHERE deleted_at IS NULL;
CREATE INDEX idx_journal_entries_company_status ON journal_entries(company_id, status) WHERE deleted_at IS NULL;
CREATE INDEX idx_journal_entry_lines_account ON journal_entry_lines(account_id);

-- Stock movements
CREATE INDEX idx_stock_movements_product ON stock_movements(product_id, created_at DESC);
CREATE INDEX idx_stock_movements_warehouse ON stock_movements(warehouse_id, created_at DESC);

-- Categories
CREATE INDEX idx_categories_company_parent ON categories(company_id, parent_id) WHERE deleted_at IS NULL;

-- Warehouses
CREATE INDEX idx_warehouses_company ON warehouses(company_id) WHERE deleted_at IS NULL;

-- Vouchers
CREATE INDEX idx_vouchers_company_type_date ON vouchers(company_id, type, date DESC) WHERE deleted_at IS NULL;

-- Notifications
CREATE INDEX idx_notifications_user_unread ON notifications(user_id, is_read) WHERE is_read = false;

-- Audit logs
CREATE INDEX idx_audit_logs_table_record ON audit_logs(table_name, record_id);
CREATE INDEX idx_audit_logs_created_at ON audit_logs(created_at DESC);

-- =====================================================
-- PART 18: MONITORING VIEWS
-- =====================================================

CREATE OR REPLACE VIEW vw_table_statistics AS
SELECT 
    schemaname,
    tablename as table_name,
    n_live_tup as row_count,
    n_dead_tup as dead_rows,
    pg_size_pretty(pg_total_relation_size(schemaname || '.' || tablename)) as total_size,
    last_vacuum,
    last_analyze
FROM pg_stat_user_tables
WHERE schemaname = 'public'
ORDER BY n_live_tup DESC;

CREATE OR REPLACE VIEW vw_index_usage AS
SELECT 
    schemaname,
    tablename,
    indexname,
    idx_scan as scans,
    idx_tup_read as tuples_read,
    idx_tup_fetch as tuples_fetched,
    pg_size_pretty(pg_relation_size(indexrelid)) as index_size
FROM pg_stat_user_indexes
WHERE schemaname = 'public'
ORDER BY idx_scan DESC;

-- =====================================================
-- PART 19: FINALIZE
-- =====================================================

-- Update statistics
ANALYZE;

-- Log successful migration
INSERT INTO migration_history (migration_name, version, status)
VALUES ('complete_schema', '2.0', 'completed');

-- Final message
SELECT '✅ ALZHRA ACCOUNTING SYSTEM v2.0 - Database Schema Created Successfully!' as status;
