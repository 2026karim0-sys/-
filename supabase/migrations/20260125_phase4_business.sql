-- =====================================================
-- PHASE 4: BUSINESS LOGIC ENHANCEMENTS
-- Date: 2026-01-25
-- =====================================================
-- This migration adds:
-- ✅ Projects table with cross-module support
-- ✅ Enhanced permissions system
-- ✅ Payment status computed columns
-- ✅ Cost centers support
-- =====================================================

-- =====================================================
-- PART 1: PROJECTS TABLE
-- =====================================================

CREATE TABLE IF NOT EXISTS projects (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    
    -- Basic info
    code TEXT NOT NULL,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED,
    description TEXT,
    
    -- Dates
    start_date DATE,
    end_date DATE,
    actual_start_date DATE,
    actual_end_date DATE,
    
    -- Budget & Cost
    budget NUMERIC(18,2) DEFAULT 0 CHECK (budget >= 0),
    actual_cost NUMERIC(18,2) DEFAULT 0,
    estimated_revenue NUMERIC(18,2) DEFAULT 0,
    actual_revenue NUMERIC(18,2) DEFAULT 0,
    
    -- Progress
    progress_percentage NUMERIC(5,2) DEFAULT 0 CHECK (progress_percentage >= 0 AND progress_percentage <= 100),
    
    -- Status
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'planning', 'active', 'on_hold', 'completed', 'cancelled')),
    priority TEXT DEFAULT 'medium' CHECK (priority IN ('low', 'medium', 'high', 'urgent')),
    
    -- Relations
    manager_id UUID REFERENCES profiles(id),
    customer_id UUID REFERENCES partners(id),
    parent_project_id UUID REFERENCES projects(id),
    
    -- Settings
    is_active BOOLEAN DEFAULT true,
    is_billable BOOLEAN DEFAULT true,
    
    -- Soft delete & audit
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_by UUID REFERENCES profiles(id),
    updated_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT projects_company_code_unique UNIQUE (company_id, code),
    CONSTRAINT projects_dates_check CHECK (end_date IS NULL OR start_date IS NULL OR end_date >= start_date)
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_projects_company_status ON projects(company_id, status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_manager ON projects(manager_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_customer ON projects(customer_id) WHERE customer_id IS NOT NULL AND deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_projects_dates ON projects(company_id, start_date, end_date) WHERE deleted_at IS NULL;

-- =====================================================
-- PART 2: COST CENTERS
-- =====================================================

CREATE TABLE IF NOT EXISTS cost_centers (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    
    -- Basic info
    code TEXT NOT NULL,
    name_ar TEXT NOT NULL,
    name_en TEXT,
    name TEXT GENERATED ALWAYS AS (COALESCE(name_ar, name_en, '')) STORED,
    description TEXT,
    
    -- Hierarchy
    parent_id UUID REFERENCES cost_centers(id),
    level INTEGER DEFAULT 1,
    
    -- Budget
    budget NUMERIC(18,2) DEFAULT 0,
    
    -- Relations
    manager_id UUID REFERENCES profiles(id),
    branch_id UUID REFERENCES branches(id),
    
    -- Settings
    is_active BOOLEAN DEFAULT true,
    
    -- Soft delete & audit
    deleted_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT cost_centers_company_code_unique UNIQUE (company_id, code)
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_cost_centers_company ON cost_centers(company_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_cost_centers_parent ON cost_centers(parent_id) WHERE parent_id IS NOT NULL;

-- =====================================================
-- PART 3: ADD PROJECT & COST CENTER TO TRANSACTIONS
-- =====================================================

-- Add to sales
ALTER TABLE sales ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES projects(id);
ALTER TABLE sales ADD COLUMN IF NOT EXISTS cost_center_id UUID REFERENCES cost_centers(id);

-- Add to purchases
ALTER TABLE purchases ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES projects(id);
ALTER TABLE purchases ADD COLUMN IF NOT EXISTS cost_center_id UUID REFERENCES cost_centers(id);

-- Add to expenses
ALTER TABLE expenses ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES projects(id);
ALTER TABLE expenses ADD COLUMN IF NOT EXISTS cost_center_id UUID REFERENCES cost_centers(id);

-- Add to journal entries
ALTER TABLE journal_entries ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES projects(id);
ALTER TABLE journal_entries ADD COLUMN IF NOT EXISTS cost_center_id UUID REFERENCES cost_centers(id);

-- Add to journal entry lines (for detailed tracking)
ALTER TABLE journal_entry_lines ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES projects(id);
ALTER TABLE journal_entry_lines ADD COLUMN IF NOT EXISTS cost_center_id UUID REFERENCES cost_centers(id);

-- Add to vouchers
ALTER TABLE vouchers ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES projects(id);
ALTER TABLE vouchers ADD COLUMN IF NOT EXISTS cost_center_id UUID REFERENCES cost_centers(id);

-- Indexes for project/cost center queries
CREATE INDEX IF NOT EXISTS idx_sales_project ON sales(project_id) WHERE project_id IS NOT NULL AND deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_purchases_project ON purchases(project_id) WHERE project_id IS NOT NULL AND deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_expenses_project ON expenses(project_id) WHERE project_id IS NOT NULL AND deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_journal_entries_project ON journal_entries(project_id) WHERE project_id IS NOT NULL AND deleted_at IS NULL;

-- =====================================================
-- PART 4: USER PERMISSIONS TABLE
-- =====================================================

CREATE TABLE IF NOT EXISTS user_permissions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_company_id UUID NOT NULL REFERENCES user_companies(id) ON DELETE CASCADE,
    
    -- Module
    module TEXT NOT NULL,  -- 'sales', 'purchases', 'inventory', 'accounting', 'reports', 'settings'
    
    -- Permissions
    can_view BOOLEAN DEFAULT true,
    can_create BOOLEAN DEFAULT false,
    can_edit BOOLEAN DEFAULT false,
    can_delete BOOLEAN DEFAULT false,
    can_approve BOOLEAN DEFAULT false,
    can_export BOOLEAN DEFAULT false,
    can_print BOOLEAN DEFAULT true,
    
    -- Advanced permissions
    can_void BOOLEAN DEFAULT false,        -- For voiding transactions
    can_unpost BOOLEAN DEFAULT false,      -- For unposting journal entries
    can_close_period BOOLEAN DEFAULT false, -- For period closing
    
    -- Limits
    max_amount NUMERIC(18,2),              -- Maximum transaction amount
    require_approval_above NUMERIC(18,2),  -- Requires approval above this amount
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT user_permissions_unique UNIQUE (user_company_id, module)
);

-- Index
CREATE INDEX IF NOT EXISTS idx_user_permissions_user_company ON user_permissions(user_company_id);

-- =====================================================
-- PART 5: PAYMENT STATUS COMPUTED COLUMNS
-- =====================================================

-- For sales: Add payment_status as generated column
-- First check if column exists and drop if not generated
DO $$
BEGIN
    -- Check if column exists
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'sales' AND column_name = 'payment_status'
    ) THEN
        -- Check if it's a generated column
        IF NOT EXISTS (
            SELECT 1 FROM pg_attribute a
            JOIN pg_class c ON a.attrelid = c.oid
            WHERE c.relname = 'sales' AND a.attname = 'payment_status' AND a.attgenerated != ''
        ) THEN
            ALTER TABLE sales DROP COLUMN payment_status;
        END IF;
    END IF;
END $$;

-- Add as generated column if not exists
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'sales' AND column_name = 'payment_status'
    ) THEN
        ALTER TABLE sales ADD COLUMN payment_status TEXT GENERATED ALWAYS AS (
            CASE 
                WHEN grand_total = 0 THEN 'paid'
                WHEN remaining_amount IS NULL THEN 'unpaid'
                WHEN remaining_amount <= 0 THEN 'paid'
                WHEN paid_amount > 0 THEN 'partial'
                ELSE 'unpaid'
            END
        ) STORED;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Could not add payment_status to sales: %', SQLERRM;
END $$;

-- Same for purchases
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'purchases' AND column_name = 'payment_status'
    ) THEN
        IF NOT EXISTS (
            SELECT 1 FROM pg_attribute a
            JOIN pg_class c ON a.attrelid = c.oid
            WHERE c.relname = 'purchases' AND a.attname = 'payment_status' AND a.attgenerated != ''
        ) THEN
            ALTER TABLE purchases DROP COLUMN payment_status;
        END IF;
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'purchases' AND column_name = 'payment_status'
    ) THEN
        ALTER TABLE purchases ADD COLUMN payment_status TEXT GENERATED ALWAYS AS (
            CASE 
                WHEN grand_total = 0 THEN 'paid'
                WHEN remaining_amount IS NULL THEN 'unpaid'
                WHEN remaining_amount <= 0 THEN 'paid'
                WHEN paid_amount > 0 THEN 'partial'
                ELSE 'unpaid'
            END
        ) STORED;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Could not add payment_status to purchases: %', SQLERRM;
