-- Drop conflicting triggers and functions that cause registration failure
-- We are now handling profile creation manually via the register_new_company RPC

-- 1. Drop trigger on auth.users
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;

-- 2. Drop the function that the trigger calls
DROP FUNCTION IF EXISTS public.handle_new_user();
