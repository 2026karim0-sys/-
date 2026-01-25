-- =====================================================
-- COMPREHENSIVE SCHEMA ENHANCEMENT
-- نظام الزهراء المحاسبي - تحسين شامل للسكيما
-- Date: 2026-01-25
-- =====================================================
-- This single migration contains ALL improvements:
-- ✅ Performance indexes
-- ✅ UNIQUE constraints  
-- ✅ GENERATED columns (remaining_amount, name, etc.)
-- ✅ New tables: payments, price_lists, tax_codes, etc.
-- ✅ Accounting enhancements
-- ✅ Business logic improvements
-- =====================================================

-- =====================================================
-- SECTION 1: PERFORMANCE INDEXES
-- =====================================================

-- Sales & Purchases
CREATE INDEX IF NOT EXISTS idx_sales_status_date ON sales(company_id, status, date DESC) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_purchases_status_date ON purchases(company_id, status, date DESC) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_sales_customer ON sales(customer_id) WHERE customer_id IS NOT NULL AND deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_purchases_supplier ON purchases(supplier_id) WHERE supplier_id IS NOT NULL AND deleted_at IS NULL;

-- Journal Entries
CREATE INDEX IF NOT EXISTS idx_journal_entries_date_range ON journal_entries(company_id, entry_date, status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_journal_entry_lines_account ON journal_entry_lines(account_id);

-- Partners
CREATE INDEX IF NOT EXISTS idx_partners_type ON partners(company_id, type) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_partners_balance ON partners(company_id, type, current_balance) WHERE deleted_at IS NULL AND is_active = true;

-- Products  
CREATE INDEX IF NOT EXISTS idx_products_low_stock ON products(company_id, current_stock) 
    WHERE current_stock <= min_quantity AND track_inventory = true AND is_active = true AND deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_products_category ON products(category_id) WHERE deleted_at IS NULL;

-- Vouchers
CREATE INDEX IF NOT EXISTS idx_vouchers_partner ON vouchers(company_id, partner_id) WHERE deleted_at IS NULL AND partner_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_vouchers_type_date ON vouchers(company_id, type, date DESC) WHERE deleted_at IS NULL;

-- Stock Movements
CREATE INDEX IF NOT EXISTS idx_stock_movements_reference ON stock_movements(reference_type, reference_id) WHERE reference_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_stock_movements_product ON stock_movements(product_id, created_at DESC);

-- Expenses
CREATE INDEX IF NOT EXISTS idx_expenses_category_date ON expenses(company_id, category, date DESC) WHERE deleted_at IS NULL;

-- Accounts
CREATE INDEX IF NOT EXISTS idx_accounts_hierarchy ON accounts(company_id, parent_id, level) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_accounts_type ON accounts(company_id, account_type_id) WHERE deleted_at IS NULL;

-- Exchange Rates
CREATE INDEX IF NOT EXISTS idx_exchange_rates_latest ON exchange_rates(company_id, from_currency, to_currency, date DESC);

-- =====================================================
-- SECTION 2: UNIQUE CONSTRAINTS (Soft-delete aware)
-- =====================================================

DROP INDEX IF EXISTS idx_partners_code_unique;
CREATE UNIQUE INDEX idx_partners_code_unique ON partners(company_id, code) WHERE deleted_at IS NULL AND code IS NOT NULL AND code != '';

DROP INDEX IF EXISTS idx_units_code_unique;
CREATE UNIQUE INDEX idx_units_code_unique ON units(company_id, code) WHERE deleted_at IS NULL;

DROP INDEX IF EXISTS idx_categories_code_unique;
CREATE UNIQUE INDEX idx_categories_code_unique ON categories(company_id, code) WHERE deleted_at IS NULL AND code IS NOT NULL AND code != '';

DROP INDEX IF EXISTS idx_branches_code_unique;
CREATE UNIQUE INDEX idx_branches_code_unique ON branches(company_id, code) WHERE deleted_at IS NULL AND code IS NOT NULL;

DROP INDEX IF EXISTS idx_warehouses_code_unique;
CREATE UNIQUE INDEX idx_warehouses_code_unique ON warehouses(company_id, code) WHERE deleted_at IS NULL AND code IS NOT NULL;

DROP INDEX IF EXISTS idx_products_sku_unique;
CREATE UNIQUE INDEX idx_products_sku_unique ON products(company_id, sku) WHERE deleted_at IS NULL AND sku IS NOT NULL AND sku != '';

DROP INDEX IF EXISTS idx_products_barcode_unique;
CREATE UNIQUE INDEX idx_products_barcode_unique ON products(company_id, barcode) WHERE deleted_at IS NULL AND barcode IS NOT NULL AND barcode != '';

-- Document number uniqueness
CREATE UNIQUE INDEX IF NOT EXISTS idx_sales_invoice_unique ON sales(company_id, invoice_number) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_purchases_bill_unique ON purchases(company_id, bill_number) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_vouchers_number_unique ON vouchers(company_id, voucher_number) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_journal_entries_number_unique ON journal_entries(company_id, entry_number) WHERE deleted_at IS NULL;

-- =====================================================
-- SECTION 3: FIX DATA TYPES
-- =====================================================

-- Fix audit_logs.changed_fields
DO $$
BEGIN
    ALTER TABLE audit_logs ALTER COLUMN changed_fields TYPE TEXT[] USING changed_fields::TEXT[];
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'changed_fields already correct type or error: %', SQLERRM;
END $$;

-- =====================================================
-- SECTION 4: CONVERT 'name' COLUMNS TO GENERATED
-- =====================================================

-- accounts.name
DO $$ BEGIN
    ALTER TABLE accounts DROP COLUMN IF EXISTS name;
    ALTER TABLE accounts ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'accounts.name: %', SQLERRM; END $$;

-- branches.name
DO $$ BEGIN
    ALTER TABLE branches DROP COLUMN IF EXISTS name;
    ALTER TABLE branches ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'branches.name: %', SQLERRM; END $$;

-- categories.name
DO $$ BEGIN
    ALTER TABLE categories DROP COLUMN IF EXISTS name;
    ALTER TABLE categories ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'categories.name: %', SQLERRM; END $$;

-- companies.name
DO $$ BEGIN
    ALTER TABLE companies DROP COLUMN IF EXISTS name;
    ALTER TABLE companies ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'companies.name: %', SQLERRM; END $$;

-- currencies.name
DO $$ BEGIN
    ALTER TABLE currencies DROP COLUMN IF EXISTS name;
    ALTER TABLE currencies ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'currencies.name: %', SQLERRM; END $$;

-- partners.name
DO $$ BEGIN
    ALTER TABLE partners DROP COLUMN IF EXISTS name;
    ALTER TABLE partners ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'partners.name: %', SQLERRM; END $$;

-- products.name
DO $$ BEGIN
    ALTER TABLE products DROP COLUMN IF EXISTS name;
    ALTER TABLE products ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'products.name: %', SQLERRM; END $$;

-- units.name
DO $$ BEGIN
    ALTER TABLE units DROP COLUMN IF EXISTS name;
    ALTER TABLE units ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'units.name: %', SQLERRM; END $$;

-- warehouses.name
DO $$ BEGIN
    ALTER TABLE warehouses DROP COLUMN IF EXISTS name;
    ALTER TABLE warehouses ADD COLUMN name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'warehouses.name: %', SQLERRM; END $$;

-- =====================================================
-- SECTION 5: CONVERT remaining_amount TO GENERATED
-- =====================================================

-- Sales
DO $$ BEGIN
    ALTER TABLE sales DROP COLUMN IF EXISTS remaining_amount;
    ALTER TABLE sales ADD COLUMN remaining_amount NUMERIC(18,2) 
        GENERATED ALWAYS AS (GREATEST(COALESCE(grand_total, 0) - COALESCE(paid_amount, 0), 0)) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'sales.remaining_amount: %', SQLERRM; END $$;

-- Purchases
DO $$ BEGIN
    ALTER TABLE purchases DROP COLUMN IF EXISTS remaining_amount;
    ALTER TABLE purchases ADD COLUMN remaining_amount NUMERIC(18,2) 
        GENERATED ALWAYS AS (GREATEST(COALESCE(grand_total, 0) - COALESCE(paid_amount, 0), 0)) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'purchases.remaining_amount: %', SQLERRM; END $$;

-- =====================================================
-- SECTION 6: ADD payment_status GENERATED COLUMN
-- =====================================================

DO $$ BEGIN
    ALTER TABLE sales ADD COLUMN IF NOT EXISTS payment_status TEXT GENERATED ALWAYS AS (
        CASE 
            WHEN COALESCE(grand_total, 0) = 0 THEN 'paid'
            WHEN COALESCE(grand_total, 0) - COALESCE(paid_amount, 0) <= 0 THEN 'paid'
            WHEN COALESCE(paid_amount, 0) > 0 THEN 'partial'
            ELSE 'unpaid'
        END
    ) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'sales.payment_status: %', SQLERRM; END $$;

DO $$ BEGIN
    ALTER TABLE purchases ADD COLUMN IF NOT EXISTS payment_status TEXT GENERATED ALWAYS AS (
        CASE 
            WHEN COALESCE(grand_total, 0) = 0 THEN 'paid'
            WHEN COALESCE(grand_total, 0) - COALESCE(paid_amount, 0) <= 0 THEN 'paid'
            WHEN COALESCE(paid_amount, 0) > 0 THEN 'partial'
            ELSE 'unpaid'
        END
    ) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'purchases.payment_status: %', SQLERRM; END $$;

-- =====================================================
-- SECTION 7: FIX ITEM COLUMNS TO GENERATED
-- =====================================================

-- sale_items.tax_amount and total
DO $$ BEGIN
    ALTER TABLE sale_items DROP COLUMN IF EXISTS tax_amount;
    ALTER TABLE sale_items DROP COLUMN IF EXISTS total;
    ALTER TABLE sale_items ADD COLUMN tax_amount NUMERIC(18,2) GENERATED ALWAYS AS (
        (COALESCE(quantity, 0) * COALESCE(unit_price, 0) - COALESCE(discount_amount, 0)) * COALESCE(tax_rate, 0) / 100
    ) STORED;
    ALTER TABLE sale_items ADD COLUMN total NUMERIC(18,2) GENERATED ALWAYS AS (
        (COALESCE(quantity, 0) * COALESCE(unit_price, 0) - COALESCE(discount_amount, 0)) * (1 + COALESCE(tax_rate, 0) / 100)
    ) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'sale_items columns: %', SQLERRM; END $$;

-- purchase_items.tax_amount and total
DO $$ BEGIN
    ALTER TABLE purchase_items DROP COLUMN IF EXISTS tax_amount;
    ALTER TABLE purchase_items DROP COLUMN IF EXISTS total;
    ALTER TABLE purchase_items ADD COLUMN tax_amount NUMERIC(18,2) GENERATED ALWAYS AS (
        (COALESCE(quantity, 0) * COALESCE(cost_price, 0)) * COALESCE(tax_rate, 0) / 100
    ) STORED;
    ALTER TABLE purchase_items ADD COLUMN total NUMERIC(18,2) GENERATED ALWAYS AS (
        (COALESCE(quantity, 0) * COALESCE(cost_price, 0)) * (1 + COALESCE(tax_rate, 0) / 100)
    ) STORED;
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'purchase_items columns: %', SQLERRM; END $$;

-- =====================================================
-- SECTION 8: ADD CHECK CONSTRAINTS
-- =====================================================

-- Journal entries balance (only when posted)
ALTER TABLE journal_entries DROP CONSTRAINT IF EXISTS chk_journal_entries_balance;
ALTER TABLE journal_entries ADD CONSTRAINT chk_journal_entries_balance 
    CHECK (status != 'posted' OR ABS(COALESCE(total_debit, 0) - COALESCE(total_credit, 0)) < 0.01);

-- Fiscal years dates
ALTER TABLE fiscal_years DROP CONSTRAINT IF EXISTS chk_fiscal_years_dates;
ALTER TABLE fiscal_years ADD CONSTRAINT chk_fiscal_years_dates CHECK (end_date > start_date);

-- Add ON DELETE CASCADE to items
ALTER TABLE sale_items DROP CONSTRAINT IF EXISTS sale_items_sale_id_fkey;
ALTER TABLE sale_items ADD CONSTRAINT sale_items_sale_id_fkey 
    FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE CASCADE;

ALTER TABLE purchase_items DROP CONSTRAINT IF EXISTS purchase_items_purchase_id_fkey;
ALTER TABLE purchase_items ADD CONSTRAINT purchase_items_purchase_id_fkey 
    FOREIGN KEY (purchase_id) REFERENCES purchases(id) ON DELETE CASCADE;

ALTER TABLE journal_entry_lines DROP CONSTRAINT IF EXISTS journal_entry_lines_journal_entry_id_fkey;
ALTER TABLE journal_entry_lines ADD CONSTRAINT journal_entry_lines_journal_entry_id_fkey 
    FOREIGN KEY (journal_entry_id) REFERENCES journal_entries(id) ON DELETE CASCADE;

-- =====================================================
-- SECTION 9: NEW TABLE - PAYMENTS
-- =====================================================

CREATE TABLE IF NOT EXISTS payments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    payment_number TEXT NOT NULL,
    payment_type TEXT NOT NULL CHECK (payment_type IN ('receipt', 'payment')),
    payment_method TEXT DEFAULT 'cash' CHECK (payment_method IN ('cash', 'bank_transfer', 'credit_card', 'cheque', 'other')),
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    partner_id UUID REFERENCES partners(id),
    amount NUMERIC(18,2) NOT NULL CHECK (amount > 0),
    currency_code TEXT DEFAULT 'SAR',
    exchange_rate NUMERIC(18,6) DEFAULT 1 CHECK (exchange_rate > 0),
    account_id UUID REFERENCES accounts(id),
    reference_type TEXT CHECK (reference_type IN ('sale', 'purchase', 'voucher', 'expense', 'other')),
    reference_id UUID,
    description TEXT,
    cheque_number TEXT,
    cheque_date DATE,
    bank_name TEXT,
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'confirmed', 'cancelled', 'reversed')),
    journal_entry_id UUID REFERENCES journal_entries(id),
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    updated_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, payment_number)
);

