-- ==========================================
-- 1. FIX MISSING TABLES
-- ==========================================

-- JOURNAL ENTRIES
CREATE TABLE IF NOT EXISTS public.journal_entries (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    branch_id UUID REFERENCES public.branches(id),
    
    entry_number TEXT NOT NULL,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    description TEXT,
    reference_type TEXT, -- e.g., 'invoice', 'payment'
    reference_id UUID,
    
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'posted', 'void')),
    
    created_by UUID REFERENCES auth.users(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.journal_entries ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Tenant Isolation for Journal Entries" ON public.journal_entries;
CREATE POLICY "Tenant Isolation for Journal Entries" ON public.journal_entries
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- PAYMENTS
CREATE TABLE IF NOT EXISTS public.payments (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    branch_id UUID REFERENCES public.branches(id),
    
    payment_number TEXT NOT NULL,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    amount DECIMAL(20, 2) NOT NULL DEFAULT 0,
    payment_method TEXT DEFAULT 'cash', -- cash, bank_transfer, check
    
    partner_id UUID REFERENCES public.partners(id),
    
    description TEXT,
    reference_number TEXT,
    
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'posted', 'void')),
    
    created_by UUID REFERENCES auth.users(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Tenant Isolation for Payments" ON public.payments;
CREATE POLICY "Tenant Isolation for Payments" ON public.payments
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- EXCHANGE RATES
CREATE TABLE IF NOT EXISTS public.exchange_rates (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    
    from_currency TEXT NOT NULL,
    to_currency TEXT NOT NULL,
    rate DECIMAL(20, 6) NOT NULL,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    
    created_by UUID REFERENCES auth.users(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.exchange_rates ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Tenant Isolation for Exchange Rates" ON public.exchange_rates;
CREATE POLICY "Tenant Isolation for Exchange Rates" ON public.exchange_rates
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));


-- ==========================================
-- 2. FIX EXISTING TABLES COLUMNS
-- ==========================================

-- WAREHOUSES
ALTER TABLE public.warehouses 
ADD COLUMN IF NOT EXISTS address TEXT,
ALTER COLUMN branch_id DROP NOT NULL;

-- PURCHASES
ALTER TABLE public.purchases 
ADD COLUMN IF NOT EXISTS supplier_invoice_date DATE,
ADD COLUMN IF NOT EXISTS tax_number TEXT,
ALTER COLUMN branch_id DROP NOT NULL;

-- SALES
ALTER TABLE public.sales
ALTER COLUMN branch_id DROP NOT NULL;


-- ==========================================
-- 3. ENABLE REALTIME FOR NEW TABLES
-- ==========================================
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND tablename = 'journal_entries') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE journal_entries;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND tablename = 'payments') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE payments;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND tablename = 'exchange_rates') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE exchange_rates;
    END IF;
END $$;
