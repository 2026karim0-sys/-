-- =============================================================================
-- Rebuild Schema: 2026-01-23
-- Description: Complete rebuild of the database schema to match Frontend Types 1:1
-- =============================================================================

-- 1. Clean Slate (Drop existing objects)
DROP TABLE IF EXISTS public.journal_entry_lines CASCADE;
DROP TABLE IF EXISTS public.journal_entries CASCADE;
DROP TABLE IF EXISTS public.accounts CASCADE;
DROP TABLE IF EXISTS public.account_types CASCADE;
DROP TABLE IF EXISTS public.fiscal_years CASCADE;
DROP TABLE IF EXISTS public.tax_codes CASCADE;
DROP TABLE IF EXISTS public.product_stock CASCADE;
DROP TABLE IF EXISTS public.stock_movements CASCADE;
DROP TABLE IF EXISTS public.products CASCADE;
DROP TABLE IF EXISTS public.warehouses CASCADE;
DROP TABLE IF EXISTS public.categories CASCADE;
DROP TABLE IF EXISTS public.user_companies CASCADE;
DROP TABLE IF EXISTS public.profiles CASCADE;
DROP TABLE IF EXISTS public.companies CASCADE;
DROP TABLE IF EXISTS public.currencies CASCADE;
DROP TABLE IF EXISTS public.exchange_rates CASCADE;

-- 2. Enable Extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 3. Core Tables

