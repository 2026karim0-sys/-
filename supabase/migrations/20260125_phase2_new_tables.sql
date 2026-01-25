-- =====================================================
-- PHASE 2: NEW CORE TABLES
-- Date: 2026-01-25
-- =====================================================
-- This migration creates:
-- ✅ payments - Centralized payment tracking
-- ✅ price_lists & price_list_items - Customer-specific pricing
-- ✅ tax_codes - Flexible tax management
-- ✅ period_closings - Financial period control
-- =====================================================

-- =====================================================
-- PART 1: PAYMENTS TABLE
-- =====================================================

CREATE TABLE IF NOT EXISTS payments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    payment_number TEXT NOT NULL,
    payment_type TEXT NOT NULL CHECK (payment_type IN ('receipt', 'payment')),
    payment_method TEXT DEFAULT 'cash' CHECK (payment_method IN ('cash', 'bank_transfer', 'credit_card', 'cheque', 'other')),
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    
    -- Partner
    partner_id UUID REFERENCES partners(id),
    
    -- Amount
    amount NUMERIC(18,2) NOT NULL CHECK (amount > 0),
    currency_code TEXT DEFAULT 'SAR',
    exchange_rate NUMERIC(18,6) DEFAULT 1 CHECK (exchange_rate > 0),
    amount_in_base_currency NUMERIC(18,2) GENERATED ALWAYS AS (amount * exchange_rate) STORED,
    
    -- Account (Cash/Bank)
    account_id UUID REFERENCES accounts(id),
    
    -- Reference to source document
    reference_type TEXT CHECK (reference_type IN ('sale', 'purchase', 'voucher', 'expense', 'other')),
    reference_id UUID,
    
    -- Details
    description TEXT,
    cheque_number TEXT,
    cheque_date DATE,
    bank_name TEXT,
    
    -- Status
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'confirmed', 'cancelled', 'reversed')),
    
    -- Linked journal entry
    journal_entry_id UUID REFERENCES journal_entries(id),
    
    -- Soft delete & audit
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    updated_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT payments_company_number_unique UNIQUE (company_id, payment_number)
);

