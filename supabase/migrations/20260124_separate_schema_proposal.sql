-- =============================================================================
-- Enhanced Schema: Sales, Purchases, Vouchers & Core Improvements
-- Description:
-- 1. Adds "units" table for UOM management.
-- 2. Adds structured address fields to companies/partners (critical for ZATCA/E-Invoicing).
-- 3. Uses DECIMAL(20, 4) for high-precision arithmetic.
-- 4. Implements separate tables for Sales/Purchases for better scalability.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Core Lookups & Improvements
-- -----------------------------------------------------------------------------

-- Ensure strictly required base tables exist first

-- Profiles (Auth extension usually handles users, but public.profiles is standard)
CREATE TABLE IF NOT EXISTS public.profiles (
  id uuid NOT NULL PRIMARY KEY REFERENCES auth.users(id),
  email text,
  full_name text,
  avatar_url text,
  role text DEFAULT 'user',
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Currencies
CREATE TABLE IF NOT EXISTS public.currencies (
  code text NOT NULL PRIMARY KEY,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  symbol text NOT NULL,
  decimal_places integer DEFAULT 2,
  is_active boolean DEFAULT true,
  is_default boolean DEFAULT false,
  position text DEFAULT 'after',
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Companies
CREATE TABLE IF NOT EXISTS public.companies (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  name text NOT NULL,
  tax_number text,
  base_currency_code text NOT NULL DEFAULT 'SAR',
  settings jsonb DEFAULT '{}'::jsonb,
  is_active boolean DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now()),
  street_name text,
  building_number text,
  district_name text,
  city text,
  postal_code text,
  country_code text DEFAULT 'SA'
);

-- Partners (Customers/Suppliers)
CREATE TABLE IF NOT EXISTS public.partners (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  company_id uuid NOT NULL REFERENCES public.companies(id),
  type text NOT NULL CHECK (type IN ('supplier', 'customer')),
  name text NOT NULL,
  phone text,
  email text,
  address text,
  tax_number text,
  commercial_register text,
  current_balance numeric DEFAULT 0,
  credit_limit numeric DEFAULT 0,
  is_active boolean DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now()),
  contact_person text,
  website text,
  notes text,
  street_name text,
  building_number text,
  district_name text,
  city text,
  postal_code text,
  country_code text DEFAULT 'SA'
);

-- Warehouses
CREATE TABLE IF NOT EXISTS public.warehouses (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  company_id uuid NOT NULL REFERENCES public.companies(id),
  name text NOT NULL,
  location text,
  manager text,
  contact_number text,
  capacity integer,
  status text DEFAULT 'active',
  is_main boolean DEFAULT false,
  is_active boolean DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Branches (Optional: for multi-branch setups)
CREATE TABLE IF NOT EXISTS public.branches (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  company_id uuid NOT NULL REFERENCES public.companies(id),
  name text NOT NULL,
  address text,
  phone text,
  is_main boolean DEFAULT false,
  is_active boolean DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);

-- User Companies (Permissions & Roles) - CRITICAL for RLS
CREATE TABLE IF NOT EXISTS public.user_companies (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES public.profiles(id),
  company_id uuid NOT NULL REFERENCES public.companies(id),
  role text DEFAULT 'staff',
  is_owner boolean DEFAULT false,
  is_active boolean DEFAULT true,
  joined_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Categories
CREATE TABLE IF NOT EXISTS public.categories (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  company_id uuid NOT NULL REFERENCES public.companies(id),
  name text NOT NULL,
  description text,
  parent_id uuid REFERENCES public.categories(id),
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now()),
  is_active boolean DEFAULT true
);

-- Products
CREATE TABLE IF NOT EXISTS public.products (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  company_id uuid NOT NULL REFERENCES public.companies(id),
  category_id uuid REFERENCES public.categories(id),
  name text NOT NULL,
  name_en text,
  description text,
  barcode text,
  sku text,
  cost_price numeric DEFAULT 0,
  sale_price numeric DEFAULT 0,
  min_sale_price numeric DEFAULT 0,
  tax_rate numeric DEFAULT 0,
  check_stock boolean DEFAULT true,
  min_quantity integer DEFAULT 0,
  reorder_point integer DEFAULT 0,
  image_url text,
  is_active boolean DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now()),
  size text,
  specifications text,
  manufacturer text,
  item_number text,
  images jsonb DEFAULT '[]'::jsonb
);

