-- ============================================================================
-- SEED DATA: PARTNERS
-- Provides initial Suppliers and Customers to prevent Foreign Key errors
-- ============================================================================

-- 1. Insert Default Supplier
INSERT INTO public.partners (company_id, name, name_ar, type, is_active, phone, email, current_balance)
SELECT 
    id as company_id,
    'General Supplier',
    'مورد عام',
    'supplier',
    true,
    '0500000000',
    'supplier@example.com',
    0
FROM public.companies
LIMIT 1;

-- 2. Insert Default Customer
INSERT INTO public.partners (company_id, name, name_ar, type, is_active, phone, email, current_balance)
SELECT 
    id as company_id,
    'Walk-in Customer',
    'عميل نقدي',
    'customer',
    true,
    '0500000001',
    'customer@example.com',
    0
FROM public.companies
LIMIT 1;

-- Note: We assume at least one company exists. If not, this does nothing.