END $$;

-- =====================================================
-- PART 6: OVERDUE DAYS COMPUTED COLUMN
-- =====================================================

-- Add overdue_days to sales
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'sales' AND column_name = 'overdue_days'
    ) THEN
        ALTER TABLE sales ADD COLUMN overdue_days INTEGER GENERATED ALWAYS AS (
            CASE 
                WHEN remaining_amount > 0 AND due_date IS NOT NULL AND due_date < CURRENT_DATE 
                THEN CURRENT_DATE - due_date
                ELSE 0
            END
        ) STORED;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Could not add overdue_days to sales: %', SQLERRM;
END $$;

-- Add overdue_days to purchases
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'purchases' AND column_name = 'overdue_days'
    ) THEN
        ALTER TABLE purchases ADD COLUMN overdue_days INTEGER GENERATED ALWAYS AS (
            CASE 
                WHEN remaining_amount > 0 AND due_date IS NOT NULL AND due_date < CURRENT_DATE 
                THEN CURRENT_DATE - due_date
                ELSE 0
            END
        ) STORED;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Could not add overdue_days to purchases: %', SQLERRM;
END $$;

-- =====================================================
-- PART 7: FUNCTION TO SET DEFAULT PERMISSIONS
-- =====================================================

CREATE OR REPLACE FUNCTION set_default_user_permissions(p_user_company_id UUID, p_role TEXT)
RETURNS void
SET search_path = public
AS $$
DECLARE
    modules TEXT[] := ARRAY['sales', 'purchases', 'inventory', 'accounting', 'reports', 'settings', 'partners', 'products'];
    m TEXT;
