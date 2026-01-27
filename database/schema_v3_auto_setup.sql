-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ==========================================
-- 1. COMPANIES (المنشآت)
-- ==========================================
CREATE TABLE IF NOT EXISTS public.companies (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    name TEXT NOT NULL,
    name_en TEXT,
    logo_url TEXT,
    owner_id UUID NOT NULL REFERENCES auth.users(id),
    default_currency TEXT DEFAULT 'SAR',
    settings JSONB DEFAULT '{}'::jsonb,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.companies ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view their own company" ON public.companies
    FOR SELECT USING (auth.uid() = owner_id);
    
CREATE POLICY "Users can update their own company" ON public.companies
    FOR UPDATE USING (auth.uid() = owner_id);

-- ==========================================
-- 2. PROFILES (الملفات الشخصية)
-- ==========================================
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id),
    email TEXT,
    full_name TEXT,
    full_name_en TEXT,
    role TEXT DEFAULT 'admin',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view profiles in their company" ON public.profiles
    FOR SELECT USING (
        company_id IN (SELECT company_id FROM public.profiles WHERE id = auth.uid()) OR id = auth.uid()
    );

-- ==========================================
-- 3. BRANCHES (الفروع)
-- ==========================================
CREATE TABLE IF NOT EXISTS public.branches (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    name TEXT NOT NULL,
    name_en TEXT,
    code TEXT,
    is_main BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.branches ENABLE ROW LEVEL SECURITY;

-- Policy: Access based on company_id matched with user's profile
CREATE POLICY "Tenant Isolation Policy for Branches" ON public.branches
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- ==========================================
-- 4. WAREHOUSES (المستودعات)
-- ==========================================
CREATE TABLE IF NOT EXISTS public.warehouses (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    branch_id UUID REFERENCES public.branches(id) NOT NULL,
    name TEXT NOT NULL,
    name_en TEXT,
    code TEXT,
    is_main BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.warehouses ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Tenant Isolation Policy for Warehouses" ON public.warehouses
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- ==========================================
-- 5. REALTIME & TRIGGERS
-- ==========================================

-- Function to handle new user signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
    new_company_id UUID;
    new_branch_id UUID;
BEGIN
    -- 1. Create Company
    INSERT INTO public.companies (
        name, 
        owner_id, 
        settings
    ) VALUES (
        COALESCE(new.raw_user_meta_data->>'company_name', 'My Company'),
        new.id,
        '{"tax_enabled": true, "auto_numbering": true}'::jsonb
    ) RETURNING id INTO new_company_id;

    -- 2. Create Profile
    INSERT INTO public.profiles (
        id,
        company_id,
        email,
        full_name,
        role
    ) VALUES (
        new.id,
        new_company_id,
        new.email,
        COALESCE(new.raw_user_meta_data->>'full_name', 'Admin User'),
        'owner'
    );

    -- 3. Create Main Branch
    INSERT INTO public.branches (
        company_id,
        name,
        name_en,
        code,
        is_main
    ) VALUES (
        new_company_id,
        'الفرع الرئيسي',
        'Main Branch',
        'HQ-001',
        true
    ) RETURNING id INTO new_branch_id;

    -- 4. Create Main Warehouse
    INSERT INTO public.warehouses (
        company_id,
        branch_id,
        name,
        name_en,
        code,
        is_main
    ) VALUES (
        new_company_id,
        new_branch_id,
        'المستودع الرئيسي',
        'Main Warehouse',
        'WH-001',
        true
    );

    RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger to call the function on signup
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Enable Realtime for all tables
ALTER PUBLICATION supabase_realtime ADD TABLE companies, profiles, branches, warehouses;
