-- =====================================================
-- FIX: ADD 'name' COLUMNS AS ALIASES FOR 'name_ar'
-- This fixes frontend queries that expect 'name' column
-- Run after complete_schema_v2.sql
-- Date: 2026-01-25
-- =====================================================

-- Partners table
ALTER TABLE partners ADD COLUMN IF NOT EXISTS name TEXT GENERATED ALWAYS AS (name_ar) STORED;

-- Warehouses table  
ALTER TABLE warehouses ADD COLUMN IF NOT EXISTS name TEXT GENERATED ALWAYS AS (name_ar) STORED;

-- Branches table
ALTER TABLE branches ADD COLUMN IF NOT EXISTS name TEXT GENERATED ALWAYS AS (name_ar) STORED;

-- Products table
ALTER TABLE products ADD COLUMN IF NOT EXISTS name TEXT GENERATED ALWAYS AS (name_ar) STORED;

-- Categories table
ALTER TABLE categories ADD COLUMN IF NOT EXISTS name TEXT GENERATED ALWAYS AS (name_ar) STORED;

-- Accounts table
ALTER TABLE accounts ADD COLUMN IF NOT EXISTS name TEXT GENERATED ALWAYS AS (name_ar) STORED;

-- Units table
ALTER TABLE units ADD COLUMN IF NOT EXISTS name TEXT GENERATED ALWAYS AS (name_ar) STORED;

-- Companies table
ALTER TABLE companies ADD COLUMN IF NOT EXISTS name TEXT GENERATED ALWAYS AS (name_ar) STORED;

-- Currencies table
ALTER TABLE currencies ADD COLUMN IF NOT EXISTS name TEXT GENERATED ALWAYS AS (name_ar) STORED;

-- =====================================================
-- ADD user_companies COLUMNS IF MISSING
-- =====================================================

ALTER TABLE user_companies ADD COLUMN IF NOT EXISTS is_owner BOOLEAN DEFAULT false;
ALTER TABLE user_companies ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT true;
UPDATE user_companies SET is_owner = (role = 'owner'), is_active = true WHERE is_owner IS NULL;

-- =====================================================
-- ADD exchange_rates TABLE IF NOT EXISTS
-- =====================================================

CREATE TABLE IF NOT EXISTS exchange_rates (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    from_currency TEXT NOT NULL DEFAULT 'SAR',
    to_currency TEXT NOT NULL,
    rate NUMERIC(18, 6) NOT NULL,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    source TEXT DEFAULT 'manual',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(company_id, from_currency, to_currency, date)
);

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'exchange_rates' AND policyname = 'exchange_rates_select') THEN
        ALTER TABLE exchange_rates ENABLE ROW LEVEL SECURITY;
        CREATE POLICY "exchange_rates_select" ON exchange_rates FOR SELECT 
            USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())));
        CREATE POLICY "exchange_rates_insert" ON exchange_rates FOR INSERT 
            WITH CHECK (company_id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())));
        CREATE POLICY "exchange_rates_update" ON exchange_rates FOR UPDATE 
            USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())));
        CREATE POLICY "exchange_rates_delete" ON exchange_rates FOR DELETE 
            USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = (SELECT auth.uid())));
    END IF;
END $$;

-- =====================================================
-- DONE
-- =====================================================

SELECT '✅ All fixes applied: name columns added, user_companies fixed, exchange_rates created.' as status;
