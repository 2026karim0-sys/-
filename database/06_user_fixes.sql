-- =========================================================================
-- USER REQUESTED FIXES (Vouchers, Expenses, Sales, Purchases, Views)
-- =========================================================================

-- 1. جدول Vouchers (السندات)
CREATE TABLE IF NOT EXISTS public.vouchers (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  voucher_number TEXT NOT NULL,
  date DATE NOT NULL DEFAULT CURRENT_DATE,
  type TEXT NOT NULL CHECK (type IN ('receipt', 'payment')),
  partner_id UUID REFERENCES partners(id),
  amount NUMERIC NOT NULL DEFAULT 0,
  description TEXT,
  payment_method TEXT,
  reference TEXT,
  status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'posted', 'void')),
  posted_at TIMESTAMPTZ,
  voided_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  created_by UUID REFERENCES auth.users(id),
  deleted_at TIMESTAMPTZ,
  
  CONSTRAINT vouchers_company_number_unique UNIQUE (company_id, voucher_number)
);

-- Ensure deleted_at column exists if table was already there without it
DO $$ 
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'vouchers') THEN
        IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'vouchers' AND column_name = 'deleted_at') THEN
            ALTER TABLE public.vouchers ADD COLUMN deleted_at TIMESTAMPTZ;
        END IF;
    END IF;
END $$;

-- 2. View للسندات المفصلة (Drop first to avoid conflicts)
DROP VIEW IF EXISTS public.view_vouchers_detailed;

CREATE OR REPLACE VIEW public.view_vouchers_detailed AS
SELECT 
  v.*,
  p.name as partner_name,
  p.name_ar as partner_name_ar,
  p.name_en as partner_name_en
FROM vouchers v
LEFT JOIN partners p ON v.partner_id = p.id
WHERE v.deleted_at IS NULL;

-- 3. جدول Expense Categories
CREATE TABLE IF NOT EXISTS public.expense_categories (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT,
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  
  CONSTRAINT expense_categories_company_name_unique UNIQUE (company_id, name)
);

-- 4. جدول Recurring Expenses
CREATE TABLE IF NOT EXISTS public.recurring_expenses (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  category_id UUID REFERENCES expense_categories(id),
  amount NUMERIC NOT NULL,
  frequency TEXT NOT NULL CHECK (frequency IN ('daily', 'weekly', 'monthly', 'yearly')),
  next_due_date DATE NOT NULL,
  is_active BOOLEAN DEFAULT true,
  description TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 5. جدول Sales (إذا كان مفقوداً)
CREATE TABLE IF NOT EXISTS public.sales (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  invoice_number TEXT NOT NULL,
  date DATE NOT NULL DEFAULT CURRENT_DATE,
  customer_id UUID REFERENCES partners(id),
  warehouse_id UUID REFERENCES warehouses(id),
  total_amount NUMERIC DEFAULT 0,
  discount_amount NUMERIC DEFAULT 0,
  net_amount NUMERIC GENERATED ALWAYS AS (total_amount - COALESCE(discount_amount, 0)) STORED,
  status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'completed', 'cancelled', 'returned')),
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  created_by UUID REFERENCES auth.users(id),
  
  CONSTRAINT sales_company_invoice_unique UNIQUE (company_id, invoice_number)
);

-- 6. جدول Sale Items
CREATE TABLE IF NOT EXISTS public.sale_items (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  sale_id UUID NOT NULL REFERENCES sales(id) ON DELETE CASCADE,
  product_id UUID NOT NULL REFERENCES products(id),
  quantity NUMERIC NOT NULL,
  unit_price NUMERIC NOT NULL,
  discount_percentage NUMERIC DEFAULT 0,
  total_price NUMERIC GENERATED ALWAYS AS (
    quantity * unit_price * (1 - COALESCE(discount_percentage, 0) / 100)
  ) STORED,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 7. جدول Purchases (إذا كان مفقوداً)
CREATE TABLE IF NOT EXISTS public.purchases (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  invoice_number TEXT NOT NULL,
  date DATE NOT NULL DEFAULT CURRENT_DATE,
  supplier_id UUID REFERENCES partners(id),
  warehouse_id UUID REFERENCES warehouses(id),
  total_amount NUMERIC DEFAULT 0,
  status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'received', 'cancelled', 'returned')),
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  created_by UUID REFERENCES auth.users(id),
  
  CONSTRAINT purchases_company_invoice_unique UNIQUE (company_id, invoice_number)
);

-- RLS Policies (Basic)
ALTER TABLE public.vouchers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expense_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.recurring_expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sales ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sale_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.purchases ENABLE ROW LEVEL SECURITY;

DO $$ 
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'vouchers') THEN
        CREATE POLICY "Tenant Isolation Vouchers" ON public.vouchers USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'expense_categories') THEN
        CREATE POLICY "Tenant Isolation Expense Categories" ON public.expense_categories USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'recurring_expenses') THEN
        CREATE POLICY "Tenant Isolation Recurring Expenses" ON public.recurring_expenses USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));
    END IF;
END $$;