-- Companies (الشركات)
CREATE TABLE public.companies (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    name TEXT NOT NULL,
    tax_number TEXT,
    base_currency_code TEXT NOT NULL DEFAULT 'SAR',
    settings JSONB DEFAULT '{}',
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Profiles (المستخدمين)
CREATE TABLE public.profiles (
    id UUID REFERENCES auth.users(id) PRIMARY KEY,
    email TEXT,
    full_name TEXT,
    avatar_url TEXT,
    role TEXT DEFAULT 'user',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- User Companies (Relation)
CREATE TABLE public.user_companies (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    role TEXT DEFAULT 'staff',
    is_owner BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    joined_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    UNIQUE(user_id, company_id)
);

-- Currencies (العملات)
CREATE TABLE public.currencies (
    code TEXT PRIMARY KEY,
    name_ar TEXT NOT NULL,
    name_en TEXT NOT NULL,
    symbol TEXT NOT NULL,
    decimal_places INTEGER DEFAULT 2,
    is_active BOOLEAN DEFAULT true,
    is_default BOOLEAN DEFAULT false,
    position TEXT DEFAULT 'after', -- 'before' or 'after'
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Exchange Rates (أسعار الصرف)
CREATE TABLE public.exchange_rates (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    from_currency TEXT REFERENCES public.currencies(code) NOT NULL,
    to_currency TEXT REFERENCES public.currencies(code) NOT NULL,
    rate DECIMAL(20, 10) NOT NULL,
    date DATE NOT NULL,
    note TEXT,
    created_by UUID REFERENCES public.profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 4. Accounting Tables

-- Fiscal Years (السنوات المالية)
CREATE TABLE public.fiscal_years (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    name TEXT NOT NULL, -- e.g., "2024"
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    is_active BOOLEAN DEFAULT true,
    is_closed BOOLEAN DEFAULT false,
    closed_at TIMESTAMP WITH TIME ZONE,
    closed_by UUID REFERENCES public.profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Account Types (أنواع الحسابات - Static Lookup)
CREATE TABLE public.account_types (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    code TEXT NOT NULL UNIQUE, -- asset, liability, equity, revenue, expense
    name_ar TEXT NOT NULL,
    name_en TEXT NOT NULL,
    normal_balance TEXT NOT NULL, -- debit, credit
    report_type TEXT NOT NULL, -- balance_sheet, income_statement
    display_order INTEGER DEFAULT 0
);

-- Accounts (دليل الحسابات)
CREATE TABLE public.accounts (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    code TEXT NOT NULL,
    name TEXT NOT NULL,
    account_type_id UUID REFERENCES public.account_types(id) NOT NULL,
    parent_id UUID REFERENCES public.accounts(id),
    level INTEGER DEFAULT 1,
    is_header BOOLEAN DEFAULT false,
    allow_transactions BOOLEAN DEFAULT true,
    normal_balance TEXT NOT NULL, -- Copied from type for easier query
    opening_balance DECIMAL(20, 2) DEFAULT 0,
    current_balance DECIMAL(20, 2) DEFAULT 0,
    currency TEXT REFERENCES public.currencies(code) DEFAULT 'SAR',
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    UNIQUE(company_id, code)
);

-- Journal Entries (قيود اليومية)
CREATE TABLE public.journal_entries (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    fiscal_year_id UUID REFERENCES public.fiscal_years(id),
    entry_number TEXT NOT NULL,
    entry_date DATE NOT NULL,
    description TEXT,
    reference_type TEXT, -- sale, purchase, manual, etc.
    reference_id UUID,
    reference_number TEXT,
    total_debit DECIMAL(20, 2) DEFAULT 0,
    total_credit DECIMAL(20, 2) DEFAULT 0,
    status TEXT DEFAULT 'posted', -- draft, posted, reversed
    posted_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()),
    posted_by UUID REFERENCES public.profiles(id),
    is_reversal BOOLEAN DEFAULT false,
    reversed_entry_id UUID REFERENCES public.journal_entries(id),
    created_by UUID REFERENCES public.profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Journal Entry Lines (أطراف القيد)
CREATE TABLE public.journal_entry_lines (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    journal_entry_id UUID REFERENCES public.journal_entries(id) ON DELETE CASCADE NOT NULL,
    account_id UUID REFERENCES public.accounts(id) NOT NULL,
    line_number INTEGER NOT NULL,
    description TEXT,
    debit_amount DECIMAL(20, 2) DEFAULT 0,
    credit_amount DECIMAL(20, 2) DEFAULT 0,
    currency TEXT REFERENCES public.currencies(code) DEFAULT 'SAR',
    exchange_rate DECIMAL(20, 10) DEFAULT 1,
    -- Base currency amounts (calculated)
    debit_amount_base DECIMAL(20, 2) GENERATED ALWAYS AS (debit_amount * exchange_rate) STORED,
    credit_amount_base DECIMAL(20, 2) GENERATED ALWAYS AS (credit_amount * exchange_rate) STORED,
    party_type TEXT,
    party_id UUID,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 5. Inventory Tables

-- Categories (التصنيفات)
CREATE TABLE public.categories (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    name TEXT NOT NULL,
    description TEXT,
    parent_id UUID REFERENCES public.categories(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Warehouses (المستودعات)
CREATE TABLE public.warehouses (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    name TEXT NOT NULL,
    location TEXT,
    manager TEXT,
    contact_number TEXT,
    capacity INTEGER,
    status TEXT DEFAULT 'active', -- active, full, maintenance
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Products (المنتجات)
CREATE TABLE public.products (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    category_id UUID REFERENCES public.categories(id),
    
    -- Basic Info
    name TEXT NOT NULL,
    name_en TEXT,
    description TEXT,
    barcode TEXT,
    sku TEXT,
    
    -- Pricing & Cost
    cost_price DECIMAL(20, 2) DEFAULT 0,
    sale_price DECIMAL(20, 2) DEFAULT 0,
    min_sale_price DECIMAL(20, 2) DEFAULT 0,
    tax_rate DECIMAL(5, 2) DEFAULT 0,
    
    -- Inventory Settings
    check_stock BOOLEAN DEFAULT true,
    min_quantity Integer DEFAULT 0,
    reorder_point Integer DEFAULT 0,
    
    -- Media
    image_url TEXT,
    
    -- Status
    is_active BOOLEAN DEFAULT true,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Product Stock (الرصيد المخزني)
CREATE TABLE public.product_stock (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    product_id UUID REFERENCES public.products(id) ON DELETE CASCADE NOT NULL,
    warehouse_id UUID REFERENCES public.warehouses(id) ON DELETE CASCADE NOT NULL,
    quantity DECIMAL(20, 2) DEFAULT 0,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    UNIQUE(product_id, warehouse_id)
);

-- Stock Movements (حركة المخزون)
CREATE TABLE public.stock_movements (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    product_id UUID REFERENCES public.products(id) NOT NULL,
    warehouse_id UUID REFERENCES public.warehouses(id) NOT NULL,
    
    movement_type TEXT NOT NULL, -- in, out, transfer, adjustment
    quantity DECIMAL(20, 2) NOT NULL,
    cost_price DECIMAL(20, 2),
    
    reference_type TEXT, -- invoice, purchase, adjustment
    reference_id UUID,
    
    notes TEXT,
    created_by UUID REFERENCES public.profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 6. RLS Policies & Security
-- =============================================================================

-- Enable RLS on all tables
ALTER TABLE public.companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.account_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fiscal_years ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.journal_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.journal_entry_lines ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.warehouses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_stock ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_movements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.currencies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.exchange_rates ENABLE ROW LEVEL SECURITY;

-- Helper Function: Get companies user has access to
CREATE OR REPLACE FUNCTION get_user_company_ids()
RETURNS SETOF UUID AS $$
BEGIN
  RETURN QUERY
  SELECT company_id 
  FROM public.user_companies 
  WHERE user_id = auth.uid() 
  AND is_active = true;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =============================================================================
-- Core Policies
-- =============================================================================

-- Profiles: View own profile, Update own profile
CREATE POLICY "Profiles_View_Own" ON public.profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Profiles_Update_Own" ON public.profiles FOR UPDATE USING (auth.uid() = id);

-- Companies: View companies I am a member of
CREATE POLICY "Companies_Select_Member" ON public.companies 
FOR SELECT USING (id IN (SELECT get_user_company_ids()));

-- User Companies: View my own memberships
CREATE POLICY "UserCompanies_View_Own" ON public.user_companies 
FOR SELECT USING (user_id = auth.uid());

-- Currencies: Public read for authenticated, system admin write only
CREATE POLICY "Currencies_View_All" ON public.currencies FOR SELECT TO authenticated USING (true);

-- Account Types: Public read for authenticated
CREATE POLICY "AccountTypes_View_All" ON public.account_types FOR SELECT TO authenticated USING (true);


-- =============================================================================
-- Data Policies (Multi-tenant)
-- Applied to: accounts, journal_entries, products, etc.
-- =============================================================================

-- Accounts
CREATE POLICY "Accounts_View_Member" ON public.accounts 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "Accounts_Modify_Member" ON public.accounts 
FOR ALL USING (company_id IN (SELECT get_user_company_ids()));

-- Fiscal Years
CREATE POLICY "FiscalYears_View_Member" ON public.fiscal_years 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "FiscalYears_Modify_Member" ON public.fiscal_years 
FOR ALL USING (company_id IN (SELECT get_user_company_ids()));

-- Journal Entries
CREATE POLICY "JournalEntries_View_Member" ON public.journal_entries 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "JournalEntries_Insert_Member" ON public.journal_entries 
FOR INSERT WITH CHECK (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "JournalEntries_Update_Member" ON public.journal_entries 
FOR UPDATE USING (company_id IN (SELECT get_user_company_ids()));

-- Journal Entry Lines (Child table - usually inherits via join, but needs explicit check)
-- Access if the parent entry's company is accessible
CREATE POLICY "JELines_View_Member" ON public.journal_entry_lines
FOR SELECT USING (
    EXISTS (
        SELECT 1 FROM public.journal_entries je 
        WHERE je.id = journal_entry_lines.journal_entry_id 
        AND je.company_id IN (SELECT get_user_company_ids())
    )
);

CREATE POLICY "JELines_Modify_Member" ON public.journal_entry_lines
FOR ALL USING (
    EXISTS (
        SELECT 1 FROM public.journal_entries je 
        WHERE je.id = journal_entry_lines.journal_entry_id 
        AND je.company_id IN (SELECT get_user_company_ids())
    )
);

-- Products & Inventory
CREATE POLICY "Products_View_Member" ON public.products 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "Products_Modify_Member" ON public.products 
FOR ALL USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "Warehouses_View_Member" ON public.warehouses 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "Warehouses_Modify_Member" ON public.warehouses 
FOR ALL USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "Categories_View_Member" ON public.categories 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "Categories_Modify_Member" ON public.categories 
FOR ALL USING (company_id IN (SELECT get_user_company_ids()));

-- Product Stock (Child of Product & Warehouse)
CREATE POLICY "ProductStock_View_Member" ON public.product_stock
FOR SELECT USING (
    EXISTS (
        SELECT 1 FROM public.products p 
        WHERE p.id = product_stock.product_id 
        AND p.company_id IN (SELECT get_user_company_ids())
    )
);

CREATE POLICY "ProductStock_Modify_Member" ON public.product_stock
FOR ALL USING (
    EXISTS (
        SELECT 1 FROM public.products p 
        WHERE p.id = product_stock.product_id 
        AND p.company_id IN (SELECT get_user_company_ids())
    )
);

-- Stock Movements
CREATE POLICY "StockMovements_View_Member" ON public.stock_movements 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "StockMovements_Insert_Member" ON public.stock_movements 
FOR INSERT WITH CHECK (company_id IN (SELECT get_user_company_ids()));

-- Exchange Rates
CREATE POLICY "ExchangeRates_View_Member" ON public.exchange_rates 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "ExchangeRates_Modify_Member" ON public.exchange_rates 
FOR ALL USING (company_id IN (SELECT get_user_company_ids()));

-- Insert default Account Types
INSERT INTO public.account_types (code, name_ar, name_en, normal_balance, report_type) VALUES
('asset', 'أصول', 'Assets', 'debit', 'balance_sheet'),
('liability', 'خصوم', 'Liabilities', 'credit', 'balance_sheet'),
('equity', 'حقوق ملكية', 'Equity', 'credit', 'balance_sheet'),
('revenue', 'إيرادات', 'Revenue', 'credit', 'income_statement'),
('expense', 'مصروفات', 'Expenses', 'debit', 'income_statement');

-- Insert default Currencies
INSERT INTO public.currencies (code, name_ar, name_en, symbol, is_default) VALUES
('SAR', 'ريال سعودي', 'Saudi Riyal', 'ر.س', true),
('USD', 'دولار أمريكي', 'US Dollar', '$', false),
('EUR', 'يورو', 'Euro', '€', false);

