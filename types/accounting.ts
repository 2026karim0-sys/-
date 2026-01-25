/**
 * Accounting Types - أنواع المحاسبة
 * المتوافقة مع قاعدة البيانات الجديدة (Supabase)
 */

import { Database } from './supabase-database';

// Base Types from Database
type FiscalYearRow = Database['public']['Tables']['fiscal_years']['Row'];
type AccountRow = Database['public']['Tables']['accounts']['Row'];
type JournalEntryRow = Database['public']['Tables']['journal_entries']['Row'];
type JournalEntryLineRow = Database['public']['Tables']['journal_entry_lines']['Row'];
type AccountTypeRow = Database['public']['Tables']['account_types']['Row'];

// =================== السنوات المالية ===================

export interface FiscalYear extends FiscalYearRow {
    // Additional computed frontend props can go here
}

// =================== أنواع الحسابات ===================

export type AccountTypeCode = 'asset' | 'liability' | 'equity' | 'revenue' | 'expense';
export type NormalBalance = 'debit' | 'credit';

export interface AccountType extends AccountTypeRow {
    code: AccountTypeCode;
    normal_balance: NormalBalance;
    report_type: 'balance_sheet' | 'income_statement';
}

// =================== الحسابات ===================

export interface Account extends AccountRow {
    account_type: AccountTypeCode; // Mapped from relation
    normal_balance: NormalBalance;
}

export type AccountInsert = Database['public']['Tables']['accounts']['Insert'];
export type AccountUpdate = Database['public']['Tables']['accounts']['Update'];

// =================== القيود المحاسبية ===================

export type JournalEntryStatus = 'draft' | 'posted' | 'reversed';
export type ReferenceType = 'sale' | 'purchase' | 'expense' | 'payment' | 'receipt' | 'manual';

export interface JournalEntry extends JournalEntryRow {
    status: JournalEntryStatus | null;
    reference_type: ReferenceType | null;

    // Relations
    lines?: JournalEntryLine[];
}

export interface JournalEntryLine extends JournalEntryLineRow {
    // Relations
    account?: Account;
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
