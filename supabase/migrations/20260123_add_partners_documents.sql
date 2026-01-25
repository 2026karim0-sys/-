-- =============================================================================
-- Add Missing Tables: Partners, Documents, Branches
-- Description: Adds tables required by Frontend Services (Suppliers, Invoices, Branches)
-- =============================================================================

-- 1. Branches (الفروع)
CREATE TABLE IF NOT EXISTS public.branches (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    name TEXT NOT NULL,
    address TEXT,
    phone TEXT,
    is_main BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Enable RLS for Branches
ALTER TABLE public.branches ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Branches_View_Member" ON public.branches 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "Branches_Modify_Member" ON public.branches 
FOR ALL USING (company_id IN (SELECT get_user_company_ids()));


-- 2. Partners (الشركاء - الموردين والعملاء)
CREATE TABLE IF NOT EXISTS public.partners (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    type TEXT NOT NULL CHECK (type IN ('supplier', 'customer')),
    name TEXT NOT NULL,
    phone TEXT,
    email TEXT,
    address TEXT,
    tax_number TEXT,
    commercial_register TEXT,
    current_balance DECIMAL(20, 2) DEFAULT 0,
    credit_limit DECIMAL(20, 2) DEFAULT 0,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Enable RLS for Partners
ALTER TABLE public.partners ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Partners_View_Member" ON public.partners 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "Partners_Modify_Member" ON public.partners 
FOR ALL USING (company_id IN (SELECT get_user_company_ids()));


-- 3. Documents (الفواتير والمستندات)
CREATE TABLE IF NOT EXISTS public.documents (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    type TEXT NOT NULL, -- invoice, bill, quote, order, credit_note, debit_note
    document_number TEXT NOT NULL,
    date DATE NOT NULL,
    due_date DATE,
    partner_id UUID REFERENCES public.partners(id),
    warehouse_id UUID REFERENCES public.warehouses(id),
    currency_code TEXT DEFAULT 'SAR',
    exchange_rate DECIMAL(20, 10) DEFAULT 1,
    
    subtotal DECIMAL(20, 2) DEFAULT 0,
    tax_total DECIMAL(20, 2) DEFAULT 0,
    discount_total DECIMAL(20, 2) DEFAULT 0,
    total_amount DECIMAL(20, 2) DEFAULT 0,
    paid_amount DECIMAL(20, 2) DEFAULT 0,
    
    status TEXT DEFAULT 'draft', -- draft, pending, approved, paid, void, cancelled
    notes TEXT,
    
    created_by UUID REFERENCES public.profiles(id),
    updated_by UUID REFERENCES public.profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Enable RLS for Documents
ALTER TABLE public.documents ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Documents_View_Member" ON public.documents 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "Documents_Modify_Member" ON public.documents 
FOR ALL USING (company_id IN (SELECT get_user_company_ids()));


-- 4. Document Items (بنود المستندات)
CREATE TABLE IF NOT EXISTS public.document_items (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    document_id UUID REFERENCES public.documents(id) ON DELETE CASCADE NOT NULL,
    product_id UUID REFERENCES public.products(id),
    description TEXT,
    quantity DECIMAL(20, 4) DEFAULT 1,
    unit_price DECIMAL(20, 2) DEFAULT 0,
    discount_amount DECIMAL(20, 2) DEFAULT 0,
    tax_rate DECIMAL(5, 2) DEFAULT 0,
    tax_amount DECIMAL(20, 2) DEFAULT 0,
    total DECIMAL(20, 2) DEFAULT 0,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Enable RLS for Document Items
ALTER TABLE public.document_items ENABLE ROW LEVEL SECURITY;

CREATE POLICY "DocItems_View_Member" ON public.document_items
FOR SELECT USING (
    EXISTS (
        SELECT 1 FROM public.documents d 
        WHERE d.id = document_items.document_id 
        AND d.company_id IN (SELECT get_user_company_ids())
    )
);

CREATE POLICY "DocItems_Modify_Member" ON public.document_items
FOR ALL USING (
    EXISTS (
        SELECT 1 FROM public.documents d 
        WHERE d.id = document_items.document_id 
        AND d.company_id IN (SELECT get_user_company_ids())
    )
);
