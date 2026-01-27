-- ==========================================
-- 1. PARTNERS (الشركاء - عملاء وموردين)
-- ==========================================
CREATE TABLE IF NOT EXISTS public.partners (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    branch_id UUID REFERENCES public.branches(id),
    
    name TEXT NOT NULL,
    name_ar TEXT,
    name_en TEXT,
    
    type TEXT NOT NULL CHECK (type IN ('customer', 'supplier', 'both')),
    
    phone TEXT,
    mobile TEXT,
    email TEXT,
    website TEXT,
    
    address TEXT,
    city TEXT,
    country TEXT DEFAULT 'SA',
    postal_code TEXT,
    
    tax_number TEXT,
    commercial_register TEXT,
    credit_limit DECIMAL(20, 2) DEFAULT 0,
    current_balance DECIMAL(20, 2) DEFAULT 0,
    
    payment_terms INTEGER DEFAULT 0,
    is_active BOOLEAN DEFAULT true,
    notes TEXT,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    -- Created/Updated by will be handled by audit triggers if they exist
    created_by UUID REFERENCES auth.users(id),
    updated_by UUID REFERENCES auth.users(id)
);

ALTER TABLE public.partners ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Tenant Isolation for Partners" ON public.partners;
CREATE POLICY "Tenant Isolation for Partners" ON public.partners
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- ==========================================
-- 2. SALES (المبيعات)
-- ==========================================
CREATE TABLE IF NOT EXISTS public.sales (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    branch_id UUID REFERENCES public.branches(id) NOT NULL,
    customer_id UUID REFERENCES public.partners(id) NOT NULL,
    warehouse_id UUID REFERENCES public.warehouses(id),
    
    invoice_number TEXT NOT NULL,
    invoice_type TEXT DEFAULT 'invoice', -- invoice, credit_note
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date DATE,
    
    -- Amounts
    subtotal DECIMAL(20, 2) DEFAULT 0,
    tax_total DECIMAL(20, 2) DEFAULT 0,
    discount_total DECIMAL(20, 2) DEFAULT 0,
    grand_total DECIMAL(20, 2) DEFAULT 0,
    paid_amount DECIMAL(20, 2) DEFAULT 0,
    remaining_amount DECIMAL(20, 2) GENERATED ALWAYS AS (grand_total - paid_amount) STORED,
    
    currency_code TEXT DEFAULT 'SAR',
    exchange_rate DECIMAL(20, 6) DEFAULT 1,
    
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'posted', 'void', 'paid', 'partial')),
    payment_method TEXT DEFAULT 'cash',
    
    notes TEXT,
    terms TEXT,
    
    created_by UUID REFERENCES auth.users(id),
    updated_by UUID REFERENCES auth.users(id),
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    UNIQUE(company_id, invoice_number)
);

