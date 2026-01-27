-- ==========================================
-- ACCOUNTING SCHEMA (نظام المحاسبة الشامل)
-- ==========================================

-- 1. FISCAL YEARS (السنوات المالية)
CREATE TABLE IF NOT EXISTS public.fiscal_years (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    name TEXT NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    is_active BOOLEAN DEFAULT false,
    is_closed BOOLEAN DEFAULT false,
    closed_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.fiscal_years ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Tenant Isolation for Fiscal Years" ON public.fiscal_years
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- 2. ACCOUNTS (دليل الحسابات)
CREATE TABLE IF NOT EXISTS public.accounts (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    parent_id UUID REFERENCES public.accounts(id),
    code TEXT NOT NULL,
    name TEXT NOT NULL,
    name_en TEXT,
    account_type TEXT NOT NULL, -- asset, liability, equity, revenue, expense
    normal_balance TEXT NOT NULL CHECK (normal_balance IN ('debit', 'credit')),
    level INTEGER DEFAULT 1,
    is_active BOOLEAN DEFAULT true,
    allow_transactions BOOLEAN DEFAULT true,
    description TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(company_id, code)
);

ALTER TABLE public.accounts ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Tenant Isolation for Accounts" ON public.accounts
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- 3. JOURNAL ENTRIES (القيود اليومية - Header)
CREATE TABLE IF NOT EXISTS public.journal_entries (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    entry_date DATE NOT NULL,
    description TEXT NOT NULL,
    reference_type TEXT, -- sale, purchase, manual, etc
    reference_id UUID,
    reference_number TEXT,
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'posted', 'reversed', 'voided')),
    total_debit DECIMAL(20, 2) DEFAULT 0,
    total_credit DECIMAL(20, 2) DEFAULT 0,
    posted_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.journal_entries ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Tenant Isolation for Journal Entries" ON public.journal_entries
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- 4. JOURNAL ENTRY LINES (بنود القيد - Lines)
CREATE TABLE IF NOT EXISTS public.journal_entry_lines (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    journal_entry_id UUID REFERENCES public.journal_entries(id) ON DELETE CASCADE NOT NULL,
    account_id UUID REFERENCES public.accounts(id) NOT NULL,
    line_number INTEGER NOT NULL,
    description TEXT,
    debit_amount DECIMAL(20, 2) DEFAULT 0,
    credit_amount DECIMAL(20, 2) DEFAULT 0,
    party_type TEXT, -- customer, supplier
    party_id UUID,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.journal_entry_lines ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Tenant Isolation for Journal Entry Lines" ON public.journal_entry_lines
    USING (journal_entry_id IN (SELECT id FROM public.journal_entries WHERE company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid())));

-- 5. REALTIME
ALTER PUBLICATION supabase_realtime ADD TABLE fiscal_years, accounts, journal_entries;