-- Manufacturers
CREATE TABLE IF NOT EXISTS public.manufacturers (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  company_id uuid NOT NULL REFERENCES public.companies(id),
  name text NOT NULL,
  name_en text,
  logo_url text,
  website text,
  country text,
  notes text,
  is_active boolean DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Product Stock (Real-time Inventory)
CREATE TABLE IF NOT EXISTS public.product_stock (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  product_id uuid NOT NULL REFERENCES public.products(id),
  warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
  quantity numeric DEFAULT 0,
  updated_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Stock Movements (History)
CREATE TABLE IF NOT EXISTS public.stock_movements (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  company_id uuid NOT NULL REFERENCES public.companies(id),
  product_id uuid NOT NULL REFERENCES public.products(id),
  warehouse_id uuid NOT NULL REFERENCES public.warehouses(id),
  movement_type text NOT NULL, -- 'in', 'out', 'transfer', 'adjustment'
  quantity numeric NOT NULL,
  cost_price numeric,
  reference_type text, -- 'sales', 'purchases'
  reference_id uuid,
  notes text,
  created_by uuid REFERENCES public.profiles(id),
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Account Types
CREATE TABLE IF NOT EXISTS public.account_types (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  code text NOT NULL UNIQUE,
  name_ar text NOT NULL,
  name_en text NOT NULL,
  normal_balance text NOT NULL,
  report_type text NOT NULL,
  display_order integer DEFAULT 0
);

-- Accounts
CREATE TABLE IF NOT EXISTS public.accounts (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  company_id uuid NOT NULL REFERENCES public.companies(id),
  code text NOT NULL,
  name text NOT NULL,
  account_type_id uuid NOT NULL REFERENCES public.account_types(id),
  parent_id uuid REFERENCES public.accounts(id),
  level integer DEFAULT 1,
  is_header boolean DEFAULT false,
  allow_transactions boolean DEFAULT true,
  normal_balance text NOT NULL,
  opening_balance numeric DEFAULT 0,
  current_balance numeric DEFAULT 0,
  currency text DEFAULT 'SAR' REFERENCES public.currencies(code),
  is_active boolean DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Fiscal Years
CREATE TABLE IF NOT EXISTS public.fiscal_years (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  company_id uuid NOT NULL REFERENCES public.companies(id),
  name text NOT NULL,
  start_date date NOT NULL,
  end_date date NOT NULL,
  is_active boolean DEFAULT true,
  is_closed boolean DEFAULT false,
  closed_at timestamp with time zone,
  closed_by uuid REFERENCES public.profiles(id),
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Journal Entries (General Ledger)
CREATE TABLE IF NOT EXISTS public.journal_entries (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  company_id uuid NOT NULL REFERENCES public.companies(id),
  fiscal_year_id uuid REFERENCES public.fiscal_years(id),
  entry_number text NOT NULL,
  entry_date date NOT NULL,
  description text,
  reference_type text,
  reference_id uuid,
  reference_number text,
  total_debit numeric DEFAULT 0,
  total_credit numeric DEFAULT 0,
  status text DEFAULT 'posted',
  posted_at timestamp with time zone DEFAULT timezone('utc'::text, now()),
  posted_by uuid REFERENCES public.profiles(id),
  is_reversal boolean DEFAULT false,
  reversed_entry_id uuid REFERENCES public.journal_entries(id),
  created_by uuid REFERENCES public.profiles(id),
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Journal Entry Lines
CREATE TABLE IF NOT EXISTS public.journal_entry_lines (
  id uuid NOT NULL DEFAULT uuid_generate_v4() PRIMARY KEY,
  journal_entry_id uuid NOT NULL REFERENCES public.journal_entries(id),
  account_id uuid NOT NULL REFERENCES public.accounts(id),
  line_number integer NOT NULL,
  description text,
  debit_amount numeric DEFAULT 0,
  credit_amount numeric DEFAULT 0,
  currency text DEFAULT 'SAR' REFERENCES public.currencies(code),
  exchange_rate numeric DEFAULT 1,
  debit_amount_base numeric GENERATED ALWAYS AS (debit_amount * exchange_rate) STORED,
  credit_amount_base numeric GENERATED ALWAYS AS (credit_amount * exchange_rate) STORED,
  party_type text,
  party_id uuid,
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now())
);


-- Create Units of Measure table
CREATE TABLE IF NOT EXISTS public.units (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    name_ar TEXT NOT NULL,
    name_en TEXT NOT NULL,
    code TEXT, -- e.g., 'PCS', 'KG'
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Improve Companies Table (ZATCA Address Requirements)
ALTER TABLE public.companies ADD COLUMN IF NOT EXISTS street_name TEXT;
ALTER TABLE public.companies ADD COLUMN IF NOT EXISTS building_number TEXT;
ALTER TABLE public.companies ADD COLUMN IF NOT EXISTS district_name TEXT;
ALTER TABLE public.companies ADD COLUMN IF NOT EXISTS city TEXT;
ALTER TABLE public.companies ADD COLUMN IF NOT EXISTS postal_code TEXT;
ALTER TABLE public.companies ADD COLUMN IF NOT EXISTS country_code TEXT DEFAULT 'SA';

-- Improve Partners Table (Structured Addresses)
ALTER TABLE public.partners ADD COLUMN IF NOT EXISTS street_name TEXT;
ALTER TABLE public.partners ADD COLUMN IF NOT EXISTS building_number TEXT;
ALTER TABLE public.partners ADD COLUMN IF NOT EXISTS district_name TEXT;
ALTER TABLE public.partners ADD COLUMN IF NOT EXISTS city TEXT;
ALTER TABLE public.partners ADD COLUMN IF NOT EXISTS postal_code TEXT;
ALTER TABLE public.partners ADD COLUMN IF NOT EXISTS country_code TEXT DEFAULT 'SA';


-- -----------------------------------------------------------------------------
-- 2. Sales Module
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.sales (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    
    -- Invoice Identifiers
    invoice_number TEXT NOT NULL,
    invoice_type TEXT DEFAULT 'standard' CHECK (invoice_type IN ('standard', 'simplified', 'credit_note', 'debit_note')),
    
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date DATE,
    
    -- Parties
    customer_id UUID REFERENCES public.partners(id),
    warehouse_id UUID REFERENCES public.warehouses(id),
    
    -- Financials
    currency_code TEXT DEFAULT 'SAR' REFERENCES public.currencies(code),
    exchange_rate DECIMAL(20, 6) DEFAULT 1,
    
    subtotal DECIMAL(20, 2) DEFAULT 0,
    tax_total DECIMAL(20, 2) DEFAULT 0,
    discount_total DECIMAL(20, 2) DEFAULT 0,
    shipping_cost DECIMAL(20, 2) DEFAULT 0,
    grand_total DECIMAL(20, 2) DEFAULT 0,
    paid_amount DECIMAL(20, 2) DEFAULT 0,
    remaining_amount DECIMAL(20, 2) GENERATED ALWAYS AS (grand_total - paid_amount) STORED,
    
    -- Workflow
    payment_method TEXT DEFAULT 'cash',
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'confirmed', 'posted', 'void', 'paid')),
    notes TEXT,
    
    -- Auditing
    created_by UUID REFERENCES public.profiles(id),
    updated_by UUID REFERENCES public.profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    
    UNIQUE(company_id, invoice_number)
);

-- Ensure currency_code exists (Fix for FK error)
ALTER TABLE public.sales ADD COLUMN IF NOT EXISTS currency_code TEXT DEFAULT 'SAR';

-- Add/Update Currency FK on existing tables
DO $$
BEGIN
    BEGIN
        ALTER TABLE public.sales ADD CONSTRAINT sales_currency_fkey FOREIGN KEY (currency_code) REFERENCES public.currencies(code);
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
END $$;

-- Unify Payment Method
ALTER TABLE public.sales DROP CONSTRAINT IF EXISTS sales_payment_method_check;
ALTER TABLE public.sales ADD CONSTRAINT sales_payment_method_check CHECK (payment_method IN ('cash', 'bank', 'credit', 'viza', 'card', 'credit_card', 'debit_card'));

-- Ensure generated columns exist if table already existed without them
DO $$
BEGIN
    BEGIN
        ALTER TABLE public.sales ADD COLUMN remaining_amount DECIMAL(20, 2) GENERATED ALWAYS AS (grand_total - paid_amount) STORED;
    EXCEPTION
        WHEN duplicate_column THEN NULL;
    END;
END $$;


CREATE TABLE IF NOT EXISTS public.sale_items (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    sale_id UUID REFERENCES public.sales(id) ON DELETE CASCADE NOT NULL,
    product_id UUID REFERENCES public.products(id),
    
    -- Product Snapshot (In case product master data changes)
    product_name TEXT NOT NULL,
    product_sku TEXT, 
    
    -- Quantity & Unit
    quantity DECIMAL(20, 4) NOT NULL CHECK (quantity > 0),
    unit_id UUID REFERENCES public.units(id), -- New reference
    
    -- Pricing (High precision for calculations)
    unit_price DECIMAL(20, 4) NOT NULL DEFAULT 0,
    subtotal_before_tax DECIMAL(20, 4) GENERATED ALWAYS AS (quantity * unit_price) STORED,
    
    -- Inline Discount
    discount_amount DECIMAL(20, 4) DEFAULT 0,
    
    -- Tax
    tax_rate DECIMAL(5, 2) DEFAULT 15, -- 15% Standard KSA
    -- Tax Amount: Calculated automatically
    tax_amount DECIMAL(20, 4) GENERATED ALWAYS AS (
        (quantity * unit_price - COALESCE(discount_amount, 0)) * (tax_rate / 100)
    ) STORED,
    
    -- Final Line Total: Calculated automatically
    -- Note: Cannot reference other generated columns, so we repeat the logic slightly or rely on the base values.
    -- To adhere to Postgres rules: (Base - Discount) * (1 + Rate/100)
    total DECIMAL(20, 2) GENERATED ALWAYS AS (
        (quantity * unit_price - COALESCE(discount_amount, 0)) * (1 + tax_rate / 100)
    ) STORED,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Safely add missing columns to sale_items if table exists
ALTER TABLE public.sale_items ADD COLUMN IF NOT EXISTS product_name TEXT;
ALTER TABLE public.sale_items ADD COLUMN IF NOT EXISTS product_sku TEXT;


-- -----------------------------------------------------------------------------
-- 3. Purchases Module
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.purchases (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    
    bill_number TEXT NOT NULL,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date DATE,
    
    supplier_id UUID REFERENCES public.partners(id),
    warehouse_id UUID REFERENCES public.warehouses(id),
    
    -- Financials
    currency_code TEXT DEFAULT 'SAR' REFERENCES public.currencies(code),
    exchange_rate DECIMAL(20, 6) DEFAULT 1,
    
    subtotal DECIMAL(20, 2) DEFAULT 0,
    tax_total DECIMAL(20, 2) DEFAULT 0,
    discount_total DECIMAL(20, 2) DEFAULT 0,
    shipping_cost DECIMAL(20, 2) DEFAULT 0,
    grand_total DECIMAL(20, 2) DEFAULT 0,
    paid_amount DECIMAL(20, 2) DEFAULT 0,
    remaining_amount DECIMAL(20, 2) GENERATED ALWAYS AS (grand_total - paid_amount) STORED,
    
    -- Payment
    payment_method TEXT DEFAULT 'credit',
    
    -- Status
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'ordered', 'received', 'posted', 'void')),
    supplier_invoice_ref TEXT,
    notes TEXT,
    
    created_by UUID REFERENCES public.profiles(id),
    updated_by UUID REFERENCES public.profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    
    UNIQUE(company_id, bill_number, supplier_id, warehouse_id) -- Avoid duplicate entry for same supplier bill
);

-- Ensure currency codes and constraint
ALTER TABLE public.purchases ADD COLUMN IF NOT EXISTS currency_code TEXT DEFAULT 'SAR';

DO $$
BEGIN
    BEGIN
        ALTER TABLE public.purchases ADD CONSTRAINT purchases_currency_fkey FOREIGN KEY (currency_code) REFERENCES public.currencies(code);
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
END $$;

-- Unify Payment Method
ALTER TABLE public.purchases ADD COLUMN IF NOT EXISTS payment_method TEXT DEFAULT 'credit';
ALTER TABLE public.purchases DROP CONSTRAINT IF EXISTS purchases_payment_method_check;
ALTER TABLE public.purchases ADD CONSTRAINT purchases_payment_method_check CHECK (payment_method IN ('cash', 'bank', 'credit', 'viza', 'card', 'credit_card', 'debit_card'));

-- Generated columns safely
DO $$
BEGIN
    BEGIN
        ALTER TABLE public.purchases ADD COLUMN remaining_amount DECIMAL(20, 2) GENERATED ALWAYS AS (grand_total - paid_amount) STORED;
    EXCEPTION
        WHEN duplicate_column THEN NULL;
    END;
END $$;


CREATE TABLE IF NOT EXISTS public.purchase_items (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    purchase_id UUID REFERENCES public.purchases(id) ON DELETE CASCADE NOT NULL,
    product_id UUID REFERENCES public.products(id),
    
    product_name TEXT NOT NULL,
    product_sku TEXT,
    
    quantity DECIMAL(20, 4) NOT NULL CHECK (quantity > 0),
    unit_id UUID REFERENCES public.units(id),
    
    cost_price DECIMAL(20, 4) NOT NULL DEFAULT 0,
    discount_amount DECIMAL(20, 4) DEFAULT 0, -- NEW: Added discount_amount
    
    tax_rate DECIMAL(5, 2) DEFAULT 15,
    
    -- Tax Amount
    tax_amount DECIMAL(20, 4) GENERATED ALWAYS AS (
        (quantity * cost_price - COALESCE(discount_amount, 0)) * (tax_rate / 100)
    ) STORED,
    
    -- Total
    total DECIMAL(20, 2) GENERATED ALWAYS AS (
        (quantity * cost_price - COALESCE(discount_amount, 0)) * (1 + tax_rate / 100)
    ) STORED,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Safely add missing columns to purchase_items
ALTER TABLE public.purchase_items ADD COLUMN IF NOT EXISTS product_name TEXT;
ALTER TABLE public.purchase_items ADD COLUMN IF NOT EXISTS product_sku TEXT;
ALTER TABLE public.purchase_items ADD COLUMN IF NOT EXISTS discount_amount DECIMAL(20, 4) DEFAULT 0;

-- Update generated columns logic with safety
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'purchase_items' 
        AND column_name = 'total'
        AND is_generated = 'ALWAYS'
    ) THEN
        ALTER TABLE public.purchase_items DROP COLUMN IF EXISTS total;
    END IF;

    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'purchase_items' 
        AND column_name = 'tax_amount'
        AND is_generated = 'ALWAYS'
    ) THEN
        ALTER TABLE public.purchase_items DROP COLUMN IF EXISTS tax_amount;
    END IF;
    
    BEGIN
        ALTER TABLE public.purchase_items ADD COLUMN tax_amount DECIMAL(20, 4) GENERATED ALWAYS AS (
            (quantity * cost_price - COALESCE(discount_amount, 0)) * (tax_rate / 100)
        ) STORED;
    EXCEPTION WHEN duplicate_column THEN NULL; END;

    BEGIN
        ALTER TABLE public.purchase_items ADD COLUMN total DECIMAL(20, 2) GENERATED ALWAYS AS (
            (quantity * cost_price - COALESCE(discount_amount, 0)) * (1 + tax_rate / 100)
        ) STORED;
    EXCEPTION WHEN duplicate_column THEN NULL; END;
END $$;


-- -----------------------------------------------------------------------------
-- 4. Vouchers (Payment/Receipt)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.vouchers (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    
    voucher_number TEXT NOT NULL,
    type TEXT NOT NULL CHECK (type IN ('receipt', 'payment')),
    
    partner_id UUID REFERENCES public.partners(id),
    
    -- Improve: Allow linking to specific accounts (like Banks, Cash)
    account_id UUID REFERENCES public.accounts(id), 
    
    amount DECIMAL(20, 2) NOT NULL CHECK (amount > 0),
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    
    -- Linking to Documents
    reference_type TEXT CHECK (reference_type IN ('sales', 'purchases', 'manual')),
    reference_id UUID,
    
    description TEXT,
    status TEXT DEFAULT 'posted' CHECK (status IN ('draft', 'posted', 'void')),
    
    created_by UUID REFERENCES public.profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    
    UNIQUE(company_id, voucher_number, type)
);

-- Ensure Vouchers columns
ALTER TABLE public.vouchers ADD COLUMN IF NOT EXISTS currency_code TEXT DEFAULT 'SAR' REFERENCES public.currencies(code);
ALTER TABLE public.vouchers ADD COLUMN IF NOT EXISTS exchange_rate DECIMAL(20, 6) DEFAULT 1;


-- -----------------------------------------------------------------------------
-- 5. Security (RLS)
-- -----------------------------------------------------------------------------

-- A. Enable RLS on ALL Tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.currencies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.partners ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.warehouses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.branches ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.manufacturers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_stock ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_movements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.account_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fiscal_years ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.journal_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.journal_entry_lines ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.units ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sales ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sale_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.purchases ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.purchase_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vouchers ENABLE ROW LEVEL SECURITY;

-- B. RLS Helper Function
CREATE OR REPLACE FUNCTION get_user_company_ids()
RETURNS SETOF UUID AS $$
BEGIN
    RETURN QUERY 
    SELECT company_id 
    FROM public.user_companies 
    WHERE user_id = auth.uid();
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- C. RLS Policies
DO $$
BEGIN
    -- 1. System/Shared Tables (Read Only for Authenticated)
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Currencies_Read') THEN
        CREATE POLICY "Currencies_Read" ON public.currencies FOR SELECT USING (auth.role() = 'authenticated');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'AccountTypes_Read') THEN
        CREATE POLICY "AccountTypes_Read" ON public.account_types FOR SELECT USING (auth.role() = 'authenticated');
    END IF;

    -- 2. User Specific
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Profiles_Own') THEN
        CREATE POLICY "Profiles_Own" ON public.profiles USING (id = auth.uid());
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'UserCompanies_Own') THEN
        CREATE POLICY "UserCompanies_Own" ON public.user_companies USING (user_id = auth.uid());
    END IF;

    -- 3. Company Isolation (Standard)
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Companies_Access') THEN
        -- Users can see companies they are part of
        CREATE POLICY "Companies_Access" ON public.companies USING (id IN (SELECT get_user_company_ids()));
    END IF;
    
    -- Tables filtered by company_id
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Partners_Isolation') THEN
        CREATE POLICY "Partners_Isolation" ON public.partners USING (company_id IN (SELECT get_user_company_ids()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Warehouses_Isolation') THEN
        CREATE POLICY "Warehouses_Isolation" ON public.warehouses USING (company_id IN (SELECT get_user_company_ids()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Branches_Isolation') THEN
        CREATE POLICY "Branches_Isolation" ON public.branches USING (company_id IN (SELECT get_user_company_ids()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Categories_Isolation') THEN
        CREATE POLICY "Categories_Isolation" ON public.categories USING (company_id IN (SELECT get_user_company_ids()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Products_Isolation') THEN
        CREATE POLICY "Products_Isolation" ON public.products USING (company_id IN (SELECT get_user_company_ids()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Manufacturers_Isolation') THEN
        CREATE POLICY "Manufacturers_Isolation" ON public.manufacturers USING (company_id IN (SELECT get_user_company_ids()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'ProductStock_Isolation') THEN
        CREATE POLICY "ProductStock_Isolation" ON public.product_stock USING (
            warehouse_id IN (SELECT id FROM public.warehouses WHERE company_id IN (SELECT get_user_company_ids()))
        );
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'StockMovements_Isolation') THEN
        CREATE POLICY "StockMovements_Isolation" ON public.stock_movements USING (company_id IN (SELECT get_user_company_ids()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Accounts_Isolation') THEN
        CREATE POLICY "Accounts_Isolation" ON public.accounts USING (company_id IN (SELECT get_user_company_ids()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'FiscalYears_Isolation') THEN
        CREATE POLICY "FiscalYears_Isolation" ON public.fiscal_years USING (company_id IN (SELECT get_user_company_ids()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'JournalEntries_Isolation') THEN
        CREATE POLICY "JournalEntries_Isolation" ON public.journal_entries USING (company_id IN (SELECT get_user_company_ids()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'JournalEntryLines_Isolation') THEN
         CREATE POLICY "JournalEntryLines_Isolation" ON public.journal_entry_lines USING (
             journal_entry_id IN (SELECT id FROM public.journal_entries WHERE company_id IN (SELECT get_user_company_ids()))
         );
    END IF;

    -- Existing policies (re-add/verify)
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Units_Isolation') THEN
        CREATE POLICY "Units_Isolation" ON public.units USING (company_id IN (SELECT get_user_company_ids()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Sales_Isolation') THEN
        CREATE POLICY "Sales_Isolation" ON public.sales USING (company_id IN (SELECT get_user_company_ids()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'SaleItems_Isolation') THEN
        CREATE POLICY "SaleItems_Isolation" ON public.sale_items USING (EXISTS (SELECT 1 FROM public.sales s WHERE s.id = sale_items.sale_id AND s.company_id IN (SELECT get_user_company_ids())));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Purchases_Isolation') THEN
        CREATE POLICY "Purchases_Isolation" ON public.purchases USING (company_id IN (SELECT get_user_company_ids()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'PurchaseItems_Isolation') THEN
        CREATE POLICY "PurchaseItems_Isolation" ON public.purchase_items USING (EXISTS (SELECT 1 FROM public.purchases p WHERE p.id = purchase_items.purchase_id AND p.company_id IN (SELECT get_user_company_ids())));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Vouchers_Isolation') THEN
        CREATE POLICY "Vouchers_Isolation" ON public.vouchers USING (company_id IN (SELECT get_user_company_ids()));
    END IF;

END $$;


-- -----------------------------------------------------------------------------
-- 6. Performance Indexes & References (CRITICAL FIXES)
-- -----------------------------------------------------------------------------

-- Indexes for RLS & Filtering (High Impact)
CREATE INDEX IF NOT EXISTS idx_sales_company_date ON public.sales(company_id, date DESC);
CREATE INDEX IF NOT EXISTS idx_sales_customer ON public.sales(company_id, customer_id);
CREATE INDEX IF NOT EXISTS idx_sales_invoice_number ON public.sales(company_id, invoice_number);

CREATE INDEX IF NOT EXISTS idx_purchases_company_date ON public.purchases(company_id, date DESC);
CREATE INDEX IF NOT EXISTS idx_purchases_supplier ON public.purchases(company_id, supplier_id);

CREATE INDEX IF NOT EXISTS idx_vouchers_company_date ON public.vouchers(company_id, date DESC);
CREATE INDEX IF NOT EXISTS idx_vouchers_partner ON public.vouchers(company_id, partner_id);

CREATE INDEX IF NOT EXISTS idx_units_company ON public.units(company_id);
CREATE INDEX IF NOT EXISTS idx_sale_items_sale ON public.sale_items(sale_id);
CREATE INDEX IF NOT EXISTS idx_purchase_items_purchase ON public.purchase_items(purchase_id);

-- Additional Status & Analytics Indexes
CREATE INDEX IF NOT EXISTS idx_sales_status ON public.sales(company_id, status);
CREATE INDEX IF NOT EXISTS idx_purchases_status ON public.purchases(company_id, status);
-- Ensure remaining_amount exists before creating index
CREATE INDEX IF NOT EXISTS idx_sales_remaining ON public.sales(company_id, remaining_amount) WHERE remaining_amount > 0;

-- 4. Advanced Reporting & Search Indexes
CREATE INDEX IF NOT EXISTS idx_sale_items_product_search ON public.sale_items(sale_id, product_id, product_sku);
CREATE INDEX IF NOT EXISTS idx_sales_year_month ON public.sales(company_id, EXTRACT(YEAR FROM date), EXTRACT(MONTH FROM date));
CREATE INDEX IF NOT EXISTS idx_sales_company_status_date ON public.sales(company_id, status, date DESC);
CREATE INDEX IF NOT EXISTS idx_vouchers_reference ON public.vouchers(company_id, reference_type, reference_id) WHERE reference_type IS NOT NULL;

-- 5. Additional Optimized Indexes for Due Dates
CREATE INDEX IF NOT EXISTS idx_sales_due_date ON public.sales(company_id, due_date) WHERE status = 'posted';
CREATE INDEX IF NOT EXISTS idx_purchases_overdue ON public.purchases(company_id, due_date, remaining_amount) WHERE status = 'posted' AND remaining_amount > 0;
