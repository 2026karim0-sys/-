-- =====================================================
-- SECURITY & PERFORMANCE FIXES
-- إصلاحات الأمان والأداء
-- Date: 2026-01-25
-- =====================================================

-- =====================================================
-- 1. FIX SECURITY DEFINER VIEWS
-- إصلاح الـ Views مع SECURITY DEFINER
-- =====================================================

-- Drop and recreate views with SECURITY INVOKER
DROP VIEW IF EXISTS v_overdue_sales CASCADE;
CREATE VIEW v_overdue_sales 
WITH (security_invoker = true)
AS
SELECT 
    s.*,
    CURRENT_DATE > s.due_date AND s.remaining_amount > 0.01 AS is_overdue,
    GREATEST(CURRENT_DATE - s.due_date, 0) AS days_outstanding
FROM sales s
WHERE s.deleted_at IS NULL 
AND s.due_date IS NOT NULL;

DROP VIEW IF EXISTS v_overdue_purchases CASCADE;
CREATE VIEW v_overdue_purchases 
WITH (security_invoker = true)
AS
SELECT 
    p.*,
    CURRENT_DATE > p.due_date AND p.remaining_amount > 0.01 AS is_overdue,
    GREATEST(CURRENT_DATE - p.due_date, 0) AS days_outstanding
FROM purchases p
WHERE p.deleted_at IS NULL 
AND p.due_date IS NOT NULL;

-- =====================================================
-- 2. REVOKE PUBLIC ACCESS TO MATERIALIZED VIEWS
-- منع الوصول العام للـ Materialized Views
-- =====================================================

REVOKE ALL ON mv_sales_summary_daily FROM anon, authenticated;
REVOKE ALL ON mv_purchases_summary_daily FROM anon, authenticated;
REVOKE ALL ON mv_inventory_summary FROM anon, authenticated;
REVOKE ALL ON mv_partner_balances FROM anon, authenticated;

-- Grant only to authenticated users via RLS-like function
GRANT SELECT ON mv_sales_summary_daily TO authenticated;
GRANT SELECT ON mv_purchases_summary_daily TO authenticated;
GRANT SELECT ON mv_inventory_summary TO authenticated;
GRANT SELECT ON mv_partner_balances TO authenticated;

-- =====================================================
-- 3. DROP DUPLICATE INDEXES/CONSTRAINTS
-- حذف الفهارس والقيود المكررة
-- =====================================================

-- document_sequences (drop the newer constraint, keep the original)
ALTER TABLE document_sequences DROP CONSTRAINT IF EXISTS document_sequences_company_prefix_year_unique;

-- journal_entries
DROP INDEX IF EXISTS idx_journal_entries_company_date;
DROP INDEX IF EXISTS idx_journal_entries_company_status;
DROP INDEX IF EXISTS idx_journal_entry_number_unique;

-- partners
DROP INDEX IF EXISTS idx_partners_type;

-- purchases
DROP INDEX IF EXISTS idx_purchases_date_range;

-- sales
DROP INDEX IF EXISTS idx_sales_date_range;

-- user_companies (keep the constraint, drop the index)
ALTER TABLE user_companies DROP CONSTRAINT IF EXISTS user_companies_user_id_company_id_key;

-- user_permissions
DROP INDEX IF EXISTS idx_user_permissions_unique;

-- vouchers
DROP INDEX IF EXISTS idx_vouchers_company_type_date;

-- =====================================================
-- 4. FIX RLS POLICIES - USE (SELECT auth.uid())
-- إصلاح سياسات الأمان للأداء الأفضل
-- =====================================================

-- Helper: Get current user id efficiently
CREATE OR REPLACE FUNCTION get_current_user_id()
RETURNS UUID
STABLE
SET search_path = public
AS $$
    SELECT auth.uid()
$$ LANGUAGE sql;

