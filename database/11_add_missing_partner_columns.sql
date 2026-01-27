-- ==========================================
-- 11. ADD MISSING PARTNER COLUMNS
-- ==========================================
-- This script ensures that the 'partners' table has all the necessary columns
-- required by the latest application code, preventing 400 Bad Request errors.

DO $$
BEGIN
    -- 1. name_ar
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'name_ar') THEN
        ALTER TABLE public.partners ADD COLUMN name_ar TEXT;
    END IF;

    -- 2. tax_number
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'tax_number') THEN
        ALTER TABLE public.partners ADD COLUMN tax_number TEXT;
    END IF;

    -- 3. commercial_register
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'commercial_register') THEN
        ALTER TABLE public.partners ADD COLUMN commercial_register TEXT;
    END IF;

    -- 4. credit_limit
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'credit_limit') THEN
        ALTER TABLE public.partners ADD COLUMN credit_limit DECIMAL(20, 2) DEFAULT 0;
    END IF;

    -- 5. current_balance
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'current_balance') THEN
        ALTER TABLE public.partners ADD COLUMN current_balance DECIMAL(20, 2) DEFAULT 0;
        -- Update existing rows to have 0 balance if null
        UPDATE public.partners SET current_balance = 0 WHERE current_balance IS NULL;
    END IF;

    -- 6. payment_terms
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'payment_terms') THEN
        ALTER TABLE public.partners ADD COLUMN payment_terms INTEGER DEFAULT 0;
    END IF;

    -- 7. Ensure type check constraint includes 'both' if not already
    -- Note: Changing CHECK constraints safely is complex, usually we just drop and re-add if needed.
    -- Here we assume 'type' column exists. If strictly missing, add it.
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'partners' AND column_name = 'type') THEN
        ALTER TABLE public.partners ADD COLUMN type TEXT NOT NULL DEFAULT 'customer' CHECK (type IN ('customer', 'supplier', 'both'));
    END IF;

END $$;