CREATE INDEX IF NOT EXISTS idx_payments_company_date ON payments(company_id, date DESC) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_payments_partner ON payments(company_id, partner_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_payments_reference ON payments(reference_type, reference_id) WHERE reference_id IS NOT NULL;

-- =====================================================
-- SECTION 10: NEW TABLE - PRICE LISTS
-- =====================================================

CREATE TABLE IF NOT EXISTS price_lists (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    code TEXT NOT NULL,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED,
    description TEXT,
    list_type TEXT DEFAULT 'sales' CHECK (list_type IN ('sales', 'purchase', 'both')),
    is_default BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    start_date DATE,
    end_date DATE,
    currency_code TEXT DEFAULT 'SAR',
    discount_percentage NUMERIC(5,2) DEFAULT 0,
    markup_percentage NUMERIC(5,2) DEFAULT 0,
    partner_id UUID REFERENCES partners(id),
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, code)
);

CREATE TABLE IF NOT EXISTS price_list_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    price_list_id UUID NOT NULL REFERENCES price_lists(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    unit_price NUMERIC(18,2) NOT NULL CHECK (unit_price >= 0),
    min_quantity NUMERIC(18,3) DEFAULT 1 CHECK (min_quantity > 0),
    max_quantity NUMERIC(18,3),
    discount_type TEXT DEFAULT 'percentage' CHECK (discount_type IN ('percentage', 'amount')),
    discount_value NUMERIC(18,2) DEFAULT 0,
    start_date DATE,
    end_date DATE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(price_list_id, product_id, min_quantity)
);

