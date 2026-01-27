-- Ensure partners table exists and has all required columns
-- This script is idempotent (safe to run multiple times)

-- 1. Create table if not exists (minimal structure, columns added later)
CREATE TABLE IF NOT EXISTS public.partners (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES public.companies(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 2. Add columns if they don't exist
DO $$
BEGIN
    -- Basic Info
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'name') THEN
        ALTER TABLE public.partners ADD COLUMN name TEXT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'name_ar') THEN
        ALTER TABLE public.partners ADD COLUMN name_ar TEXT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'name_en') THEN
        ALTER TABLE public.partners ADD COLUMN name_en TEXT;
    END IF;

    -- Contact Info
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'phone') THEN
        ALTER TABLE public.partners ADD COLUMN phone TEXT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'email') THEN
        ALTER TABLE public.partners ADD COLUMN email TEXT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'address') THEN
        ALTER TABLE public.partners ADD COLUMN address TEXT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'city') THEN
        ALTER TABLE public.partners ADD COLUMN city TEXT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'country') THEN
        ALTER TABLE public.partners ADD COLUMN country TEXT;
    END IF;

    -- Classification
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'type') THEN
        ALTER TABLE public.partners ADD COLUMN type TEXT CHECK (type IN ('customer', 'supplier', 'both'));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'is_active') THEN
        ALTER TABLE public.partners ADD COLUMN is_active BOOLEAN DEFAULT true;
    END IF;

    -- Financials
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'tax_number') THEN
        ALTER TABLE public.partners ADD COLUMN tax_number TEXT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'commercial_register') THEN
        ALTER TABLE public.partners ADD COLUMN commercial_register TEXT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'current_balance') THEN
        ALTER TABLE public.partners ADD COLUMN current_balance DECIMAL(15, 2) DEFAULT 0;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'opening_balance') THEN
        ALTER TABLE public.partners ADD COLUMN opening_balance DECIMAL(15, 2) DEFAULT 0;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'credit_limit') THEN
        ALTER TABLE public.partners ADD COLUMN credit_limit DECIMAL(15, 2);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'payment_terms') THEN
        ALTER TABLE public.partners ADD COLUMN payment_terms INTEGER DEFAULT 0;
    END IF;

    -- Meta
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'notes') THEN
        ALTER TABLE public.partners ADD COLUMN notes TEXT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'website') THEN
        ALTER TABLE public.partners ADD COLUMN website TEXT;
    END IF;
END $$;

-- 3. Create indices for performance
CREATE INDEX IF NOT EXISTS idx_partners_company_id ON public.partners(company_id);
CREATE INDEX IF NOT EXISTS idx_partners_type ON public.partners(type);
CREATE INDEX IF NOT EXISTS idx_partners_name_ar ON public.partners(name_ar);

-- 4. Enable RLS
ALTER TABLE public.partners ENABLE ROW LEVEL SECURITY;

-- 5. Create RLS Policy
-- First, DROP ALL existing policies to avoid conflicts or duplication
DROP POLICY IF EXISTS "Users can view their company partners" ON public.partners;
DROP POLICY IF EXISTS "Users can insert their company partners" ON public.partners;
DROP POLICY IF EXISTS "Users can update their company partners" ON public.partners;
DROP POLICY IF EXISTS "Users can delete their company partners" ON public.partners;
DROP POLICY IF EXISTS "Tenant Isolation for Partners" ON public.partners; -- Drop the old conflicting policy

-- Create unified policies
CREATE POLICY "Users can view their company partners"
ON public.partners FOR SELECT
USING (company_id IN (
    SELECT company_id FROM public.profiles WHERE id = auth.uid()
    UNION
    SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()
));

CREATE POLICY "Users can insert their company partners"
ON public.partners FOR INSERT
WITH CHECK (company_id IN (
    SELECT company_id FROM public.profiles WHERE id = auth.uid()
    UNION
    SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()
));

CREATE POLICY "Users can update their company partners"
ON public.partners FOR UPDATE
USING (company_id IN (
    SELECT company_id FROM public.profiles WHERE id = auth.uid()
    UNION
    SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()
));
