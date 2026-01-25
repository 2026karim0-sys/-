-- =============================================================================
-- Create Vouchers Table
-- Description: Handling Receipt Vouchers and Payment Vouchers independently
-- =============================================================================

CREATE TABLE IF NOT EXISTS public.vouchers (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    voucher_number TEXT NOT NULL,
    type TEXT NOT NULL CHECK (type IN ('receipt', 'payment')),
    
    partner_id UUID REFERENCES public.partners(id), -- Optional: could be miscellaneous
    
    amount DECIMAL(20, 2) DEFAULT 0,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    
    payment_method_id UUID, -- Optional linkage to payment methods or accounts
    reference TEXT,
    description TEXT,
    
    status TEXT DEFAULT 'posted', -- draft, posted, void
    
    created_by UUID REFERENCES public.profiles(id),
    updated_by UUID REFERENCES public.profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Enable RLS
ALTER TABLE public.vouchers ENABLE ROW LEVEL SECURITY;

-- Policies
CREATE POLICY "Vouchers_View_Member" ON public.vouchers 
FOR SELECT USING (company_id IN (SELECT get_user_company_ids()));

CREATE POLICY "Vouchers_Modify_Member" ON public.vouchers 
FOR ALL USING (company_id IN (SELECT get_user_company_ids()));

-- Indexes
CREATE INDEX idx_vouchers_company ON public.vouchers(company_id);
CREATE INDEX idx_vouchers_partner ON public.vouchers(partner_id);
CREATE INDEX idx_vouchers_type ON public.vouchers(type);
