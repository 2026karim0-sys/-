/**
 * Accounting Service - خدمة المحاسبة
 * المتوافقة مع Schema V6 (Clean Rebuild)
 */

import { supabase } from '../lib/supabaseClient';
import type {
    Account,
    JournalEntry,
    JournalEntryLine,
    InsertType
} from '../types/supabase-helpers';

// Cache for performance (optional, resets on reload)
let cachedAccounts: Account[] = [];

export interface JournalEntryWithLines extends JournalEntry {
    lines: JournalEntryLine[];
}

export interface CreateJournalEntryData {
    entry: Omit<InsertType<'journal_entries'>, 'entry_number' | 'total_debit' | 'total_credit' | 'company_id' | 'created_by'>;
    lines: Omit<InsertType<'journal_entry_lines'>, 'journal_entry_id' | 'company_id'>[];
}

export const AccountingService = {
    // ========================================
    // ACCOUNTS
    // ========================================

    async getAccounts(companyId: string): Promise<Account[]> {
        const { data, error } = await (supabase as any)
            .from('accounts')
            .select(`
                *,
                account_types ( code, name_ar, name_en, normal_balance, report_type )
            `)
            .eq('company_id', companyId)
            .eq('is_active', true)
            .order('code');

        if (!error && data) {
            cachedAccounts = data;
            return data;
        }
        return [];
    },

    async getPostableAccounts(companyId: string): Promise<Account[]> {
        const { data } = await (supabase as any)
            .from('accounts')
            .select('*')
            .eq('company_id', companyId)
            .eq('allow_transactions', true)
            .eq('is_active', true);
        return data || [];
    },

    // ========================================
    // JOURNAL ENTRIES
    // ========================================

    async getJournalEntries(
        companyId: string,
        options?: { status?: string; limit?: number }
    ): Promise<JournalEntry[]> {
        let query = (supabase as any)
            .from('journal_entries')
            .select('*')
            .eq('company_id', companyId)
            .order('entry_date', { ascending: false });

        if (options?.status) query = query.eq('status', options.status);
        if (options?.limit) query = query.limit(options.limit);

        const { data } = await query;
        return data || [];
    },

    async getJournalEntryWithLines(entryId: string): Promise<JournalEntryWithLines | null> {
        const { data: entry } = await (supabase as any)
            .from('journal_entries')
            .select('*')
            .eq('id', entryId)
            .single();

        if (!entry) return null;

        const { data: lines } = await (supabase as any)
            .from('journal_entry_lines')
            .select(`
                *,
                accounts ( code, name )
            `)
            .eq('journal_entry_id', entryId)
            .order('line_number');

        return { ...entry, lines: lines || [] };
    },

    async createJournalEntry(
        data: CreateJournalEntryData,
        context: { userId: string; companyId: string }
    ): Promise<JournalEntryWithLines> {
        // Validation
        const totalDebit = data.lines.reduce((sum, l) => sum + (l.debit_amount || 0), 0);
        const totalCredit = data.lines.reduce((sum, l) => sum + (l.credit_amount || 0), 0);

        if (Math.abs(totalDebit - totalCredit) > 0.01) {
            throw new Error(`Unbalanced Entry: Debit ${totalDebit} != Credit ${totalCredit}`);
        }

        const entryNumber = `JE-${Date.now()}`; // Temporary generation logic

        // 1. Insert Header
        const entryPayload: InsertType<'journal_entries'> = {
            company_id: context.companyId,
            entry_number: entryNumber,
            entry_date: data.entry.entry_date,
            description: data.entry.description,
            reference_type: data.entry.reference_type,
            reference_id: data.entry.reference_id,
            total_debit: totalDebit,
            total_credit: totalCredit,
            status: 'posted', // Auto-post for now
            created_by: context.userId,
            created_at: new Date().toISOString()
        };

        const { data: entry, error: entryError } = await (supabase as any)
            .from('journal_entries')
            .insert(entryPayload)
            .select()
            .single();

        if (entryError) throw entryError;

        // 2. Insert Lines
        const linesPayload = data.lines.map((line, index) => ({
            journal_entry_id: entry.id,
            account_id: line.account_id,
            line_number: index + 1,
            description: line.description || data.entry.description,
            debit_amount: line.debit_amount || 0,
            credit_amount: line.credit_amount || 0,
            currency: line.currency || 'SAR',
            exchange_rate: 1
        }));

        const { data: lines, error: linesError } = await (supabase as any)
            .from('journal_entry_lines')
            .insert(linesPayload)
            .select();

        if (linesError) throw linesError;

        return { ...entry, lines: lines as JournalEntryLine[] };
    },

    // ========================================
    // BALANCES
    // ========================================

    async getAccountBalance(accountId: string): Promise<number> {
        const { data } = await (supabase as any)
            .from('accounts')
            .select('current_balance')
            .eq('id', accountId)
            .single();
        return data?.current_balance || 0;
    }
};
