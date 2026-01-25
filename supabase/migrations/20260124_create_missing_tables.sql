-- =============================================================================
-- Migration: 20260124_create_missing_tables.sql
-- Description: إنشاء الجداول المفقودة (Notifications, Exchange Rates)
--             لحل مشاكل 404 في الواجهة الأمامية.
-- Author: Assistant
-- Date: 2026-01-24
-- =============================================================================

-- 1. Create Notifications Table (if not exists)
CREATE TABLE IF NOT EXISTS public.notifications (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    message TEXT,
    link TEXT,
    is_read BOOLEAN DEFAULT false,
    type TEXT DEFAULT 'info', -- info, success, warning, error
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Enable RLS for Notifications
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Users can view notifications for their company') THEN
        CREATE POLICY "Users can view notifications for their company" ON public.notifications
        FOR SELECT USING (
            company_id IN (SELECT company_id FROM public.user_companies WHERE user_id = auth.uid())
        );
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'Users can update their own notifications') THEN
        CREATE POLICY "Users can update their own notifications" ON public.notifications
        FOR UPDATE USING (
            company_id IN (SELECT company_id FROM public.user_companies WHERE user_id = auth.uid())
        );
    END IF;
END $$;


-- 2. Create Exchange Rates Table (if not exists)
CREATE TABLE IF NOT EXISTS public.exchange_rates (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    from_currency TEXT NOT NULL REFERENCES public.currencies(code),
    to_currency TEXT NOT NULL REFERENCES public.currencies(code),
    rate DECIMAL(20, 6) NOT NULL,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    created_by UUID REFERENCES public.profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    
    UNIQUE(company_id, from_currency, to_currency, date)
);

-- Enable RLS for Exchange Rates
ALTER TABLE public.exchange_rates ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE policyname = 'ExchangeRates_Access') THEN
        CREATE POLICY "ExchangeRates_Access" ON public.exchange_rates
        USING (company_id IN (SELECT company_id FROM public.user_companies WHERE user_id = auth.uid()));
    END IF;
END $$;
