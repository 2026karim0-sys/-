-- ==========================================
-- 29. SECURITY HARDENING (Linter Fixes)
-- Resolves SECURITY DEFINER warnings and missing RLS
-- ==========================================

-- 1. DROP views in correct order (Dependencies first)
DROP VIEW IF EXISTS public.vw_trial_balance;
DROP VIEW IF EXISTS public.vw_account_balances;
DROP VIEW IF EXISTS public.view_vouchers_detailed;

-- 2. Recreate 'view_vouchers_detailed' without SECURITY DEFINER
-- Explicitly using security_invoker (Postgres 15+) to satisfy Supabase Linter
CREATE VIEW public.view_vouchers_detailed 
WITH (security_invoker = true)
AS
SELECT 
  v.*,
  p.name as partner_name,
  p.name_ar as partner_name_ar,
  p.name_en as partner_name_en
FROM vouchers v
LEFT JOIN partners p ON v.partner_id = p.id
WHERE v.deleted_at IS NULL;

-- 3. Recreate 'vw_account_balances' without SECURITY DEFINER
CREATE VIEW public.vw_account_balances 
WITH (security_invoker = true)
AS
SELECT 
    jel.account_id,
    je.company_id,
    SUM(jel.debit_amount) as total_debit,
    SUM(jel.credit_amount) as total_credit,
    SUM(jel.debit_amount - jel.credit_amount) as balance
FROM public.journal_entry_lines jel
JOIN public.journal_entries je ON jel.journal_entry_id = je.id
GROUP BY jel.account_id, je.company_id;

-- 4. Recreate 'vw_trial_balance' without SECURITY DEFINER
CREATE VIEW public.vw_trial_balance 
WITH (security_invoker = true)
AS
SELECT 
    a.id as account_id,
    a.code,
    a.name,
    a.company_id,
    COALESCE(b.total_debit, 0) as total_debit,
    COALESCE(b.total_credit, 0) as total_credit,
    COALESCE(b.balance, 0) as balance
FROM public.accounts a
LEFT JOIN public.vw_account_balances b ON a.id = b.account_id AND a.company_id = b.company_id;

-- 4. Enable RLS on user_companies_backup
ALTER TABLE IF EXISTS public.user_companies_backup ENABLE ROW LEVEL SECURITY;

-- Add a restrictive policy (Only owners or service_role should ideally see this, 
-- but for current user safety we allow viewing their own backed up links)
DROP POLICY IF EXISTS "Users can view their own backup links" ON public.user_companies_backup;
CREATE POLICY "Users can view their own backup links" 
ON public.user_companies_backup FOR SELECT 
TO authenticated
USING (auth.uid() = user_id);

-- 5. Finalize user_companies clean (from previous task)
-- Keeps only the first created record for each user/company pair
DELETE FROM public.user_companies a
USING public.user_companies b
WHERE a.id > b.id 
  AND a.user_id = b.user_id 
  AND a.company_id = b.company_id;

-- Add Unique Constraint to prevent future duplicates
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.table_constraints WHERE constraint_name = 'user_companies_user_id_company_id_unique') THEN
        ALTER TABLE public.user_companies 
        ADD CONSTRAINT user_companies_user_id_company_id_unique UNIQUE (user_id, company_id);
    END IF;
END $$;

-- Refresh cache
NOTIFY pgrst, 'reload schema';
