-- ==========================================
-- INVENTORY SCHEMA (نظام المخزون - قطع الغيار)
-- ==========================================

-- 1. BRANDS (العلامات التجارية / الشركات المصنعة)
-- Example: Toyota, Bosch, Denso
CREATE TABLE IF NOT EXISTS public.brands (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    name TEXT NOT NULL,
    name_en TEXT,
    country_of_origin TEXT,
    website TEXT,
    logo_url TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.brands ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Tenant Isolation for Brands" ON public.brands
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- 2. PRODUCT TYPES (أنواع المنتجات)
-- Example: Batteries, Oils, Brakes, Starters (Salf), Dynamo
CREATE TABLE IF NOT EXISTS public.product_types (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    name TEXT NOT NULL, -- e.g. "Batteries"
    name_en TEXT,
    code TEXT,
    description TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.product_types ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Tenant Isolation for Product Types" ON public.product_types
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- 2.1 CATEGORIES (التصنيفات الهرمية)
CREATE TABLE IF NOT EXISTS public.categories (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    parent_id UUID REFERENCES public.categories(id),
    name TEXT NOT NULL,
    name_en TEXT,
    code TEXT,
    description TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Tenant Isolation for Categories" ON public.categories
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- 3. PRODUCTS (القطع والمنتجات)
CREATE TABLE IF NOT EXISTS public.products (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    
    -- Identification
    part_number TEXT NOT NULL, -- رقم القطعة المصنعي (الأهم)
    sku TEXT,                  -- الرقم التسلسلي للمخزون (داخلي)
    barcode TEXT,
    
    -- Classification
    brand_id UUID REFERENCES public.brands(id),
    type_id UUID REFERENCES public.product_types(id),
    category_id UUID REFERENCES public.categories(id), -- Optional hierarchical category
    
    -- Details
    name TEXT NOT NULL,
    name_en TEXT,
    description TEXT,
    
    -- Automotive Specifics (Flexibility)
    -- e.g. { "size": "60Ah", "voltage": "12V", "material": "Synthetic" }
    specifications JSONB DEFAULT '{}'::jsonb,
    
    -- Media
    image_url TEXT,
    
    -- Units & Pricing
    unit TEXT NOT NULL DEFAULT 'pcs', -- Unit of Measure (حبه، علبة، لتر)
    cost_price DECIMAL(20, 2) DEFAULT 0,
    sale_price DECIMAL(20, 2) DEFAULT 0,
    min_sale_price DECIMAL(20, 2) DEFAULT 0,
    
    -- Inventory Control
    track_inventory BOOLEAN DEFAULT true,
    min_stock_level INTEGER DEFAULT 0, -- حد الطلب (Reorder Point)
    max_stock_level INTEGER,
    
    is_active BOOLEAN DEFAULT true,
    is_service BOOLEAN DEFAULT false, -- True for labor/services
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    -- Constraints
    UNIQUE(company_id, part_number), -- Part number unique per company
    UNIQUE(company_id, sku)
);

ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Tenant Isolation for Products" ON public.products
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- 4. PRODUCT STOCK (رصيد المخزون)
CREATE TABLE IF NOT EXISTS public.product_stock (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    branch_id UUID REFERENCES public.branches(id) NOT NULL,
    warehouse_id UUID REFERENCES public.warehouses(id) NOT NULL,
    product_id UUID REFERENCES public.products(id) NOT NULL,
    
    quantity DECIMAL(20, 2) DEFAULT 0,
    reserved_quantity DECIMAL(20, 2) DEFAULT 0,
    available_quantity DECIMAL(20, 2) GENERATED ALWAYS AS (quantity - reserved_quantity) STORED,
    
    average_cost DECIMAL(20, 2) DEFAULT 0,
    
    last_count_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    UNIQUE(product_id, warehouse_id)
);

ALTER TABLE public.product_stock ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Tenant Isolation for Product Stock" ON public.product_stock
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- 5. STOCK MOVEMENTS (حركات المخزون)
CREATE TABLE IF NOT EXISTS public.stock_movements (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    company_id UUID REFERENCES public.companies(id) NOT NULL,
    branch_id UUID REFERENCES public.branches(id) NOT NULL,
    warehouse_id UUID REFERENCES public.warehouses(id) NOT NULL,
    
    product_id UUID REFERENCES public.products(id) NOT NULL,
    movement_type TEXT NOT NULL, -- purchase, sale, transfer_in, transfer_out, adjustment
    
    quantity DECIMAL(20, 2) NOT NULL,
    cost_price DECIMAL(20, 2) DEFAULT 0, -- Cost at time of movement
    
    reference_type TEXT, -- invoice, bill, adjustment
    reference_id UUID,
    
    description TEXT,
    created_by UUID REFERENCES auth.users(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.stock_movements ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Tenant Isolation for Stock Movements" ON public.stock_movements
    USING (company_id = (SELECT company_id FROM public.profiles WHERE id = auth.uid()));

-- 6. REALTIME
ALTER PUBLICATION supabase_realtime ADD TABLE brands, product_types, products, product_stock;
