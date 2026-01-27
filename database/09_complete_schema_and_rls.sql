-- ==========================================
-- 9. COMPLETE SCHEMA & RLS FIX
-- Creates missing tables (Units, Categories) and fixes RLS
-- ==========================================

-- A. CREATE MISSING TABLES IF NOT EXIST

-- 1. CATEGORIES (فئات المنتجات)
CREATE TABLE IF NOT EXISTS public.categories (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    name TEXT NOT NULL,
    name_ar TEXT,
    name_en TEXT,
    description TEXT,
    parent_id UUID REFERENCES public.categories(id),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 2. UNITS (وحدات القياس)
CREATE TABLE IF NOT EXISTS public.units (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    name TEXT NOT NULL,
    name_ar TEXT,
    name_en TEXT,
    code TEXT,
    is_base_unit BOOLEAN DEFAULT false,
    conversion_factor DECIMAL DEFAULT 1,
    base_unit_id UUID REFERENCES public.units(id),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- B. FIX RLS POLICIES (Multi-Company Support)

-- Helper Function to get user's accessible company IDs
CREATE OR REPLACE FUNCTION public.get_my_company_ids()
RETURNS TABLE (company_id UUID) 
LANGUAGE sql STABLE SECURITY DEFINER AS $$
  SELECT company_id 
  FROM public.user_companies 
  WHERE user_id = auth.uid() 
  AND is_active = true
  UNION
  SELECT company_id
  FROM public.profiles
  WHERE id = auth.uid()
$$;

-- Apply Policies

-- 1. CATEGORIES
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation Policy for Categories" ON public.categories;
CREATE POLICY "Tenant Isolation Policy for Categories" ON public.categories
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 2. UNITS
ALTER TABLE public.units ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation Policy for Units" ON public.units;
CREATE POLICY "Tenant Isolation Policy for Units" ON public.units
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 3. PARTNERS
ALTER TABLE public.partners ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation for Partners" ON public.partners;
CREATE POLICY "Tenant Isolation for Partners" ON public.partners
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 4. SALES
ALTER TABLE public.sales ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation for Sales" ON public.sales;
CREATE POLICY "Tenant Isolation for Sales" ON public.sales
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 5. PRODUCTS
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation for Products" ON public.products;
CREATE POLICY "Tenant Isolation for Products" ON public.products
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 6. VOUCHERS
ALTER TABLE public.vouchers ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation for Vouchers" ON public.vouchers;
CREATE POLICY "Tenant Isolation for Vouchers" ON public.vouchers
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));
    
-- 7. PURCHASES
ALTER TABLE public.purchases ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation for Purchases" ON public.purchases;
CREATE POLICY "Tenant Isolation for Purchases" ON public.purchases
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 8. WAREHOUSES
ALTER TABLE public.warehouses ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation Policy for Warehouses" ON public.warehouses;
CREATE POLICY "Tenant Isolation Policy for Warehouses" ON public.warehouses
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 9. BRANCHES
ALTER TABLE public.branches ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Tenant Isolation Policy for Branches" ON public.branches;
CREATE POLICY "Tenant Isolation Policy for Branches" ON public.branches
    USING (company_id IN (SELECT company_id FROM public.get_my_company_ids()));

-- 10. REALTIME
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND tablename = 'categories') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE categories;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND tablename = 'units') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE units;
    END IF;
END $$;
