-- ==========================================
-- 42. DATABASE PERFORMANCE OPTIMIZATION (V2)
-- ==========================================

-- 1. DROP DUPLICATE CONSTRAINTS (Lint 0009)
ALTER TABLE public.accounts DROP CONSTRAINT IF EXISTS accounts_company_id_code_key;
ALTER TABLE public.products DROP CONSTRAINT IF EXISTS products_company_id_part_number_key;
ALTER TABLE public.user_companies DROP CONSTRAINT IF EXISTS user_companies_user_id_company_id_unique;

-- 2. CONSOLIDATE & OPTIMIZE RLS POLICIES (Lint 0003 & 0006)
-- Wrap auth.uid() in (SELECT auth.uid()) for InitPlan optimization.
-- Use single FOR ALL policies where possible to avoid Lint 0006.

-- A. COMPANIES
DROP POLICY IF EXISTS "Users can view their own company" ON public.companies;
DROP POLICY IF EXISTS "Company members can view company details" ON public.companies;
DROP POLICY IF EXISTS "Optimized Company Selection" ON public.companies;
DROP POLICY IF EXISTS "Users can update their own company" ON public.companies;
DROP POLICY IF EXISTS "Owners can update companies" ON public.companies;
DROP POLICY IF EXISTS "Optimized Company Update" ON public.companies;
DROP POLICY IF EXISTS "Users can create companies" ON public.companies;
DROP POLICY IF EXISTS "Optimized All Companies" ON public.companies;

CREATE POLICY "Optimized All Companies" ON public.companies
FOR ALL TO authenticated
USING (
    owner_id = (SELECT auth.uid()) 
    OR id IN (SELECT company_id FROM public.user_companies WHERE user_id = (SELECT auth.uid()))
)
WITH CHECK (owner_id = (SELECT auth.uid()));

-- B. PROFILES
DROP POLICY IF EXISTS "Users can view profiles in their company" ON public.profiles;
DROP POLICY IF EXISTS "Users can view own profile" ON public.profiles;
DROP POLICY IF EXISTS "Allow users to read profiles in same company" ON public.profiles;
DROP POLICY IF EXISTS "Allow users to read their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Optimized Profiles Selection" ON public.profiles;
DROP POLICY IF EXISTS "Users can update own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users can insert own profile" ON public.profiles;
DROP POLICY IF EXISTS "Optimized All Profiles" ON public.profiles;

CREATE POLICY "Optimized All Profiles" ON public.profiles
FOR ALL TO authenticated
USING (
    id = (SELECT auth.uid()) 
    OR company_id IN (SELECT company_id FROM public.user_companies WHERE user_id = (SELECT auth.uid()))
)
WITH CHECK (id = (SELECT auth.uid()));

-- C. EXCHANGE RATES
DROP POLICY IF EXISTS "Company members can view exchange rates" ON public.exchange_rates;
DROP POLICY IF EXISTS "Users can view company rates" ON public.exchange_rates;
DROP POLICY IF EXISTS "Tenant Isolation for Exchange Rates" ON public.exchange_rates;
DROP POLICY IF EXISTS "Optimized Exchange Rates Selection" ON public.exchange_rates;
DROP POLICY IF EXISTS "Company members can manage exchange rates" ON public.exchange_rates;
DROP POLICY IF EXISTS "Users can insert company rates" ON public.exchange_rates;
DROP POLICY IF EXISTS "Optimized Exchange Rates Management" ON public.exchange_rates;
DROP POLICY IF EXISTS "Optimized All Exchange Rates" ON public.exchange_rates;

CREATE POLICY "Optimized All Exchange Rates" ON public.exchange_rates
FOR ALL TO authenticated
USING (company_id IN (
    SELECT company_id FROM public.user_companies WHERE user_id = (SELECT auth.uid())
    UNION
    SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())
));

-- D. PRODUCTS
DROP POLICY IF EXISTS "Company members can view products" ON public.products;
DROP POLICY IF EXISTS "Tenant Isolation for Products" ON public.products;
DROP POLICY IF EXISTS "Optimized Products Selection" ON public.products;
DROP POLICY IF EXISTS "Company members can manage products" ON public.products;
DROP POLICY IF EXISTS "Optimized Products Management" ON public.products;
DROP POLICY IF EXISTS "Optimized All Products" ON public.products;

CREATE POLICY "Optimized All Products" ON public.products
FOR ALL TO authenticated
USING (company_id IN (
    SELECT company_id FROM public.user_companies WHERE user_id = (SELECT auth.uid())
    UNION
    SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())
));