-- Indexes for payments
CREATE INDEX IF NOT EXISTS idx_payments_company_date ON payments(company_id, date DESC) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_payments_partner ON payments(company_id, partner_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_payments_reference ON payments(reference_type, reference_id) WHERE reference_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_payments_status ON payments(company_id, status) WHERE deleted_at IS NULL;

-- =====================================================
-- PART 2: PRICE LISTS
-- =====================================================

CREATE TABLE IF NOT EXISTS price_lists (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    code TEXT NOT NULL,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED,
    description TEXT,
    
    -- Type & Settings
    list_type TEXT DEFAULT 'sales' CHECK (list_type IN ('sales', 'purchase', 'both')),
    is_default BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    
    -- Validity
    start_date DATE,
    end_date DATE,
    
    -- Currency
    currency_code TEXT DEFAULT 'SAR',
    
    -- Global adjustments
    discount_percentage NUMERIC(5,2) DEFAULT 0 CHECK (discount_percentage >= 0 AND discount_percentage <= 100),
    markup_percentage NUMERIC(5,2) DEFAULT 0 CHECK (markup_percentage >= -100),
    
    -- Partner restrictions
    partner_id UUID REFERENCES partners(id),  -- If set, applies only to this partner
    partner_type TEXT CHECK (partner_type IN ('customer', 'supplier', 'both')),
    
    -- Soft delete & audit
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT price_lists_company_code_unique UNIQUE (company_id, code),
    CONSTRAINT price_lists_dates_check CHECK (end_date IS NULL OR start_date IS NULL OR end_date >= start_date)
);

-- Price List Items
CREATE TABLE IF NOT EXISTS price_list_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    price_list_id UUID NOT NULL REFERENCES price_lists(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    
    -- Pricing
    unit_price NUMERIC(18,2) NOT NULL CHECK (unit_price >= 0),
    min_quantity NUMERIC(18,3) DEFAULT 1 CHECK (min_quantity > 0),
    max_quantity NUMERIC(18,3),  -- NULL means unlimited
    
    -- Discounts
    discount_type TEXT DEFAULT 'percentage' CHECK (discount_type IN ('percentage', 'amount')),
    discount_value NUMERIC(18,2) DEFAULT 0,
    
    -- Validity (overrides parent)
    start_date DATE,
    end_date DATE,
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT price_list_items_unique UNIQUE (price_list_id, product_id, min_quantity),
    CONSTRAINT price_list_items_quantity_range CHECK (max_quantity IS NULL OR max_quantity > min_quantity)
);

-- Indexes for price lists
CREATE INDEX IF NOT EXISTS idx_price_lists_company_active ON price_lists(company_id) WHERE is_active = true AND deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_price_lists_partner ON price_lists(partner_id) WHERE partner_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_price_list_items_product ON price_list_items(product_id);

-- =====================================================
-- PART 3: TAX CODES
-- =====================================================

CREATE TABLE IF NOT EXISTS tax_codes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    code TEXT NOT NULL,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED,
    
    -- Tax configuration
    rate NUMERIC(5,2) NOT NULL DEFAULT 15 CHECK (rate >= 0 AND rate <= 100),
    description TEXT,
    tax_type TEXT DEFAULT 'vat' CHECK (tax_type IN ('vat', 'excise', 'withholding', 'service', 'customs', 'other')),
    
    -- Calculation method
    calculation_method TEXT DEFAULT 'exclusive' CHECK (calculation_method IN ('exclusive', 'inclusive')),
    
    -- Settings
    is_default BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    applies_to TEXT DEFAULT 'both' CHECK (applies_to IN ('sales', 'purchases', 'both')),
    
    -- Linked accounts
    purchase_account_id UUID REFERENCES accounts(id),  -- Tax payable/receivable for purchases
    sales_account_id UUID REFERENCES accounts(id),     -- Tax payable/receivable for sales
    
    -- Government reporting
    tax_authority_code TEXT,  -- For ZATCA or other tax authorities
    
    -- Soft delete & audit
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT tax_codes_company_code_unique UNIQUE (company_id, code)
);

-- Indexes for tax codes
CREATE INDEX IF NOT EXISTS idx_tax_codes_company_active ON tax_codes(company_id) WHERE is_active = true AND deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_tax_codes_company_default ON tax_codes(company_id) WHERE is_default = true;

-- =====================================================
-- PART 4: PERIOD CLOSINGS
-- =====================================================

CREATE TABLE IF NOT EXISTS period_closings (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    fiscal_year_id UUID NOT NULL REFERENCES fiscal_years(id),
    
    -- Period definition
    period_type TEXT NOT NULL CHECK (period_type IN ('monthly', 'quarterly', 'yearly')),
    period_name TEXT NOT NULL,
    period_number INTEGER,  -- 1-12 for monthly, 1-4 for quarterly, 1 for yearly
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    
    -- Status
    status TEXT DEFAULT 'open' CHECK (status IN ('open', 'pending_review', 'pending_approval', 'closed', 'locked', 'reopened')),
    
    -- Closing information
    closed_by UUID REFERENCES profiles(id),
    closed_at TIMESTAMP WITH TIME ZONE,
    approved_by UUID REFERENCES profiles(id),
    approved_at TIMESTAMP WITH TIME ZONE,
    
    -- Financial snapshot
    closing_balance_snapshot JSONB,  -- Stores account balances at close
    total_revenue NUMERIC(18,2) DEFAULT 0,
    total_expenses NUMERIC(18,2) DEFAULT 0,
    net_income NUMERIC(18,2) GENERATED ALWAYS AS (total_revenue - total_expenses) STORED,
    
    -- Audit
    notes TEXT,
    reopen_reason TEXT,
    reopened_by UUID REFERENCES profiles(id),
    reopened_at TIMESTAMP WITH TIME ZONE,
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT period_closings_unique UNIQUE (company_id, fiscal_year_id, start_date),
    CONSTRAINT period_closings_dates_check CHECK (end_date > start_date)
);

