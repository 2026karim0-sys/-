-- ==========================================
-- 25. TAX RATES SETUP
-- Estimated Time: 3-5 Minutes
-- ==========================================

DO $$ 
BEGIN
    RAISE NOTICE 'Starting migration: 25_tax_rates_setup';

    -- 1. Create Tax Rates Table
    CREATE TABLE IF NOT EXISTS public.tax_rates (
        id uuid NOT NULL DEFAULT uuid_generate_v4(),
        company_id uuid NOT NULL REFERENCES public.companies(id),
        name text NOT NULL,
        name_ar text,
        rate numeric NOT NULL CHECK (rate >= 0),
        is_active boolean DEFAULT true,
        is_default boolean DEFAULT false,
        created_at timestamp with time zone DEFAULT now(),
        updated_at timestamp with time zone DEFAULT now(),
        CONSTRAINT tax_rates_pkey PRIMARY KEY (id)
    );

    CREATE INDEX IF NOT EXISTS idx_tax_rates_company_id ON public.tax_rates(company_id);

    -- 2. Link to Core Tables
    -- Products
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'products' AND column_name = 'tax_rate_id') THEN
        ALTER TABLE public.products ADD COLUMN tax_rate_id uuid REFERENCES public.tax_rates(id);
    END IF;

    -- Sale Items
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'sale_items' AND column_name = 'tax_rate_id') THEN
        ALTER TABLE public.sale_items ADD COLUMN tax_rate_id uuid REFERENCES public.tax_rates(id);
    END IF;

    -- Purchase Items
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'purchase_items' AND column_name = 'tax_rate_id') THEN
        ALTER TABLE public.purchase_items ADD COLUMN tax_rate_id uuid REFERENCES public.tax_rates(id);
    END IF;

    -- 3. Initial Data Migration Pattern
    -- We can't insert a specific company_id here without context, 
    -- but we set up the structure.
    
    RAISE NOTICE 'Migration 25_tax_rates_setup completed successfully';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Migration 25_tax_rates_setup FAILED: %', SQLERRM;
    RAISE;
END $$;
