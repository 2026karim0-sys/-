-- 0. Create user_companies table (Found missing)
CREATE TABLE IF NOT EXISTS public.user_companies (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE,
    role TEXT DEFAULT 'member',
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Enable RLS for user_companies
ALTER TABLE public.user_companies ENABLE ROW LEVEL SECURITY;

-- Policy for user_companies
DROP POLICY IF EXISTS "Users can view their own company links" ON public.user_companies;
CREATE POLICY "Users can view their own company links" 
ON public.user_companies FOR SELECT 
USING (auth.uid() = user_id);

-- 1. Create Notifications Table (if not exists)
CREATE TABLE IF NOT EXISTS public.notifications (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    type TEXT DEFAULT 'info',
    is_read BOOLEAN DEFAULT false,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    data JSONB DEFAULT '{}'::jsonb
);

-- Enable RLS for notifications
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

-- Policy for notifications
DROP POLICY IF EXISTS "Users can view their own notifications" ON public.notifications;
CREATE POLICY "Users can view their own notifications" 
ON public.notifications FOR SELECT 
USING (auth.uid() = user_id);

-- 2. Fix Profiles RLS (Recursive policy fix)
-- Drop existing problematic policies
DROP POLICY IF EXISTS "Users can view profiles in their company" ON public.profiles;
DROP POLICY IF EXISTS "Users can view own profile" ON public.profiles;

-- Create simple "View Own Profile" policy
CREATE POLICY "Users can view own profile" 
ON public.profiles FOR SELECT 
USING (auth.uid() = id);

-- Create "View Profiles in Same Company" policy without recursion
-- Note: Ideally use a helper function or simplify. For now, we trust the simple logic.
CREATE POLICY "Users can view profiles in their company" 
ON public.profiles FOR SELECT 
USING (
    EXISTS (
        SELECT 1 FROM public.user_companies uc
        WHERE uc.user_id = auth.uid()
        AND uc.company_id = profiles.company_id
    )
);

-- 3. Ensure Companies RLS allows creation
DROP POLICY IF EXISTS "Users can create companies" ON public.companies;
CREATE POLICY "Users can create companies" 
ON public.companies FOR INSERT 
WITH CHECK (auth.uid() = owner_id);

-- 4. Ensure name_ar column exists if used (Optional, based on user feedback, but we switched to 'name')
-- ALTER TABLE public.companies ADD COLUMN IF NOT EXISTS name_ar TEXT; 