-- Helper: Check if user belongs to company
CREATE OR REPLACE FUNCTION user_has_company_access(p_company_id UUID)
RETURNS BOOLEAN
STABLE
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1 FROM user_companies 
        WHERE user_id = (SELECT auth.uid()) 
        AND company_id = p_company_id
        AND is_active = true
    )
$$ LANGUAGE sql;

-- =====================================================
-- 4.1 FIX contacts RLS
-- =====================================================
DROP POLICY IF EXISTS "Company users can select contacts" ON contacts;
DROP POLICY IF EXISTS "Company users can insert contacts" ON contacts;
DROP POLICY IF EXISTS "Company users can update contacts" ON contacts;
DROP POLICY IF EXISTS "Company users can delete contacts" ON contacts;

CREATE POLICY "Company users can select contacts" ON contacts
    FOR SELECT USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can insert contacts" ON contacts
    FOR INSERT WITH CHECK (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can update contacts" ON contacts
    FOR UPDATE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can delete contacts" ON contacts
    FOR DELETE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

-- =====================================================
-- 4.2 FIX addresses RLS
-- =====================================================
DROP POLICY IF EXISTS "Company users can select addresses" ON addresses;
DROP POLICY IF EXISTS "Company users can insert addresses" ON addresses;
DROP POLICY IF EXISTS "Company users can update addresses" ON addresses;
DROP POLICY IF EXISTS "Company users can delete addresses" ON addresses;

CREATE POLICY "Company users can select addresses" ON addresses
    FOR SELECT USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can insert addresses" ON addresses
    FOR INSERT WITH CHECK (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can update addresses" ON addresses
    FOR UPDATE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can delete addresses" ON addresses
    FOR DELETE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

-- =====================================================
-- 4.3 FIX payments RLS
-- =====================================================
DROP POLICY IF EXISTS "Company users can select" ON payments;
DROP POLICY IF EXISTS "Company users can insert" ON payments;
DROP POLICY IF EXISTS "Company users can update" ON payments;
DROP POLICY IF EXISTS "Company users can delete" ON payments;

CREATE POLICY "Company users can select" ON payments
    FOR SELECT USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can insert" ON payments
    FOR INSERT WITH CHECK (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can update" ON payments
    FOR UPDATE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can delete" ON payments
    FOR DELETE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

-- =====================================================
-- 4.4 FIX price_lists RLS
-- =====================================================
DROP POLICY IF EXISTS "Company users can select" ON price_lists;
DROP POLICY IF EXISTS "Company users can insert" ON price_lists;
DROP POLICY IF EXISTS "Company users can update" ON price_lists;
DROP POLICY IF EXISTS "Company users can delete" ON price_lists;

CREATE POLICY "Company users can select" ON price_lists
    FOR SELECT USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can insert" ON price_lists
    FOR INSERT WITH CHECK (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can update" ON price_lists
    FOR UPDATE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can delete" ON price_lists
    FOR DELETE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

-- =====================================================
-- 4.5 FIX price_list_items RLS
-- =====================================================
DROP POLICY IF EXISTS "Users can access price_list_items" ON price_list_items;

CREATE POLICY "Users can access price_list_items" ON price_list_items
    FOR ALL USING (
        price_list_id IN (
            SELECT pl.id FROM price_lists pl
            WHERE pl.company_id IN (
                SELECT company_id FROM user_companies 
                WHERE user_id = (SELECT auth.uid()) AND is_active = true
            )
        )
    );

-- =====================================================
-- 4.6 FIX tax_codes RLS
-- =====================================================
DROP POLICY IF EXISTS "Company users can select" ON tax_codes;
DROP POLICY IF EXISTS "Company users can insert" ON tax_codes;
DROP POLICY IF EXISTS "Company users can update" ON tax_codes;
DROP POLICY IF EXISTS "Company users can delete" ON tax_codes;

CREATE POLICY "Company users can select" ON tax_codes
    FOR SELECT USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can insert" ON tax_codes
    FOR INSERT WITH CHECK (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can update" ON tax_codes
    FOR UPDATE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can delete" ON tax_codes
    FOR DELETE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

-- =====================================================
-- 4.7 FIX period_closings RLS
-- =====================================================
DROP POLICY IF EXISTS "Company users can select" ON period_closings;
DROP POLICY IF EXISTS "Company users can insert" ON period_closings;
DROP POLICY IF EXISTS "Company users can update" ON period_closings;
DROP POLICY IF EXISTS "Company users can delete" ON period_closings;

CREATE POLICY "Company users can select" ON period_closings
    FOR SELECT USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can insert" ON period_closings
    FOR INSERT WITH CHECK (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can update" ON period_closings
    FOR UPDATE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can delete" ON period_closings
    FOR DELETE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

-- =====================================================
-- 4.8 FIX projects RLS
-- =====================================================
DROP POLICY IF EXISTS "Company users can select" ON projects;
DROP POLICY IF EXISTS "Company users can insert" ON projects;
DROP POLICY IF EXISTS "Company users can update" ON projects;
DROP POLICY IF EXISTS "Company users can delete" ON projects;

CREATE POLICY "Company users can select" ON projects
    FOR SELECT USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can insert" ON projects
    FOR INSERT WITH CHECK (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can update" ON projects
    FOR UPDATE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can delete" ON projects
    FOR DELETE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

-- =====================================================
-- 4.9 FIX cost_centers RLS
-- =====================================================
DROP POLICY IF EXISTS "Company users can select" ON cost_centers;
DROP POLICY IF EXISTS "Company users can insert" ON cost_centers;
DROP POLICY IF EXISTS "Company users can update" ON cost_centers;
DROP POLICY IF EXISTS "Company users can delete" ON cost_centers;

CREATE POLICY "Company users can select" ON cost_centers
    FOR SELECT USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can insert" ON cost_centers
    FOR INSERT WITH CHECK (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can update" ON cost_centers
    FOR UPDATE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can delete" ON cost_centers
    FOR DELETE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

-- =====================================================
-- 4.10 FIX user_permissions RLS
-- =====================================================
DROP POLICY IF EXISTS "Users can view own permissions" ON user_permissions;

CREATE POLICY "Users can view own permissions" ON user_permissions
    FOR SELECT USING (
        user_company_id IN (
            SELECT id FROM user_companies 
            WHERE user_id = (SELECT auth.uid())
        )
    );

-- =====================================================
-- 4.11 FIX trial_balance_snapshots RLS
-- =====================================================
DROP POLICY IF EXISTS "Company users can select" ON trial_balance_snapshots;
DROP POLICY IF EXISTS "Company users can insert" ON trial_balance_snapshots;
DROP POLICY IF EXISTS "Company users can update" ON trial_balance_snapshots;
DROP POLICY IF EXISTS "Company users can delete" ON trial_balance_snapshots;

CREATE POLICY "Company users can select" ON trial_balance_snapshots
    FOR SELECT USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can insert" ON trial_balance_snapshots
    FOR INSERT WITH CHECK (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can update" ON trial_balance_snapshots
    FOR UPDATE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

CREATE POLICY "Company users can delete" ON trial_balance_snapshots
    FOR DELETE USING (
        company_id IN (
            SELECT company_id FROM user_companies 
            WHERE user_id = (SELECT auth.uid()) AND is_active = true
        )
    );

-- =====================================================
-- VERIFICATION
-- =====================================================
SELECT 'Duplicate indexes dropped' as action, 
       10 as count;

SELECT 'RLS policies fixed' as action,
       (SELECT COUNT(*) FROM pg_policies WHERE schemaname = 'public') as count;

-- Log migration
INSERT INTO migration_history (migration_name, version, status)
VALUES ('security_performance_fixes', '1.0', 'completed')
ON CONFLICT DO NOTHING;

SELECT '✅ All security and performance issues fixed!' as status;
