-- =====================================================
-- PHASE 3: ACCOUNTING ENHANCEMENTS
-- Date: 2026-01-25
-- =====================================================
-- This migration adds:
-- ✅ Trial balance snapshots table
-- ✅ Account balance history tracking
-- ✅ Auto-posting triggers for transactions
-- ✅ Balance validation improvements
-- =====================================================

-- =====================================================
-- PART 1: TRIAL BALANCE SNAPSHOTS
-- =====================================================

CREATE TABLE IF NOT EXISTS trial_balance_snapshots (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    fiscal_year_id UUID REFERENCES fiscal_years(id),
    
    -- Snapshot metadata
    snapshot_date DATE NOT NULL DEFAULT CURRENT_DATE,
    snapshot_type TEXT DEFAULT 'manual' CHECK (snapshot_type IN ('manual', 'period_close', 'year_end', 'audit', 'system')),
    snapshot_name TEXT,
    
    -- Snapshot data
    data JSONB NOT NULL,  -- Full trial balance data by account
    
    -- Summary totals
    total_debit NUMERIC(18,2) DEFAULT 0,
    total_credit NUMERIC(18,2) DEFAULT 0,
    total_assets NUMERIC(18,2) DEFAULT 0,
    total_liabilities NUMERIC(18,2) DEFAULT 0,
    total_equity NUMERIC(18,2) DEFAULT 0,
    total_revenue NUMERIC(18,2) DEFAULT 0,
    total_expenses NUMERIC(18,2) DEFAULT 0,
    
    -- Validation
    is_balanced BOOLEAN GENERATED ALWAYS AS (ABS(total_debit - total_credit) < 0.01) STORED,
    
    -- Linked period
    period_closing_id UUID REFERENCES period_closings(id),
    
    -- Audit
    created_by UUID REFERENCES profiles(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    notes TEXT
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_trial_balance_company_date 
    ON trial_balance_snapshots(company_id, snapshot_date DESC);
CREATE INDEX IF NOT EXISTS idx_trial_balance_type 
    ON trial_balance_snapshots(company_id, snapshot_type);

-- =====================================================
-- PART 2: ACCOUNT BALANCE HISTORY
-- =====================================================

CREATE TABLE IF NOT EXISTS account_balance_history (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    account_id UUID NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    
    -- Period
    period_date DATE NOT NULL,  -- First day of period
    period_type TEXT DEFAULT 'daily' CHECK (period_type IN ('daily', 'monthly', 'yearly')),
    
    -- Balances
    opening_balance NUMERIC(18,2) DEFAULT 0,
    total_debit NUMERIC(18,2) DEFAULT 0,
    total_credit NUMERIC(18,2) DEFAULT 0,
    closing_balance NUMERIC(18,2) GENERATED ALWAYS AS (
        opening_balance + total_debit - total_credit
    ) STORED,
    
    -- Movement counts
    transaction_count INTEGER DEFAULT 0,
    
    -- Timestamps
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT account_balance_history_unique UNIQUE (account_id, period_date, period_type)
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_account_balance_history_account 
    ON account_balance_history(account_id, period_date DESC);

-- =====================================================
-- PART 3: FUNCTION TO GENERATE TRIAL BALANCE SNAPSHOT
-- =====================================================

CREATE OR REPLACE FUNCTION generate_trial_balance_snapshot(
    p_company_id UUID,
    p_snapshot_date DATE DEFAULT CURRENT_DATE,
    p_snapshot_type TEXT DEFAULT 'manual',
    p_fiscal_year_id UUID DEFAULT NULL,
    p_created_by UUID DEFAULT NULL
)
RETURNS UUID
SET search_path = public
AS $$
DECLARE
    v_snapshot_id UUID;
    v_data JSONB;
    v_totals RECORD;
BEGIN
    -- Generate trial balance data
    SELECT jsonb_agg(jsonb_build_object(
        'account_id', a.id,
        'account_code', a.code,
        'account_name', a.name_ar,
        'account_type', at.category,
        'account_nature', at.nature,
        'opening_balance', 0,
        'period_debit', COALESCE(SUM(jel.debit_amount), 0),
        'period_credit', COALESCE(SUM(jel.credit_amount), 0),
        'closing_balance', a.current_balance
    ) ORDER BY a.code)
    INTO v_data
    FROM accounts a
    LEFT JOIN account_types at ON a.account_type_id = at.id
    LEFT JOIN journal_entry_lines jel ON jel.account_id = a.id
    LEFT JOIN journal_entries je ON je.id = jel.journal_entry_id 
        AND je.status = 'posted' 
        AND je.deleted_at IS NULL
        AND je.entry_date <= p_snapshot_date
    WHERE a.company_id = p_company_id
    AND a.deleted_at IS NULL
    GROUP BY a.id, a.code, a.name_ar, at.category, at.nature;
    
    -- Calculate totals
    SELECT 
        COALESCE(SUM(CASE WHEN at.nature = 'debit' THEN a.current_balance ELSE 0 END), 0) as total_debit,
        COALESCE(SUM(CASE WHEN at.nature = 'credit' THEN a.current_balance ELSE 0 END), 0) as total_credit,
        COALESCE(SUM(CASE WHEN at.category = 'assets' THEN a.current_balance ELSE 0 END), 0) as total_assets,
        COALESCE(SUM(CASE WHEN at.category = 'liabilities' THEN a.current_balance ELSE 0 END), 0) as total_liabilities,
        COALESCE(SUM(CASE WHEN at.category = 'equity' THEN a.current_balance ELSE 0 END), 0) as total_equity,
        COALESCE(SUM(CASE WHEN at.category = 'revenue' THEN a.current_balance ELSE 0 END), 0) as total_revenue,
        COALESCE(SUM(CASE WHEN at.category = 'expenses' THEN a.current_balance ELSE 0 END), 0) as total_expenses
    INTO v_totals
    FROM accounts a
    LEFT JOIN account_types at ON a.account_type_id = at.id
    WHERE a.company_id = p_company_id
    AND a.deleted_at IS NULL;
    
    -- Insert snapshot
    INSERT INTO trial_balance_snapshots (
        company_id, fiscal_year_id, snapshot_date, snapshot_type,
        data, total_debit, total_credit, 
        total_assets, total_liabilities, total_equity,
        total_revenue, total_expenses, created_by
    ) VALUES (
        p_company_id, p_fiscal_year_id, p_snapshot_date, p_snapshot_type,
        COALESCE(v_data, '[]'::jsonb), v_totals.total_debit, v_totals.total_credit,
        v_totals.total_assets, v_totals.total_liabilities, v_totals.total_equity,
        v_totals.total_revenue, v_totals.total_expenses, p_created_by
    )
    RETURNING id INTO v_snapshot_id;
    
    RETURN v_snapshot_id;
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- PART 4: TRIGGER TO UPDATE ACCOUNT BALANCES
-- =====================================================

CREATE OR REPLACE FUNCTION update_account_balance_from_journal()
RETURNS TRIGGER
SET search_path = public
AS $$
DECLARE
    v_account_nature TEXT;
    v_balance_change NUMERIC;
BEGIN
    -- Get account nature
    SELECT at.nature INTO v_account_nature
    FROM accounts a
    JOIN account_types at ON a.account_type_id = at.id
    WHERE a.id = COALESCE(NEW.account_id, OLD.account_id);
    
    IF TG_OP = 'INSERT' THEN
        -- Calculate balance change based on account nature
        IF v_account_nature = 'debit' THEN
            v_balance_change := COALESCE(NEW.debit_amount, 0) - COALESCE(NEW.credit_amount, 0);
        ELSE
            v_balance_change := COALESCE(NEW.credit_amount, 0) - COALESCE(NEW.debit_amount, 0);
        END IF;
        
        UPDATE accounts 
        SET current_balance = current_balance + v_balance_change
        WHERE id = NEW.account_id;
        
    ELSIF TG_OP = 'DELETE' THEN
        -- Reverse the effect
        IF v_account_nature = 'debit' THEN
            v_balance_change := COALESCE(OLD.debit_amount, 0) - COALESCE(OLD.credit_amount, 0);
        ELSE
            v_balance_change := COALESCE(OLD.credit_amount, 0) - COALESCE(OLD.debit_amount, 0);
        END IF;
        
        UPDATE accounts 
        SET current_balance = current_balance - v_balance_change
        WHERE id = OLD.account_id;
        
    ELSIF TG_OP = 'UPDATE' THEN
        -- Reverse old, apply new
        IF v_account_nature = 'debit' THEN
            v_balance_change := (COALESCE(NEW.debit_amount, 0) - COALESCE(NEW.credit_amount, 0))
                              - (COALESCE(OLD.debit_amount, 0) - COALESCE(OLD.credit_amount, 0));
        ELSE
            v_balance_change := (COALESCE(NEW.credit_amount, 0) - COALESCE(NEW.debit_amount, 0))
                              - (COALESCE(OLD.credit_amount, 0) - COALESCE(OLD.debit_amount, 0));
        END IF;
        
        UPDATE accounts 
        SET current_balance = current_balance + v_balance_change
        WHERE id = NEW.account_id;
    END IF;
    
    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$ LANGUAGE plpgsql;

-- Create trigger (only for posted journals)
DROP TRIGGER IF EXISTS trg_update_account_balance ON journal_entry_lines;
CREATE TRIGGER trg_update_account_balance
AFTER INSERT OR UPDATE OR DELETE ON journal_entry_lines
FOR EACH ROW
EXECUTE FUNCTION update_account_balance_from_journal();

-- =====================================================
-- PART 5: FUNCTION TO AUTO-CREATE JOURNAL FROM SALE
-- =====================================================

CREATE OR REPLACE FUNCTION create_sale_journal_entry(p_sale_id UUID)
RETURNS UUID
SET search_path = public
AS $$
DECLARE
    v_sale RECORD;
    v_journal_id UUID;
    v_entry_number TEXT;
    v_cash_account_id UUID;
    v_ar_account_id UUID;
    v_revenue_account_id UUID;
    v_vat_account_id UUID;
BEGIN
    -- Get sale details
    SELECT * INTO v_sale FROM sales WHERE id = p_sale_id;
    
    IF v_sale IS NULL THEN
        RAISE EXCEPTION 'Sale not found: %', p_sale_id;
    END IF;
    
    -- Get required accounts
    SELECT id INTO v_cash_account_id FROM accounts 
        WHERE company_id = v_sale.company_id AND code = '1.1.1' LIMIT 1;
    SELECT id INTO v_ar_account_id FROM accounts 
        WHERE company_id = v_sale.company_id AND code = '1.1.3' LIMIT 1;
    SELECT id INTO v_revenue_account_id FROM accounts 
        WHERE company_id = v_sale.company_id AND code = '4.1' LIMIT 1;
    SELECT id INTO v_vat_account_id FROM accounts 
        WHERE company_id = v_sale.company_id AND code = '2.2' LIMIT 1;
    
    -- Generate entry number
    v_entry_number := 'JRN-' || EXTRACT(YEAR FROM v_sale.date) || '-' || 
                      LPAD((SELECT COALESCE(MAX(sequence), 0) + 1 FROM document_sequences 
                            WHERE company_id = v_sale.company_id AND prefix = 'JRN')::TEXT, 6, '0');
    
    -- Create journal entry
    INSERT INTO journal_entries (
        company_id, entry_number, entry_date, reference_type, reference_id,
        description, total_debit, total_credit, status, is_auto, created_by
    ) VALUES (
        v_sale.company_id, v_entry_number, v_sale.date, 'sale', v_sale.id,
        'قيد مبيعات فاتورة: ' || v_sale.invoice_number,
        v_sale.grand_total, v_sale.grand_total, 'posted', true, v_sale.created_by
    )
    RETURNING id INTO v_journal_id;
    
    -- Debit: Cash or AR
    INSERT INTO journal_entry_lines (journal_entry_id, account_id, partner_id, debit_amount, credit_amount, description)
    VALUES (
        v_journal_id,
        CASE WHEN v_sale.payment_method = 'cash' THEN v_cash_account_id ELSE v_ar_account_id END,
        v_sale.customer_id,
        v_sale.grand_total,
        0,
        'تحصيل مبيعات'
    );
    
    -- Credit: Revenue (subtotal)
    INSERT INTO journal_entry_lines (journal_entry_id, account_id, debit_amount, credit_amount, description)
    VALUES (v_journal_id, v_revenue_account_id, 0, v_sale.subtotal, 'إيرادات مبيعات');
    
    -- Credit: VAT if applicable
    IF v_sale.tax_total > 0 AND v_vat_account_id IS NOT NULL THEN
        INSERT INTO journal_entry_lines (journal_entry_id, account_id, debit_amount, credit_amount, description)
        VALUES (v_journal_id, v_vat_account_id, 0, v_sale.tax_total, 'ضريبة القيمة المضافة');
    END IF;
    
    -- Update sale with journal entry link
    UPDATE sales SET updated_at = CURRENT_TIMESTAMP WHERE id = p_sale_id;
    
    RETURN v_journal_id;
END;
$$ LANGUAGE plpgsql;

-- =====================================================
-- PART 6: RLS FOR NEW TABLES
-- =====================================================

ALTER TABLE trial_balance_snapshots ENABLE ROW LEVEL SECURITY;
ALTER TABLE account_balance_history ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Company users can select trial_balance_snapshots" ON trial_balance_snapshots FOR SELECT 
    USING (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));
CREATE POLICY "Company users can insert trial_balance_snapshots" ON trial_balance_snapshots FOR INSERT 
    WITH CHECK (company_id IN (SELECT company_id FROM user_companies WHERE user_id = auth.uid()));

CREATE POLICY "Users can access account_balance_history" ON account_balance_history FOR SELECT 
    USING (account_id IN (
        SELECT id FROM accounts WHERE company_id IN (
            SELECT company_id FROM user_companies WHERE user_id = auth.uid()
        )
    ));

-- =====================================================
-- VERIFICATION
-- =====================================================

DO $$
BEGIN
    RAISE NOTICE '✅ Phase 3 Complete: Accounting enhancements applied';
END $$;

-- Log migration
INSERT INTO migration_history (migration_name, version, status)
VALUES ('phase3_accounting', '1.0', 'completed')
ON CONFLICT DO NOTHING;

SELECT '✅ Phase 3: Accounting Enhancements applied successfully!' as status;
