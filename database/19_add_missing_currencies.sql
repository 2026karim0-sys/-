-- ============================================================================
-- 19. ENFORCE STRICT CURRENCY LIST
-- ============================================================================

-- 1. Ensure decimal_places column exists
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'currencies' AND column_name = 'decimal_places') THEN
        ALTER TABLE public.currencies ADD COLUMN decimal_places INTEGER DEFAULT 2;
    END IF;
END $$;

-- 2. Remove ANY currency that is NOT in the approved list
-- Approved: YER, SAR, USD, CNY, OMR
DELETE FROM public.exchange_rates 
WHERE from_currency NOT IN ('YER', 'SAR', 'USD', 'CNY', 'OMR')
   OR to_currency NOT IN ('YER', 'SAR', 'USD', 'CNY', 'OMR');

DELETE FROM public.currencies 
WHERE code NOT IN ('YER', 'SAR', 'USD', 'CNY', 'OMR');

-- 3. Ensure approved currencies exist (Upsert)
INSERT INTO public.currencies (code, name, name_ar, name_en, symbol, is_active, is_base, rate, decimal_places) VALUES
('YER', 'Yemeni Rial', 'الريال اليمني', 'Yemeni Rial', 'ر.ي', true, false, 1.0, 2),
('SAR', 'Saudi Riyal', 'الريال السعودي', 'Saudi Riyal', 'ر.س', true, true, 1.0, 2), -- Assuming SAR is base as per commonly used setup in this context, or user can change
('USD', 'US Dollar', 'الدولار الأمريكي', 'US Dollar', '$', true, false, 1.0, 2),
('CNY', 'Chinese Yuan', 'الين الصيني', 'Chinese Yuan', '¥', true, false, 1.0, 2),
('OMR', 'Omani Rial', 'الريال العماني', 'Omani Rial', 'ر.ع', true, false, 1.0, 3)
ON CONFLICT (code) DO UPDATE SET 
    name_ar = EXCLUDED.name_ar,
    name_en = EXCLUDED.name_en,
    symbol = EXCLUDED.symbol,
    is_active = EXCLUDED.is_active;

-- 3. Ensure basic exchange rates exist for these
DO $$
DECLARE
    r_company RECORD;
BEGIN
    FOR r_company IN SELECT id FROM public.companies WHERE is_active = true
    LOOP
        -- USD -> SAR (3.75 standard)
        INSERT INTO public.exchange_rates (company_id, from_currency, to_currency, rate, valid_from)
        VALUES (r_company.id, 'USD', 'SAR', 3.75, CURRENT_DATE)
        ON CONFLICT DO NOTHING;
        
        -- OMR -> SAR (Approx 9.75)
        INSERT INTO public.exchange_rates (company_id, from_currency, to_currency, rate, valid_from)
        VALUES (r_company.id, 'OMR', 'SAR', 9.75, CURRENT_DATE)
        ON CONFLICT DO NOTHING;
        
        -- CNY -> SAR (Approx 0.52)
        INSERT INTO public.exchange_rates (company_id, from_currency, to_currency, rate, valid_from)
        VALUES (r_company.id, 'CNY', 'SAR', 0.52, CURRENT_DATE)
        ON CONFLICT DO NOTHING;

        -- YER -> SAR (Variable, e.g. 1 SAR = ~430 YER => 1 YER = 0.0023 SAR)
        -- Placeholder
        INSERT INTO public.exchange_rates (company_id, from_currency, to_currency, rate, valid_from)
        VALUES (r_company.id, 'YER', 'SAR', 0.0023, CURRENT_DATE)
        ON CONFLICT DO NOTHING;

    END LOOP;
END $$;
