-- 1. FIX user_companies RLS
ALTER TABLE IF EXISTS public.user_companies ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view their own company links" ON public.user_companies;
CREATE POLICY "Users can view their own company links" 
ON public.user_companies FOR SELECT 
USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can create company links" ON public.user_companies;
CREATE POLICY "Users can create company links" 
ON public.user_companies FOR INSERT 
WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update their own company links" ON public.user_companies;
CREATE POLICY "Users can update their own company links" 
ON public.user_companies FOR UPDATE 
USING (auth.uid() = user_id);

-- 2. FIX companies RLS
ALTER TABLE IF EXISTS public.companies ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Company members can view company details" ON public.companies;
CREATE POLICY "Company members can view company details" 
ON public.companies FOR SELECT 
USING (
    EXISTS (
        SELECT 1 FROM public.user_companies 
        WHERE user_companies.company_id = companies.id 
        AND user_companies.user_id = auth.uid()
    )
);

DROP POLICY IF EXISTS "Users can create companies" ON public.companies;
CREATE POLICY "Users can create companies" 
ON public.companies FOR INSERT 
WITH CHECK (auth.uid() = owner_id);

DROP POLICY IF EXISTS "Owners can update companies" ON public.companies;
CREATE POLICY "Owners can update companies" 
ON public.companies FOR UPDATE 
USING (auth.uid() = owner_id);

-- 3. CREATE & SEED currencies table (Fixes 404)
CREATE TABLE IF NOT EXISTS public.currencies (
    code TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    name_ar TEXT NOT NULL,
    symbol TEXT,
    rate DECIMAL(10, 4) DEFAULT 1.0,
    is_active BOOLEAN DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Enable RLS for currencies (Public Read)
ALTER TABLE public.currencies ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public read access to currencies" ON public.currencies;
CREATE POLICY "Public read access to currencies" 
ON public.currencies FOR SELECT 
TO authenticated, anon
USING (true);

-- Seed Data
INSERT INTO public.currencies (code, name, name_ar, symbol, is_active)
VALUES 
    ('SAR', 'Saudi Riyal', 'ريال سعودي', 'ر.س', true),
    ('USD', 'US Dollar', 'دولار أمريكي', '$', true)
ON CONFLICT (code) DO UPDATE SET is_active = EXCLUDED.is_active;

-- 4. CREATE exchange_rates table (Fixes 404)
CREATE TABLE IF NOT EXISTS public.exchange_rates (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE,
    from_currency TEXT REFERENCES public.currencies(code),
    to_currency TEXT REFERENCES public.currencies(code),
    rate DECIMAL(20, 10) NOT NULL,
    date DATE DEFAULT CURRENT_DATE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id)
);

-- Enable RLS for exchange_rates
ALTER TABLE public.exchange_rates ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Company members can view exchange rates" ON public.exchange_rates;
CREATE POLICY "Company members can view exchange rates" 
ON public.exchange_rates FOR SELECT 
USING (
    EXISTS (
        SELECT 1 FROM public.user_companies 
        WHERE user_companies.company_id = exchange_rates.company_id 
        AND user_companies.user_id = auth.uid()
    )
);

DROP POLICY IF EXISTS "Company members can manage exchange rates" ON public.exchange_rates;
CREATE POLICY "Company members can manage exchange rates" 
ON public.exchange_rates FOR ALL 
USING (
    EXISTS (
        SELECT 1 FROM public.user_companies 
        WHERE user_companies.company_id = exchange_rates.company_id 
        AND user_companies.user_id = auth.uid()
    )
);

-- 5. FIX products RLS (Double check)
-- Ensure column exists first to avoid RLS errors if we wanted to use it
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS created_by UUID REFERENCES auth.users(id);

ALTER TABLE IF EXISTS public.products ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Company members can view products" ON public.products;
CREATE POLICY "Company members can view products" 
ON public.products FOR SELECT 
USING (
    EXISTS (
        SELECT 1 FROM public.user_companies 
        WHERE user_companies.company_id = products.company_id 
        AND user_companies.user_id = auth.uid()
    )
    -- Removed fallback to created_by to avoid issues if column populating fails
);

DROP POLICY IF EXISTS "Company members can manage products" ON public.products;
CREATE POLICY "Company members can manage products" 
ON public.products FOR ALL 
USING (
    EXISTS (
        SELECT 1 FROM public.user_companies 
        WHERE user_companies.company_id = products.company_id 
        AND user_companies.user_id = auth.uid()
    )
);

-- 5. FIX profiles RLS (If needed)
ALTER TABLE IF EXISTS public.profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own profile" ON public.profiles;
CREATE POLICY "Users can view own profile" 
ON public.profiles FOR SELECT 
USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update own profile" ON public.profiles;
CREATE POLICY "Users can update own profile" 
ON public.profiles FOR UPDATE 
USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can insert own profile" ON public.profiles;
CREATE POLICY "Users can insert own profile" 
ON public.profiles FOR INSERT 
WITH CHECK (auth.uid() = id);