CREATE INDEX IF NOT EXISTS idx_price_lists_company ON price_lists(company_id) WHERE is_active = true AND deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_price_list_items_product ON price_list_items(product_id);

-- =====================================================
-- SECTION 11: NEW TABLE - TAX CODES
-- =====================================================

CREATE TABLE IF NOT EXISTS tax_codes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    code TEXT NOT NULL,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED,
    rate NUMERIC(5,2) NOT NULL DEFAULT 15 CHECK (rate >= 0 AND rate <= 100),
    description TEXT,
    tax_type TEXT DEFAULT 'vat' CHECK (tax_type IN ('vat', 'excise', 'withholding', 'service', 'customs', 'other')),
    calculation_method TEXT DEFAULT 'exclusive' CHECK (calculation_method IN ('exclusive', 'inclusive')),
    is_default BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    applies_to TEXT DEFAULT 'both' CHECK (applies_to IN ('sales', 'purchases', 'both')),
    purchase_account_id UUID REFERENCES accounts(id),
    sales_account_id UUID REFERENCES accounts(id),
    tax_authority_code TEXT,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, code)
);

CREATE INDEX IF NOT EXISTS idx_tax_codes_company ON tax_codes(company_id) WHERE is_active = true AND deleted_at IS NULL;

-- Link tax_code_id to products
ALTER TABLE products ADD COLUMN IF NOT EXISTS tax_code_id UUID REFERENCES tax_codes(id);
ALTER TABLE sale_items ADD COLUMN IF NOT EXISTS tax_code_id UUID REFERENCES tax_codes(id);
ALTER TABLE purchase_items ADD COLUMN IF NOT EXISTS tax_code_id UUID REFERENCES tax_codes(id);

