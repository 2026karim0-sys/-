-- Create Notifications Table
CREATE TABLE IF NOT EXISTS public.notifications (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE NOT NULL,
    user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE, -- Optional, if specific to user
    title TEXT NOT NULL,
    message TEXT,
    link TEXT,
    is_read BOOLEAN DEFAULT false,
    type TEXT DEFAULT 'info', -- info, success, warning, error
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Enable RLS
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

-- Policies
CREATE POLICY "Users can view notifications for their company" ON public.notifications
    FOR SELECT
    USING (
        company_id IN (
            SELECT company_id 
            FROM public.user_companies 
            WHERE user_id = auth.uid()
        )
    );

CREATE POLICY "Users can update their own notifications (mark as read)" ON public.notifications
    FOR UPDATE
    USING (
        company_id IN (
            SELECT company_id 
            FROM public.user_companies 
            WHERE user_id = auth.uid()
        )
    );
