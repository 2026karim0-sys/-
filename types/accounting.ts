import { Database } from './supabase-database';
import {
    Account as DBAccount,
    AccountType as DBAccountType,
    JournalEntry as DBJournalEntry,
    JournalEntryLine as DBJournalEntryLine,
    EntryStatus
} from './database';

// Base Types from Database
type FiscalYearRow = Database['public']['Tables']['fiscal_years']['Row'];
// Accounts are handled below

// =================== السنوات المالية ===================

export interface FiscalYear extends FiscalYearRow {
    // Additional computed frontend props can go here
}

// =================== أنواع الحسابات ===================

export type AccountTypeCode = DBAccountType;
export type NormalBalance = 'debit' | 'credit';

export interface AccountTypeRow {
    id: string;
    name: string;
    code: string;
}

export interface AccountTypeExtended extends AccountTypeRow {
    code: string;
    normal_balance: NormalBalance;
    report_type: 'balance_sheet' | 'income_statement';
}

// =================== الحسابات ===================

export interface Account extends Omit<DBAccount, 'level'> {
    normal_balance?: NormalBalance;
    level?: number;
    children?: Account[];
}

export type AccountInsert = Database['public']['Tables']['accounts']['Insert'];
export type AccountUpdate = Database['public']['Tables']['accounts']['Update'];

// =================== القيود المحاسبية ===================

export type JournalEntryStatus = EntryStatus;
export type ReferenceType = 'sale' | 'purchase' | 'expense' | 'payment' | 'receipt' | 'manual';

export interface JournalEntry extends Omit<DBJournalEntry, 'status'> {
    status: JournalEntryStatus | null;
    lines?: JournalEntryLine[];
    reference_type?: ReferenceType;
    // DB has source_id/source_type, we might map them or use them directly
}

export interface JournalEntryLine extends DBJournalEntryLine {
    account?: Account;
    party_type?: string; // DB might not have this on line, check schema
    party_id?: string;
}

export interface CreateJournalEntryData {
    entry_date: string;
    description: string;
    reference_type?: ReferenceType;
    reference_id?: string;
    reference_number?: string;
    lines: {
        account_id: string;
        description?: string;
        debit_amount: number;
        credit_amount: number;
        party_type?: string;
        party_id?: string;
    }[];
}



// =================== أسعار الصرف ===================

export type ExchangeRate = Database['public']['Tables']['exchange_rates']['Row'];

// =================== الأرصدة ===================
// Views or Computed tables

export interface TrialBalanceRow {
    account_id?: string;
    company_id: string;
    code: string;
    name: string;
    account_type: AccountTypeCode;
    debit_balance: number;
    credit_balance: number;
}

export interface AccountBalance {
    account_id: string;
    company_id: string;
    debit_balance: number;
    credit_balance: number;
    current_balance: number;
    last_updated: string;
}

// =================== دوال مساعدة ===================

/**
 * التحقق من توازن القيد
 */
export function isEntryBalanced(lines: { debit_amount: number; credit_amount: number }[]): boolean {
    const totalDebit = lines.reduce((sum, l) => sum + (l.debit_amount || 0), 0);
    const totalCredit = lines.reduce((sum, l) => sum + (l.credit_amount || 0), 0);
    return Math.abs(totalDebit - totalCredit) < 0.01;
}

/**
 * حساب إجمالي المدين والدائن
 */
export function calculateEntryTotals(lines: { debit_amount: number; credit_amount: number }[]): {
    totalDebit: number;
    totalCredit: number;
} {
    return {
        totalDebit: lines.reduce((sum, l) => sum + (l.debit_amount || 0), 0),
        totalCredit: lines.reduce((sum, l) => sum + (l.credit_amount || 0), 0)
    };
}