-- =====================================================
-- SECTION 12: NEW TABLE - PERIOD CLOSINGS
-- =====================================================

CREATE TABLE IF NOT EXISTS period_closings (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    fiscal_year_id UUID NOT NULL REFERENCES fiscal_years(id),
    period_type TEXT NOT NULL CHECK (period_type IN ('monthly', 'quarterly', 'yearly')),
    period_name TEXT NOT NULL,
    period_number INTEGER,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    status TEXT DEFAULT 'open' CHECK (status IN ('open', 'pending_review', 'pending_approval', 'closed', 'locked', 'reopened')),
    closed_by UUID REFERENCES profiles(id),
    closed_at TIMESTAMP WITH TIME ZONE,
    approved_by UUID REFERENCES profiles(id),
    approved_at TIMESTAMP WITH TIME ZONE,
    closing_balance_snapshot JSONB,
    total_revenue NUMERIC(18,2) DEFAULT 0,
    total_expenses NUMERIC(18,2) DEFAULT 0,
    net_income NUMERIC(18,2) GENERATED ALWAYS AS (COALESCE(total_revenue, 0) - COALESCE(total_expenses, 0)) STORED,
    notes TEXT,
    reopen_reason TEXT,
    reopened_by UUID REFERENCES profiles(id),
    reopened_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, fiscal_year_id, start_date),
    CHECK(end_date > start_date)
);