-- Indexes for period closings
CREATE INDEX IF NOT EXISTS idx_period_closings_company_year ON period_closings(company_id, fiscal_year_id);
CREATE INDEX IF NOT EXISTS idx_period_closings_status ON period_closings(company_id, status);
CREATE INDEX IF NOT EXISTS idx_period_closings_dates ON period_closings(company_id, start_date, end_date);

-- =====================================================
-- PART 5: LINK TAX CODES TO PRODUCTS (Optional)
-- =====================================================

-- Add tax_code_id to products (optional, for flexible tax assignment)
ALTER TABLE products ADD COLUMN IF NOT EXISTS tax_code_id UUID REFERENCES tax_codes(id);

-- Add tax_code_id to sale_items (for historical tracking)
ALTER TABLE sale_items ADD COLUMN IF NOT EXISTS tax_code_id UUID REFERENCES tax_codes(id);

-- Add tax_code_id to purchase_items
ALTER TABLE purchase_items ADD COLUMN IF NOT EXISTS tax_code_id UUID REFERENCES tax_codes(id);

-- =====================================================
-- PART 6: ENABLE RLS FOR NEW TABLES
-- =====================================================

ALTER TABLE payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE price_lists ENABLE ROW LEVEL SECURITY;
ALTER TABLE price_list_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE tax_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE period_closings ENABLE ROW LEVEL SECURITY;

-- RLS Policies for payments
CREATE POLICY "Company users can select payments" ON payments FOR SELECT 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can insert payments" ON payments FOR INSERT 
    WITH CHECK (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can update payments" ON payments FOR UPDATE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can delete payments" ON payments FOR DELETE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));

-- RLS Policies for price_lists
CREATE POLICY "Company users can select price_lists" ON price_lists FOR SELECT 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can insert price_lists" ON price_lists FOR INSERT 
    WITH CHECK (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can update price_lists" ON price_lists FOR UPDATE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can delete price_lists" ON price_lists FOR DELETE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));

-- RLS Policies for price_list_items (via parent)
CREATE POLICY "Users can access price_list_items" ON price_list_items FOR ALL 
    USING (price_list_id IN (
        SELECT id FROM price_lists WHERE company_id IN (
            SELECT company_id FROM user_companies WHERE user_id = auth.uid()
        )
    ));

-- RLS Policies for tax_codes
CREATE POLICY "Company users can select tax_codes" ON tax_codes FOR SELECT 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can insert tax_codes" ON tax_codes FOR INSERT 
    WITH CHECK (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can update tax_codes" ON tax_codes FOR UPDATE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can delete tax_codes" ON tax_codes FOR DELETE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));

-- RLS Policies for period_closings
CREATE POLICY "Company users can select period_closings" ON period_closings FOR SELECT 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can insert period_closings" ON period_closings FOR INSERT 
    WITH CHECK (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can update period_closings" ON period_closings FOR UPDATE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can delete period_closings" ON period_closings FOR DELETE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));

-- =====================================================
-- PART 7: AUTO-UPDATE TRIGGERS
-- =====================================================

-- Apply updated_at triggers to new tables
DO $$
DECLARE
    tbl TEXT;
BEGIN
    FOR tbl IN VALUES ('payments'), ('price_lists'), ('price_list_items'), ('tax_codes'), ('period_closings')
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
-- PART 8: SEED DEFAULT TAX CODES
-- =====================================================

-- Note: This will be executed per-company when needed
-- Here's the function to create defaults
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

-- =====================================================
-- VERIFICATION
-- =====================================================

DO $$
DECLARE
    table_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO table_count 
    FROM information_schema.tables 
    WHERE table_schema = 'public' 
    AND table_name IN ('payments', 'price_lists', 'price_list_items', 'tax_codes', 'period_closings');
    
    RAISE NOTICE '✅ Phase 2 Complete: % new tables created', table_count;
END $$;

-- Log migration
INSERT INTO migration_history (migration_name, version, status)
VALUES ('phase2_new_tables', '1.0', 'completed')
ON CONFLICT DO NOTHING;

SELECT '✅ Phase 2: New Core Tables created successfully!' as status;
