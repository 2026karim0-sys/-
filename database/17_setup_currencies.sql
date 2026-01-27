-- ============================================================================
-- 17. SETUP CURRENCIES AND RATES
-- ============================================================================

-- 1. Create Currencies Table
CREATE TABLE IF NOT EXISTS public.currencies (
    code TEXT PRIMARY KEY,
    name_ar TEXT NOT NULL,
    name_en TEXT NOT NULL,
    symbol TEXT,
    decimal_places INTEGER DEFAULT 2,
    is_active BOOLEAN DEFAULT true,
    is_base BOOLEAN DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Ensure columns exist (if table already existed)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'currencies' AND column_name = 'name') THEN
        ALTER TABLE public.currencies ADD COLUMN name TEXT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'currencies' AND column_name = 'name_en') THEN
        ALTER TABLE public.currencies ADD COLUMN name_en TEXT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'currencies' AND column_name = 'symbol') THEN
        ALTER TABLE public.currencies ADD COLUMN symbol TEXT;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'currencies' AND column_name = 'is_base') THEN
        ALTER TABLE public.currencies ADD COLUMN is_base BOOLEAN DEFAULT false;
    END IF;
END $$;

ALTER TABLE public.currencies ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public read currencies" ON public.currencies;
CREATE POLICY "Public read currencies" ON public.currencies FOR SELECT USING (true);

-- 2. Create Exchange Rates Table
CREATE TABLE IF NOT EXISTS public.exchange_rates (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    from_currency TEXT REFERENCES public.currencies(code) NOT NULL,
    to_currency TEXT REFERENCES public.currencies(code) NOT NULL,
    rate DECIMAL(20, 6) NOT NULL,
    valid_from DATE DEFAULT CURRENT_DATE,
    created_by UUID REFERENCES auth.users(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Ensure columns exist for exchange_rates (if table already existed)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'exchange_rates' AND column_name = 'valid_from') THEN
        ALTER TABLE public.exchange_rates ADD COLUMN valid_from DATE DEFAULT CURRENT_DATE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'exchange_rates' AND column_name = 'created_by') THEN
        ALTER TABLE public.exchange_rates ADD COLUMN created_by UUID REFERENCES auth.users(id);
    END IF;
END $$;

ALTER TABLE public.exchange_rates ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view company rates" ON public.exchange_rates;
CREATE POLICY "Users can view company rates" ON public.exchange_rates
    FOR SELECT USING (company_id IN (
        SELECT company_id FROM public.profiles WHERE id = auth.uid()
        UNION
        SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()
    ));

DROP POLICY IF EXISTS "Users can insert company rates" ON public.exchange_rates;
CREATE POLICY "Users can insert company rates" ON public.exchange_rates
    FOR INSERT WITH CHECK (company_id IN (
        SELECT company_id FROM public.profiles WHERE id = auth.uid()
        UNION
        SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()
    ));

-- 3. Insert Standard Currencies
-- Note: 'name' column might exist in older schema versions and be Not Null.
INSERT INTO public.currencies (code, name, name_ar, name_en, symbol, is_base) VALUES
('SAR', 'Saudi Riyal', 'الريال السعودي', 'Saudi Riyal', 'ر.س', true),
('YER', 'Yemeni Rial', 'الريال اليمني', 'Yemeni Rial', 'ر.ي', false),
('OMR', 'Omani Rial', 'الريال العماني', 'Omani Rial', 'ر.ع', false),
('USD', 'US Dollar', 'الدولار الأمريكي', 'US Dollar', '$', false),
('CNY', 'Chinese Yuan', 'الين الصيني', 'Chinese Yuan', '¥', false)
ON CONFLICT (code) DO UPDATE SET 
    name = EXCLUDED.name,
    name_ar = EXCLUDED.name_ar,
    name_en = EXCLUDED.name_en;

-- 4. Insert Initial Exchange Rates for ALL active companies (as a seed)
-- CAUTION: This loop inserts default rates for all companies found.
-- Adjust rates as requested: 
-- 1 SAR = 430 YER (So YER to SAR = 1/430?) 
-- User said: "Yemeni Rial ... 430 vs Saudi". Usually means 1000 SAR = 430,000 YER? Or 1 SAR = 430 YER.
-- Let's assume the user wants to record `1 SAR = 430 YER`.
-- And `1 USD = 3.9 SAR`.

DO $$
DECLARE
    r_company RECORD;
BEGIN
    FOR r_company IN SELECT id FROM public.companies WHERE is_active = true
    LOOP
        -- RATE: USD -> SAR (3.9)
        INSERT INTO public.exchange_rates (company_id, from_currency, to_currency, rate, valid_from)
        VALUES (r_company.id, 'USD', 'SAR', 3.9, CURRENT_DATE);

        -- RATE: SAR -> YER (430)
        INSERT INTO public.exchange_rates (company_id, from_currency, to_currency, rate, valid_from)
        VALUES (r_company.id, 'SAR', 'YER', 430, CURRENT_DATE);
        
        -- Inverse Rates (Computed)
        -- SAR -> USD (1/3.9)
        INSERT INTO public.exchange_rates (company_id, from_currency, to_currency, rate, valid_from)
        VALUES (r_company.id, 'SAR', 'USD', 1.0/3.9, CURRENT_DATE);

        -- YER -> SAR (1/430)
        INSERT INTO public.exchange_rates (company_id, from_currency, to_currency, rate, valid_from)
        VALUES (r_company.id, 'YER', 'SAR', 1.0/430.0, CURRENT_DATE);

        -- OMR and CNY (Placeholders or standard approximate rates?)
        -- 1 OMR ~ 9.75 SAR
        INSERT INTO public.exchange_rates (company_id, from_currency, to_currency, rate, valid_from)
        VALUES (r_company.id, 'OMR', 'SAR', 9.75, CURRENT_DATE);
        
        -- 1 CNY ~ 0.52 SAR
        INSERT INTO public.exchange_rates (company_id, from_currency, to_currency, rate, valid_from)
        VALUES (r_company.id, 'CNY', 'SAR', 0.52, CURRENT_DATE);

    END LOOP;
END $$;