-- E. PAYMENTS
DROP POLICY IF EXISTS "Tenant Isolation for Payments" ON public.payments;
DROP POLICY IF EXISTS "Users can manage payments of their company" ON public.payments;
DROP POLICY IF EXISTS "Company Access" ON public.payments;
DROP POLICY IF EXISTS "Optimized Payments Management" ON public.payments;
DROP POLICY IF EXISTS "Optimized All Payments" ON public.payments;

CREATE POLICY "Optimized All Payments" ON public.payments
FOR ALL TO authenticated
USING (company_id IN (
    SELECT company_id FROM public.user_companies WHERE user_id = (SELECT auth.uid())
    UNION
    SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())
));

-- F. CURRENCIES
DROP POLICY IF EXISTS "Public read access to currencies" ON public.currencies;
DROP POLICY IF EXISTS "Public read currencies" ON public.currencies;
DROP POLICY IF EXISTS "Optimized Currencies Selection" ON public.currencies;
DROP POLICY IF EXISTS "Optimized All Currencies" ON public.currencies;

CREATE POLICY "Optimized All Currencies" ON public.currencies
FOR SELECT TO authenticated, anon
USING (true);

-- G. PARTNERS
DROP POLICY IF EXISTS "Users can view their company partners" ON public.partners;
DROP POLICY IF EXISTS "Users can insert their company partners" ON public.partners;
DROP POLICY IF EXISTS "Users can update their company partners" ON public.partners;
DROP POLICY IF EXISTS "Optimized All Partners" ON public.partners;

CREATE POLICY "Optimized All Partners" ON public.partners
FOR ALL TO authenticated
USING (company_id IN (
    SELECT company_id FROM public.user_companies WHERE user_id = (SELECT auth.uid())
    UNION
    SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())
));

-- H. REMAINING TABLES (InitPlan Fix)

-- Fiscal Years
DROP POLICY IF EXISTS "Tenant Isolation for Fiscal Years" ON public.fiscal_years;
DROP POLICY IF EXISTS "Optimized Fiscal Years" ON public.fiscal_years;
CREATE POLICY "Optimized Fiscal Years" ON public.fiscal_years
FOR ALL TO authenticated
USING (company_id IN (SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())));

-- Accounts
DROP POLICY IF EXISTS "Tenant Isolation for Accounts" ON public.accounts;
DROP POLICY IF EXISTS "Optimized Accounts Selection" ON public.accounts;
DROP POLICY IF EXISTS "Optimized All Accounts" ON public.accounts;
CREATE POLICY "Optimized All Accounts" ON public.accounts
FOR ALL TO authenticated
USING (company_id IN (SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())));

-- Journal Entries
DROP POLICY IF EXISTS "Tenant Isolation for Journal Entries" ON public.journal_entries;
DROP POLICY IF EXISTS "Optimized Journal Entries Selection" ON public.journal_entries;
DROP POLICY IF EXISTS "Optimized All Journal Entries" ON public.journal_entries;
CREATE POLICY "Optimized All Journal Entries" ON public.journal_entries
FOR ALL TO authenticated
USING (company_id IN (SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())));

-- Journal Entry Lines
DROP POLICY IF EXISTS "Tenant Isolation for Journal Entry Lines" ON public.journal_entry_lines;
DROP POLICY IF EXISTS "Optimized All Journal Entry Lines" ON public.journal_entry_lines;
CREATE POLICY "Optimized All Journal Entry Lines" ON public.journal_entry_lines
FOR ALL TO authenticated
USING (EXISTS (
    SELECT 1 FROM public.journal_entries 
    WHERE journal_entries.id = journal_entry_lines.journal_entry_id 
    AND journal_entries.company_id IN (SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid()))
));

-- Brands
DROP POLICY IF EXISTS "Tenant Isolation for Brands" ON public.brands;
DROP POLICY IF EXISTS "Optimized All Brands" ON public.brands;
CREATE POLICY "Optimized All Brands" ON public.brands
FOR ALL TO authenticated
USING (company_id IN (SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())));

-- Product Types
DROP POLICY IF EXISTS "Tenant Isolation for Product Types" ON public.product_types;
DROP POLICY IF EXISTS "Optimized All Product Types" ON public.product_types;
CREATE POLICY "Optimized All Product Types" ON public.product_types
FOR ALL TO authenticated
USING (company_id IN (SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())));

-- Categories
DROP POLICY IF EXISTS "Tenant Isolation for Categories" ON public.categories;
DROP POLICY IF EXISTS "Optimized All Categories" ON public.categories;
CREATE POLICY "Optimized All Categories" ON public.categories
FOR ALL TO authenticated
USING (company_id IN (SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())));

