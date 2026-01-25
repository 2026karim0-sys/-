-- Optimize RLS policies to prevent re-evaluation of auth.uid() for every row
-- Replaces auth.uid() with (select auth.uid())

-- 1. PROFILES
DROP POLICY IF EXISTS "profiles_select_own" ON public.profiles;
CREATE POLICY "profiles_select_own" ON public.profiles
  FOR SELECT USING ((SELECT auth.uid()) = auth_user_id);

DROP POLICY IF EXISTS "profiles_update_own" ON public.profiles;
CREATE POLICY "profiles_update_own" ON public.profiles
  FOR UPDATE USING ((SELECT auth.uid()) = auth_user_id);

DROP POLICY IF EXISTS "profiles_insert_auth" ON public.profiles;
CREATE POLICY "profiles_insert_auth" ON public.profiles
  FOR INSERT WITH CHECK ((SELECT auth.uid()) = auth_user_id);

-- 2. COMPANIES
DROP POLICY IF EXISTS "companies_select_member" ON public.companies;
CREATE POLICY "companies_select_member" ON public.companies
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.user_companies uc
      WHERE uc.company_id = companies.id
        AND uc.user_id = (SELECT auth.uid())
        AND uc.is_active = true
    )
  );

DROP POLICY IF EXISTS "companies_insert_owner" ON public.companies;
CREATE POLICY "companies_insert_owner" ON public.companies
  FOR INSERT WITH CHECK (
    EXISTS (SELECT 1 FROM public.profiles WHERE auth_user_id = (SELECT auth.uid()))
  );

DROP POLICY IF EXISTS "companies_update_owner" ON public.companies;
CREATE POLICY "companies_update_owner" ON public.companies
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.user_companies uc
      WHERE uc.company_id = companies.id
        AND uc.user_id = (SELECT auth.uid())
        AND uc.is_owner = true
        AND uc.is_active = true
    )
  );

-- 3. BRANCHES
DROP POLICY IF EXISTS "branches_select_company_member" ON public.branches;
CREATE POLICY "branches_select_company_member" ON public.branches
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.user_companies uc
      WHERE uc.company_id = branches.company_id
        AND uc.user_id = (SELECT auth.uid())
        AND uc.is_active = true
    )
  );

DROP POLICY IF EXISTS "branches_insert_company_admin" ON public.branches;
CREATE POLICY "branches_insert_company_admin" ON public.branches
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.user_companies uc
      WHERE uc.company_id = branches.company_id
        AND uc.user_id = (SELECT auth.uid())
        AND (uc.is_owner = true OR uc.role_id IN (
          SELECT id FROM public.roles 
          WHERE company_id = branches.company_id 
          AND permissions->'settings' @> '[\"edit\"]'
        ))
        AND uc.is_active = true
    )
  );

DROP POLICY IF EXISTS "branches_update_company_admin" ON public.branches;
CREATE POLICY "branches_update_company_admin" ON public.branches
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.user_companies uc
      WHERE uc.company_id = branches.company_id
        AND uc.user_id = (SELECT auth.uid())
        AND (uc.is_owner = true OR uc.role_id IN (
          SELECT id FROM public.roles 
          WHERE company_id = branches.company_id 
          AND permissions->'settings' @> '[\"edit\"]'
        ))
        AND uc.is_active = true
    )
  );

-- 4. ROLES
DROP POLICY IF EXISTS "roles_select_company_member" ON public.roles;
CREATE POLICY "roles_select_company_member" ON public.roles
  FOR SELECT USING (
    company_id IS NULL
    OR EXISTS (
      SELECT 1 FROM public.user_companies uc
      WHERE uc.company_id = roles.company_id
        AND uc.user_id = (SELECT auth.uid())
        AND uc.is_active = true
    )
  );

DROP POLICY IF EXISTS "roles_insert_company_owner" ON public.roles;
CREATE POLICY "roles_insert_company_owner" ON public.roles
  FOR INSERT WITH CHECK (
    company_id IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM public.user_companies uc
      WHERE uc.company_id = roles.company_id
        AND uc.user_id = (SELECT auth.uid())
        AND uc.is_owner = true
        AND uc.is_active = true
    )
  );

DROP POLICY IF EXISTS "roles_update_company_owner" ON public.roles;
CREATE POLICY "roles_update_company_owner" ON public.roles
  FOR UPDATE USING (
    company_id IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM public.user_companies uc
      WHERE uc.company_id = roles.company_id
        AND uc.user_id = (SELECT auth.uid())
        AND uc.is_owner = true
        AND uc.is_active = true
    )
  );

-- 5. USER_COMPANIES
DROP POLICY IF EXISTS "user_companies_select_own" ON public.user_companies;
CREATE POLICY "user_companies_select_own" ON public.user_companies
  FOR SELECT USING (
    user_id = (SELECT auth.uid())
    OR EXISTS (
      SELECT 1 FROM public.user_companies uc2
      WHERE uc2.company_id = user_companies.company_id
        AND uc2.user_id = (SELECT auth.uid())
        AND uc2.is_owner = true
        AND uc2.is_active = true
    )
  );

DROP POLICY IF EXISTS "user_companies_insert_owner" ON public.user_companies;
CREATE POLICY "user_companies_insert_owner" ON public.user_companies
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.user_companies uc
      WHERE uc.company_id = user_companies.company_id
        AND uc.user_id = (SELECT auth.uid())
        AND uc.is_owner = true
        AND uc.is_active = true
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.user_companies uc2
      WHERE uc2.user_id = user_companies.user_id
        AND uc2.company_id = user_companies.company_id
        AND uc2.is_active = true
    )
  );

DROP POLICY IF EXISTS "user_companies_update_owner" ON public.user_companies;
CREATE POLICY "user_companies_update_owner" ON public.user_companies
  FOR UPDATE USING (
    EXISTS (
      SELECT 1 FROM public.user_companies uc
      WHERE uc.company_id = user_companies.company_id
        AND uc.user_id = (SELECT auth.uid())
        AND uc.is_owner = true
        AND uc.is_active = true
    )
  );