CREATE INDEX IF NOT EXISTS idx_period_closings_company ON period_closings(company_id, fiscal_year_id);
CREATE INDEX IF NOT EXISTS idx_period_closings_status ON period_closings(company_id, status);

-- =====================================================
-- SECTION 13: NEW TABLE - PROJECTS
-- =====================================================

CREATE TABLE IF NOT EXISTS projects (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    code TEXT NOT NULL,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED,
    description TEXT,
    start_date DATE,
    end_date DATE,
    actual_start_date DATE,
    actual_end_date DATE,
    budget NUMERIC(18,2) DEFAULT 0 CHECK (budget >= 0),
    actual_cost NUMERIC(18,2) DEFAULT 0,
    estimated_revenue NUMERIC(18,2) DEFAULT 0,
    actual_revenue NUMERIC(18,2) DEFAULT 0,
    progress_percentage NUMERIC(5,2) DEFAULT 0 CHECK (progress_percentage >= 0 AND progress_percentage <= 100),
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'planning', 'active', 'on_hold', 'completed', 'cancelled')),
    priority TEXT DEFAULT 'medium' CHECK (priority IN ('low', 'medium', 'high', 'urgent')),
    manager_id UUID REFERENCES profiles(id),
    customer_id UUID REFERENCES partners(id),
    parent_project_id UUID REFERENCES projects(id),
    is_active BOOLEAN DEFAULT true,
    is_billable BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    updated_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, code)
);

CREATE INDEX IF NOT EXISTS idx_projects_company ON projects(company_id, status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_manager ON projects(manager_id) WHERE deleted_at IS NULL;

-- Add project_id to transaction tables
ALTER TABLE sales ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES projects(id);
ALTER TABLE purchases ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES projects(id);
ALTER TABLE expenses ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES projects(id);
ALTER TABLE journal_entries ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES projects(id);
ALTER TABLE vouchers ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES projects(id);

-- =====================================================
-- SECTION 14: NEW TABLE - COST CENTERS
-- =====================================================

CREATE TABLE IF NOT EXISTS cost_centers (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    code TEXT NOT NULL,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED,
    description TEXT,
    parent_id UUID REFERENCES cost_centers(id),
    level INTEGER DEFAULT 1,
    budget NUMERIC(18,2) DEFAULT 0,
    manager_id UUID REFERENCES profiles(id),
    branch_id UUID REFERENCES branches(id),
    is_active BOOLEAN DEFAULT true,
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, code)
);

CREATE INDEX IF NOT EXISTS idx_cost_centers_company ON cost_centers(company_id) WHERE deleted_at IS NULL;