ALTER TABLE public.sales ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Tenant Isolation for Sales" ON public.sales;
CREATE POLICY "Tenant Isolation for Sales" ON public.sales
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- 2.1 SALE ITEMS (بنود الفاتورة)
CREATE TABLE IF NOT EXISTS public.sale_items (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    sale_id UUID REFERENCES public.sales(id) ON DELETE CASCADE NOT NULL,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    
    product_id UUID REFERENCES public.products(id),
    product_name TEXT NOT NULL,
    
    quantity DECIMAL(20, 2) NOT NULL,
    unit_price DECIMAL(20, 2) NOT NULL,
    tax_rate DECIMAL(5, 2) DEFAULT 15.0,
    
    subtotal DECIMAL(20, 2) GENERATED ALWAYS AS (quantity * unit_price) STORED,
    tax_amount DECIMAL(20, 2) DEFAULT 0,
    total DECIMAL(20, 2) DEFAULT 0,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.sale_items ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Tenant Isolation for Sale Items" ON public.sale_items;
CREATE POLICY "Tenant Isolation for Sale Items" ON public.sale_items
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- ==========================================
-- 3. PURCHASES (المشتريات)
-- ==========================================
CREATE TABLE IF NOT EXISTS public.purchases (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    branch_id UUID REFERENCES public.branches(id) NOT NULL,
    supplier_id UUID REFERENCES public.partners(id) NOT NULL,
    warehouse_id UUID REFERENCES public.warehouses(id),
    
    bill_number TEXT,
    supplier_invoice_number TEXT,
    
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date DATE,
    
    subtotal DECIMAL(20, 2) DEFAULT 0,
    tax_total DECIMAL(20, 2) DEFAULT 0,
    discount_total DECIMAL(20, 2) DEFAULT 0,
    grand_total DECIMAL(20, 2) DEFAULT 0,
    paid_amount DECIMAL(20, 2) DEFAULT 0,
    remaining_amount DECIMAL(20, 2) GENERATED ALWAYS AS (grand_total - paid_amount) STORED,
    
    currency_code TEXT DEFAULT 'SAR',
    exchange_rate DECIMAL(20, 6) DEFAULT 1,
    
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'posted', 'void', 'paid', 'partial')),
    payment_method TEXT DEFAULT 'credit',
    
    notes TEXT,
    
    created_by UUID REFERENCES auth.users(id),
    updated_by UUID REFERENCES auth.users(id),
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.purchases ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Tenant Isolation for Purchases" ON public.purchases;
CREATE POLICY "Tenant Isolation for Purchases" ON public.purchases
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- 3.1 PURCHASE ITEMS (بنود الشراء)
CREATE TABLE IF NOT EXISTS public.purchase_items (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    purchase_id UUID REFERENCES public.purchases(id) ON DELETE CASCADE NOT NULL,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    
    product_id UUID REFERENCES public.products(id),
    product_name TEXT NOT NULL,
    
    quantity DECIMAL(20, 2) NOT NULL,
    unit_price DECIMAL(20, 2) NOT NULL,
    tax_rate DECIMAL(5, 2) DEFAULT 15.0,
    
    subtotal DECIMAL(20, 2) GENERATED ALWAYS AS (quantity * unit_price) STORED,
    tax_amount DECIMAL(20, 2) DEFAULT 0,
    total DECIMAL(20, 2) DEFAULT 0,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.purchase_items ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Tenant Isolation for Purchase Items" ON public.purchase_items;
CREATE POLICY "Tenant Isolation for Purchase Items" ON public.purchase_items
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- ==========================================
-- 4. VOUCHERS (سندات القبض والصرف)
-- ==========================================
CREATE TABLE IF NOT EXISTS public.vouchers (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    branch_id UUID REFERENCES public.branches(id) NOT NULL,
    
    type TEXT NOT NULL CHECK (type IN ('receipt', 'payment')),
    number TEXT NOT NULL,
    
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    
    partner_id UUID REFERENCES public.partners(id),
    
    amount DECIMAL(20, 2) NOT NULL DEFAULT 0,
    payment_method TEXT DEFAULT 'cash',
    reference_number TEXT,
    
    account_id UUID REFERENCES public.accounts(id),
    
    description TEXT,
    notes TEXT,
    
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'posted', 'void')),
    
    created_by UUID REFERENCES auth.users(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.vouchers ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Tenant Isolation for Vouchers" ON public.vouchers;
CREATE POLICY "Tenant Isolation for Vouchers" ON public.vouchers
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- ==========================================
-- 5. QUOTATIONS (عروض الأسعار)
-- ==========================================
CREATE TABLE IF NOT EXISTS public.quotations (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    branch_id UUID REFERENCES public.branches(id) NOT NULL,
    customer_id UUID REFERENCES public.partners(id) NOT NULL,
    
    quotation_number TEXT NOT NULL,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    expiry_date DATE,
    
    subtotal DECIMAL(20, 2) DEFAULT 0,
    tax_total DECIMAL(20, 2) DEFAULT 0,
    discount_total DECIMAL(20, 2) DEFAULT 0,
    grand_total DECIMAL(20, 2) DEFAULT 0,
    
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'sent', 'accepted', 'rejected', 'converted')),
    
    notes TEXT,
    terms TEXT,
    
    created_by UUID REFERENCES auth.users(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.quotations ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Tenant Isolation for Quotations" ON public.quotations;
CREATE POLICY "Tenant Isolation for Quotations" ON public.quotations
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- 5.1 QUOTATION ITEMS
CREATE TABLE IF NOT EXISTS public.quotation_items (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    quotation_id UUID REFERENCES public.quotations(id) ON DELETE CASCADE NOT NULL,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    
    product_id UUID REFERENCES public.products(id),
    product_name TEXT NOT NULL,
    
    quantity DECIMAL(20, 2) NOT NULL,
    unit_price DECIMAL(20, 2) NOT NULL,
    tax_rate DECIMAL(5, 2) DEFAULT 15.0,
    
    subtotal DECIMAL(20, 2) GENERATED ALWAYS AS (quantity * unit_price) STORED,
    tax_amount DECIMAL(20, 2) DEFAULT 0,
    total DECIMAL(20, 2) DEFAULT 0,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.quotation_items ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Tenant Isolation for Quotation Items" ON public.quotation_items;
CREATE POLICY "Tenant Isolation for Quotation Items" ON public.quotation_items
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- ==========================================
-- 6. REALTIME
-- ==========================================
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND tablename = 'partners') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE partners;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND tablename = 'sales') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE sales;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND tablename = 'purchases') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE purchases;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND tablename = 'vouchers') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE vouchers;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND tablename = 'quotations') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE quotations;
    END IF;
END $$;