-- Product Stock
DROP POLICY IF EXISTS "Tenant Isolation for Product Stock" ON public.product_stock;
DROP POLICY IF EXISTS "Optimized All Product Stock" ON public.product_stock;
CREATE POLICY "Optimized All Product Stock" ON public.product_stock
FOR ALL TO authenticated
USING (company_id IN (SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())));

-- Stock Movements
DROP POLICY IF EXISTS "Tenant Isolation for Stock Movements" ON public.stock_movements;
DROP POLICY IF EXISTS "Optimized All Stock Movements" ON public.stock_movements;
CREATE POLICY "Optimized All Stock Movements" ON public.stock_movements
FOR ALL TO authenticated
USING (company_id IN (SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())));

-- User Companies (The table itself)
DROP POLICY IF EXISTS "Users can view their own company links" ON public.user_companies;
DROP POLICY IF EXISTS "Users can create company links" ON public.user_companies;
DROP POLICY IF EXISTS "Users can update their own company links" ON public.user_companies;
DROP POLICY IF EXISTS "Optimized User Companies Selection" ON public.user_companies;
DROP POLICY IF EXISTS "Optimized All User Companies" ON public.user_companies;

CREATE POLICY "Optimized All User Companies" ON public.user_companies
FOR ALL TO authenticated
USING (user_id = (SELECT auth.uid()));

-- User Companies Backup
DROP POLICY IF EXISTS "Users can view their own backup links" ON public.user_companies_backup;
DROP POLICY IF EXISTS "Optimized All User Companies Backup" ON public.user_companies_backup;
CREATE POLICY "Optimized All User Companies Backup" ON public.user_companies_backup
FOR ALL TO authenticated
USING (user_id = (SELECT auth.uid()));

-- Notifications
DROP POLICY IF EXISTS "Users can view their own notifications" ON public.notifications;
DROP POLICY IF EXISTS "Optimized All Notifications" ON public.notifications;
CREATE POLICY "Optimized All Notifications" ON public.notifications
FOR ALL TO authenticated
USING (user_id = (SELECT auth.uid()));

-- Quotations
DROP POLICY IF EXISTS "Tenant Isolation for Quotations" ON public.quotations;
DROP POLICY IF EXISTS "Optimized All Quotations" ON public.quotations;
CREATE POLICY "Optimized All Quotations" ON public.quotations
FOR ALL TO authenticated
USING (company_id IN (SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())));

-- Quotation Items
DROP POLICY IF EXISTS "Tenant Isolation for Quotation Items" ON public.quotation_items;
DROP POLICY IF EXISTS "Optimized All Quotation Items" ON public.quotation_items;
CREATE POLICY "Optimized All Quotation Items" ON public.quotation_items
FOR ALL TO authenticated
USING (company_id IN (SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())));

-- Expense Categories
DROP POLICY IF EXISTS "Tenant Isolation Expense Categories" ON public.expense_categories;
DROP POLICY IF EXISTS "Optimized All Expense Categories" ON public.expense_categories;
CREATE POLICY "Optimized All Expense Categories" ON public.expense_categories
FOR ALL TO authenticated
USING (company_id IN (SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())));

-- Recurring Expenses
DROP POLICY IF EXISTS "Tenant Isolation Recurring Expenses" ON public.recurring_expenses;
DROP POLICY IF EXISTS "Optimized All Recurring Expenses" ON public.recurring_expenses;
CREATE POLICY "Optimized All Recurring Expenses" ON public.recurring_expenses
FOR ALL TO authenticated
USING (company_id IN (SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())));

-- Purchase Items
DROP POLICY IF EXISTS "Tenant Isolation for Purchase Items" ON public.purchase_items;
DROP POLICY IF EXISTS "Optimized Purchase Items Selection" ON public.purchase_items;
DROP POLICY IF EXISTS "Optimized All Purchase Items" ON public.purchase_items;
CREATE POLICY "Optimized All Purchase Items" ON public.purchase_items
FOR ALL TO authenticated
USING (company_id IN (
    SELECT company_id FROM public.user_companies WHERE user_id = (SELECT auth.uid())
    UNION
    SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())
));

-- Purchases
DROP POLICY IF EXISTS "Tenant Isolation for Purchases" ON public.purchases;
DROP POLICY IF EXISTS "Optimized Purchases Selection" ON public.purchases;
DROP POLICY IF EXISTS "Optimized All Purchases" ON public.purchases;
CREATE POLICY "Optimized All Purchases" ON public.purchases
FOR ALL TO authenticated
USING (company_id IN (
    SELECT company_id FROM public.user_companies WHERE user_id = (SELECT auth.uid())
    UNION
    SELECT company_id FROM public.profiles WHERE id = (SELECT auth.uid())
));

-- 4. Reload Schema
NOTIFY pgrst, 'reload schema';