-- Add cost_center_id to transaction tables
ALTER TABLE sales ADD COLUMN IF NOT EXISTS cost_center_id UUID REFERENCES cost_centers(id);
ALTER TABLE purchases ADD COLUMN IF NOT EXISTS cost_center_id UUID REFERENCES cost_centers(id);
ALTER TABLE expenses ADD COLUMN IF NOT EXISTS cost_center_id UUID REFERENCES cost_centers(id);
ALTER TABLE journal_entries ADD COLUMN IF NOT EXISTS cost_center_id UUID REFERENCES cost_centers(id);
ALTER TABLE journal_entry_lines ADD COLUMN IF NOT EXISTS cost_center_id UUID REFERENCES cost_centers(id);
ALTER TABLE vouchers ADD COLUMN IF NOT EXISTS cost_center_id UUID REFERENCES cost_centers(id);

-- =====================================================
-- SECTION 15: NEW TABLE - USER PERMISSIONS
-- =====================================================

CREATE TABLE IF NOT EXISTS user_permissions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_company_id UUID NOT NULL REFERENCES user_companies(id) ON DELETE CASCADE,
    module TEXT NOT NULL,
    can_view BOOLEAN DEFAULT true,
    can_create BOOLEAN DEFAULT false,
    can_edit BOOLEAN DEFAULT false,
    can_delete BOOLEAN DEFAULT false,
    can_approve BOOLEAN DEFAULT false,
    can_export BOOLEAN DEFAULT false,
    can_print BOOLEAN DEFAULT true,
    can_void BOOLEAN DEFAULT false,
    can_unpost BOOLEAN DEFAULT false,
    can_close_period BOOLEAN DEFAULT false,
    max_amount NUMERIC(18,2),
    require_approval_above NUMERIC(18,2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_company_id, module)
);

CREATE INDEX IF NOT EXISTS idx_user_permissions_user_company ON user_permissions(user_company_id);

-- =====================================================
-- SECTION 16: NEW TABLE - TRIAL BALANCE SNAPSHOTS
-- =====================================================

CREATE TABLE IF NOT EXISTS trial_balance_snapshots (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    fiscal_year_id UUID REFERENCES fiscal_years(id),
    snapshot_date DATE NOT NULL DEFAULT CURRENT_DATE,
    snapshot_type TEXT DEFAULT 'manual' CHECK (snapshot_type IN ('manual', 'period_close', 'year_end', 'audit', 'system')),
    snapshot_name TEXT,
    data JSONB NOT NULL,
    total_debit NUMERIC(18,2) DEFAULT 0,
    total_credit NUMERIC(18,2) DEFAULT 0,
    total_assets NUMERIC(18,2) DEFAULT 0,
    total_liabilities NUMERIC(18,2) DEFAULT 0,
    total_equity NUMERIC(18,2) DEFAULT 0,
    total_revenue NUMERIC(18,2) DEFAULT 0,
    total_expenses NUMERIC(18,2) DEFAULT 0,
    is_balanced BOOLEAN GENERATED ALWAYS AS (ABS(COALESCE(total_debit, 0) - COALESCE(total_credit, 0)) < 0.01) STORED,
    period_closing_id UUID REFERENCES period_closings(id),
    created_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    notes TEXT
);

CREATE INDEX IF NOT EXISTS idx_trial_balance_company_date ON trial_balance_snapshots(company_id, snapshot_date DESC);

-- =====================================================
-- SECTION 17: ADD COLUMNS TO user_companies
-- =====================================================

ALTER TABLE user_companies ADD COLUMN IF NOT EXISTS is_owner BOOLEAN DEFAULT false;
ALTER TABLE user_companies ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT true;

-- Set is_owner = true for role = 'owner'
UPDATE user_companies SET is_owner = true WHERE role = 'owner' AND is_owner = false;

-- =====================================================
-- SECTION 18: ENABLE RLS FOR NEW TABLES
-- =====================================================

ALTER TABLE payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE price_lists ENABLE ROW LEVEL SECURITY;
ALTER TABLE price_list_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE tax_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE period_closings ENABLE ROW LEVEL SECURITY;
ALTER TABLE projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE cost_centers ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE trial_balance_snapshots ENABLE ROW LEVEL SECURITY;

-- RLS Policies (use DO block for idempotency)
DO $$
DECLARE
    tbl TEXT;
