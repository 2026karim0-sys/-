-- COMPREHENSIVE REPAIR SCRIPT (Safe Trigger + RLS Fix + Security)

-- 1. RESTORE SAFE PROFILE TRIGGER
-- This ensures a profile is ALWAYS created when a user signs up, even if the RPC fails.
-- This acts as a fallback to prevent "broken" users.

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger AS $$
BEGIN
  INSERT INTO public.profiles (id, auth_user_id, email, full_name, status)
  VALUES (
    gen_random_uuid(),
    new.id,
    new.email,
    COALESCE(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name', new.email),
    'active'
  )
  ON CONFLICT (auth_user_id) DO NOTHING;
  RETURN new;
EXCEPTION WHEN OTHERS THEN
  -- Log warning but do not fail the registration
  RAISE WARNING 'Profile creation failed: %', SQLERRM;
  RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Re-attach the trigger
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();


-- 2. FIX RLS POLICIES (With Correct JSON Syntax)
-- This fixes the "token \" is invalid" error and improves performance.

-- Enable RLS on tables just in case
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.branches ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_companies ENABLE ROW LEVEL SECURITY;

-- 2.1 PROFILES
DROP POLICY IF EXISTS "profiles_select_own" ON public.profiles;
CREATE POLICY "profiles_select_own" ON public.profiles FOR SELECT USING ((SELECT auth.uid()) = auth_user_id);

DROP POLICY IF EXISTS "profiles_update_own" ON public.profiles;
CREATE POLICY "profiles_update_own" ON public.profiles FOR UPDATE USING ((SELECT auth.uid()) = auth_user_id);

DROP POLICY IF EXISTS "profiles_insert_auth" ON public.profiles;
CREATE POLICY "profiles_insert_auth" ON public.profiles FOR INSERT WITH CHECK ((SELECT auth.uid()) = auth_user_id);

-- 2.2 COMPANIES
DROP POLICY IF EXISTS "companies_select_member" ON public.companies;
CREATE POLICY "companies_select_member" ON public.companies FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.user_companies uc WHERE uc.company_id = companies.id AND uc.user_id = (SELECT auth.uid()))
);

DROP POLICY IF EXISTS "companies_insert_owner" ON public.companies;
CREATE POLICY "companies_insert_owner" ON public.companies FOR INSERT WITH CHECK (
  EXISTS (SELECT 1 FROM public.profiles WHERE auth_user_id = (SELECT auth.uid()))
);

DROP POLICY IF EXISTS "companies_update_owner" ON public.companies;
CREATE POLICY "companies_update_owner" ON public.companies FOR UPDATE USING (
  EXISTS (SELECT 1 FROM public.user_companies uc WHERE uc.company_id = companies.id AND uc.user_id = (SELECT auth.uid()) AND uc.is_owner = true)
);

-- 2.3 BRANCHES (Fixed JSON Syntax here)
DROP POLICY IF EXISTS "branches_select_company_member" ON public.branches;
CREATE POLICY "branches_select_company_member" ON public.branches FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.user_companies uc WHERE uc.company_id = branches.company_id AND uc.user_id = (SELECT auth.uid()))
);

DROP POLICY IF EXISTS "branches_insert_company_admin" ON public.branches;
CREATE POLICY "branches_insert_company_admin" ON public.branches FOR INSERT WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.user_companies uc
    WHERE uc.company_id = branches.company_id 
      AND uc.user_id = (SELECT auth.uid()) 
      AND (
        uc.is_owner = true 
        OR uc.role_id IN (SELECT id FROM public.roles WHERE company_id = branches.company_id AND permissions->'settings' @> '["edit"]')
      )
  )
);

DROP POLICY IF EXISTS "branches_update_company_admin" ON public.branches;
CREATE POLICY "branches_update_company_admin" ON public.branches FOR UPDATE USING (
  EXISTS (
    SELECT 1 FROM public.user_companies uc
    WHERE uc.company_id = branches.company_id 
      AND uc.user_id = (SELECT auth.uid()) 
      AND (
        uc.is_owner = true 
        OR uc.role_id IN (SELECT id FROM public.roles WHERE company_id = branches.company_id AND permissions->'settings' @> '["edit"]')
      )
  )
);

-- 2.4 ROLES
DROP POLICY IF EXISTS "roles_select_company_member" ON public.roles;
CREATE POLICY "roles_select_company_member" ON public.roles FOR SELECT USING (
  company_id IS NULL 
  OR EXISTS (SELECT 1 FROM public.user_companies uc WHERE uc.company_id = roles.company_id AND uc.user_id = (SELECT auth.uid()))
);

DROP POLICY IF EXISTS "roles_insert_company_owner" ON public.roles;
CREATE POLICY "roles_insert_company_owner" ON public.roles FOR INSERT WITH CHECK (
  company_id IS NOT NULL 
  AND EXISTS (SELECT 1 FROM public.user_companies uc WHERE uc.company_id = roles.company_id AND uc.user_id = (SELECT auth.uid()) AND uc.is_owner = true)
);

DROP POLICY IF EXISTS "roles_update_company_owner" ON public.roles;
CREATE POLICY "roles_update_company_owner" ON public.roles FOR UPDATE USING (
  company_id IS NOT NULL 
  AND EXISTS (SELECT 1 FROM public.user_companies uc WHERE uc.company_id = roles.company_id AND uc.user_id = (SELECT auth.uid()) AND uc.is_owner = true)
);

-- 2.5 USER_COMPANIES
DROP POLICY IF EXISTS "user_companies_select_own" ON public.user_companies;
CREATE POLICY "user_companies_select_own" ON public.user_companies FOR SELECT USING (
  user_id = (SELECT auth.uid()) 
  OR EXISTS (SELECT 1 FROM public.user_companies uc2 WHERE uc2.company_id = user_companies.company_id AND uc2.user_id = (SELECT auth.uid()) AND uc2.is_owner = true)
);

DROP POLICY IF EXISTS "user_companies_insert_owner" ON public.user_companies;
CREATE POLICY "user_companies_insert_owner" ON public.user_companies FOR INSERT WITH CHECK (
  EXISTS (SELECT 1 FROM public.user_companies uc WHERE uc.company_id = user_companies.company_id AND uc.user_id = (SELECT auth.uid()) AND uc.is_owner = true)
  AND NOT EXISTS (SELECT 1 FROM public.user_companies uc2 WHERE uc2.user_id = user_companies.user_id AND uc2.company_id = user_companies.company_id)
);

DROP POLICY IF EXISTS "user_companies_update_owner" ON public.user_companies;
CREATE POLICY "user_companies_update_owner" ON public.user_companies FOR UPDATE USING (
  EXISTS (SELECT 1 FROM public.user_companies uc WHERE uc.company_id = user_companies.company_id AND uc.user_id = (SELECT auth.uid()) AND uc.is_owner = true)
);


-- 3. SECURITY FIXES (Search Path)
ALTER FUNCTION public.register_new_company(TEXT, TEXT, TEXT) SET search_path = public, pg_catalog;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_proc p JOIN pg_namespace n ON p.pronamespace = n.oid 
        WHERE n.nspname = 'public' AND p.proname = 'update_updated_at'
    ) THEN
        ALTER FUNCTION public.update_updated_at() SET search_path = public, pg_catalog;
    END IF;
END $$;
