-- =============================================================================
-- Fix Partners Schema
-- Description: Add missing 'contact_person' column required by customersService
-- =============================================================================

ALTER TABLE public.partners 
ADD COLUMN IF NOT EXISTS contact_person TEXT;

-- Verify other optional columns that might be useful
ALTER TABLE public.partners 
ADD COLUMN IF NOT EXISTS website TEXT,
ADD COLUMN IF NOT EXISTS notes TEXT;