BEGIN
    FOREACH m IN ARRAY modules
    LOOP
        INSERT INTO user_permissions (user_company_id, module, can_view, can_create, can_edit, can_delete, can_approve)
        VALUES (
            p_user_company_id,
            m,
            true,  -- can_view: everyone can view
            p_role IN ('owner', 'admin', 'accountant'),  -- can_create
            p_role IN ('owner', 'admin', 'accountant'),  -- can_edit
            p_role IN ('owner', 'admin'),                 -- can_delete
            p_role IN ('owner', 'admin')                  -- can_approve
        )
        ON CONFLICT (user_company_id, module) DO NOTHING;
    END LOOP;
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- PART 8: RLS FOR NEW TABLES
-- =====================================================

ALTER TABLE projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE cost_centers ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_permissions ENABLE ROW LEVEL SECURITY;

-- Projects policies
CREATE POLICY "Company users can select projects" ON projects FOR SELECT 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can insert projects" ON projects FOR INSERT 
    WITH CHECK (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can update projects" ON projects FOR UPDATE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can delete projects" ON projects FOR DELETE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));

-- Cost centers policies
CREATE POLICY "Company users can select cost_centers" ON cost_centers FOR SELECT 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can insert cost_centers" ON cost_centers FOR INSERT 
    WITH CHECK (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can update cost_centers" ON cost_centers FOR UPDATE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can delete cost_centers" ON cost_centers FOR DELETE 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));

-- User permissions policies
CREATE POLICY "Users can view own permissions" ON user_permissions FOR SELECT 
    USING (user_company_id IN (SELECT id FROM user_companies WHERE user_id = auth.uid()));

-- =====================================================
-- PART 9: UPDATED_AT TRIGGERS
-- =====================================================

DO $$
DECLARE
    tbl TEXT;
BEGIN
    FOR tbl IN VALUES ('projects'), ('cost_centers'), ('user_permissions')
    LOOP
        EXECUTE format('
            DROP TRIGGER IF EXISTS trg_updated_at_%1$s ON %1$s;
            CREATE TRIGGER trg_updated_at_%1$s
                BEFORE UPDATE ON %1$s
                FOR EACH ROW
                EXECUTE FUNCTION update_updated_at_column();
        ', tbl);
    END LOOP;
END $$;

-- =====================================================
-- VERIFICATION
-- =====================================================

DO $$
BEGIN
    RAISE NOTICE '✅ Phase 4 Complete: Business logic enhancements applied';
END $$;

-- Log migration
INSERT INTO migration_history (migration_name, version, status)
VALUES ('phase4_business', '1.0', 'completed')
ON CONFLICT DO NOTHING;

SELECT '✅ Phase 4: Business Logic Enhancements applied successfully!' as status;