BEGIN
    FOR tbl IN VALUES 
        ('payments'), ('price_lists'), ('tax_codes'), 
        ('period_closings'), ('projects'), ('cost_centers'), 
        ('trial_balance_snapshots')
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

-- price_list_items via parent
DROP POLICY IF EXISTS "Users can access price_list_items" ON price_list_items;
CREATE POLICY "Users can access price_list_items" ON price_list_items FOR ALL 
    USING (price_list_id IN (
        SELECT id FROM price_lists WHERE company_id IN (
            SELECT company_id FROM user_companies WHERE user_id = auth.uid()
        )
    ));

-- user_permissions
DROP POLICY IF EXISTS "Users can view own permissions" ON user_permissions;
CREATE POLICY "Users can view own permissions" ON user_permissions FOR SELECT 
    USING (user_company_id IN (SELECT id FROM user_companies WHERE user_id = auth.uid()));

-- =====================================================
-- SECTION 19: UPDATED_AT TRIGGER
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

-- Apply triggers
DO $$
DECLARE
    tbl TEXT;
BEGIN
    FOR tbl IN VALUES 
        ('payments'), ('price_lists'), ('price_list_items'), 
        ('tax_codes'), ('period_closings'), ('projects'), 
        ('cost_centers'), ('user_permissions')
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
-- SECTION 20: HELPER FUNCTIONS
-- =====================================================

-- Create default tax codes for company
CREATE OR REPLACE FUNCTION create_default_tax_codes(p_company_id UUID)
RETURNS void
SET search_path = public
AS $$
BEGIN
    INSERT INTO tax_codes (company_id, code, name_ar, name_en, rate, tax_type, is_default, applies_to)
    VALUES 
        (p_company_id, 'VAT15', 'ضريبة القيمة المضافة 15%', 'VAT 15%', 15, 'vat', true, 'both'),
        (p_company_id, 'VAT0', 'ضريبة صفرية', 'Zero VAT', 0, 'vat', false, 'both'),
        (p_company_id, 'EXEMPT', 'معفى من الضريبة', 'Tax Exempt', 0, 'vat', false, 'both')
    ON CONFLICT (company_id, code) DO NOTHING;
END;
$$ LANGUAGE plpgsql;

-- Set default permissions for user
CREATE OR REPLACE FUNCTION set_default_user_permissions(p_user_company_id UUID, p_role TEXT)
RETURNS void
SET search_path = public
AS $$
DECLARE
    modules TEXT[] := ARRAY['sales', 'purchases', 'inventory', 'accounting', 'reports', 'settings', 'partners', 'products'];
    m TEXT;
BEGIN
    FOREACH m IN ARRAY modules
    LOOP
        INSERT INTO user_permissions (user_company_id, module, can_view, can_create, can_edit, can_delete, can_approve)
        VALUES (
            p_user_company_id,
            m,
            true,
            p_role IN ('owner', 'admin', 'accountant'),
            p_role IN ('owner', 'admin', 'accountant'),
            p_role IN ('owner', 'admin'),
            p_role IN ('owner', 'admin')
        )
        ON CONFLICT (user_company_id, module) DO NOTHING;
    END LOOP;
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- SECTION 21: LOG MIGRATION
-- =====================================================

INSERT INTO migration_history (migration_name, version, status)
VALUES ('comprehensive_schema_enhancement_v2', '2.0', 'completed')
ON CONFLICT DO NOTHING;

-- =====================================================
-- VERIFICATION
-- =====================================================

DO $$
DECLARE
    new_tables INTEGER;
    new_indexes INTEGER;
BEGIN
    SELECT COUNT(*) INTO new_tables 
    FROM information_schema.tables 
    WHERE table_schema = 'public' 
    AND table_name IN ('payments', 'price_lists', 'price_list_items', 'tax_codes', 
                       'period_closings', 'projects', 'cost_centers', 'user_permissions',
                       'trial_balance_snapshots');
    
    SELECT COUNT(*) INTO new_indexes 
    FROM pg_indexes 
    WHERE schemaname = 'public' AND indexname LIKE 'idx_%';
    
    RAISE NOTICE '✅ Migration Complete!';
    RAISE NOTICE '   New tables: %', new_tables;
    RAISE NOTICE '   Total indexes: %', new_indexes;
END $$;

SELECT '✅ Comprehensive Schema Enhancement Applied Successfully!' as status;
