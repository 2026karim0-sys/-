/**
 * Journal Entries Service - خدمة القيود المحاسبية
 * Inherits from BaseService for standardized operations
 */

import { supabase, generateUUID, getCurrentTimestamp } from '../lib/supabaseClient';
import { BaseService } from './baseService';
import {
    JournalEntry,
    CreateJournalEntryData,
    isEntryBalanced,
    calculateEntryTotals
} from '../types/accounting';

export class JournalEntriesService extends BaseService<'journal_entries'> {
    constructor() {
        super('journal_entries');
    }

    /**
     * جلب القيود المحاسبية
     */
    async getAll(options?: {
        status?: string;
        fromDate?: string;
        toDate?: string;
        limit?: number;
    }): Promise<JournalEntry[]> {
        const companyId = await this.getCompanyId();
        if (!companyId) return [];

        let query = supabase
            .from(this.tableName)
            .select(`
                *,
                lines:journal_entry_lines(
                    *,
                    account:accounts(id, code, name)
                )
            `)
            .eq('company_id', companyId)
            .order('entry_date', { ascending: false });

        if (options?.status) {
            query = query.eq('status', options.status);
        }
        if (options?.fromDate) {
            query = query.gte('entry_date', options.fromDate);
        }
        if (options?.toDate) {
            query = query.lte('entry_date', options.toDate);
        }
        if (options?.limit) {
            query = query.limit(options.limit);
        }

        const { data, error } = await query;

        if (error) {
            console.error('Error fetching journal entries:', error);
            return [];
        }

        return (data || []) as JournalEntry[];
    }

    /**
     * جلب قيد واحد بالتفاصيل
     */
    async getById(id: string): Promise<JournalEntry | null> {
        const { data, error } = await supabase
            .from(this.tableName)
            .select(`
                *,
                lines:journal_entry_lines(
                    *,
                    account:accounts(id, code, name, account_type)
                )
            `)
            .eq('id', id)
            .single();

        if (error) return null;
        return data as JournalEntry;
    }

    /**
     * إنشاء قيد جديد (Custom implementation for transaction-like behavior)
     */
    async createEntry(data: CreateJournalEntryData): Promise<JournalEntry | null> {
        const companyId = await this.getCompanyId();
        if (!companyId) {
            console.error('No company ID');
            return null;
        }

        // التحقق من التوازن
        if (!isEntryBalanced(data.lines)) {
            console.error('Entry is not balanced');
            return null;
        }

        const { totalDebit, totalCredit } = calculateEntryTotals(data.lines);
        const entryId = generateUUID();
        const now = getCurrentTimestamp();

        // 1. إنشاء القيد (Header)
        const { data: entry, error: entryError } = await supabase
            .from(this.tableName)
            .insert({
                id: entryId,
                company_id: companyId,
                entry_date: data.entry_date,
                description: data.description,
                reference_type: data.reference_type,
                reference_id: data.reference_id,
                reference_number: data.reference_number,
                total_debit: totalDebit,
                total_credit: totalCredit,
                status: 'draft',
                created_at: now
            } as any)
            .select()
            .single();

        if (entryError) {
            console.error('Error creating journal entry:', entryError);
            return null;
        }

        // 2. إنشاء البنود (Lines)
        const lines = data.lines.map((line, index) => ({
            id: generateUUID(),
            journal_entry_id: entryId,
            account_id: line.account_id,
            line_number: index + 1,
            description: line.description,
            debit_amount: line.debit_amount,
            credit_amount: line.credit_amount,
            party_type: line.party_type,
            party_id: line.party_id,
            created_at: now
        }));

        const { error: linesError } = await supabase
            .from('journal_entry_lines')
            .insert(lines);

        if (linesError) {
            console.error('Error creating journal entry lines:', linesError);
            // Rollback: Delete the header if lines fail
            await this.delete(entryId);
            return null;
        }

        return { ...entry, lines } as JournalEntry;
    }

    /**
     * التجاوز على create الأصلية لمنع الاستخدام الخاطئ
     */
    async create(data: any): Promise<any> {
        console.warn('Use createEntry() for journal entries to ensure integrity');
        return super.create(data);
    }

    /**
     * اعتماد قيد (Post)
     */
    async post(id: string): Promise<boolean> {
        const { error } = await supabase
            .from(this.tableName)
            .update({
                status: 'posted',
                posted_at: getCurrentTimestamp(),
                updated_at: getCurrentTimestamp()
            } as any)
            .eq('id', id)
            .eq('status', 'draft');

        if (error) {
            console.error('Error posting entry:', error);
            return false;
        }

        return true;
    }

    /**
     * عكس قيد (Reverse)
     */
    async reverse(id: string, reason: string): Promise<JournalEntry | null> {
        // جلب القيد الأصلي
        const original = await this.getById(id);
        if (!original || original.status !== 'posted') {
            console.error('Cannot reverse non-posted entry');
            return null;
        }

        // إنشاء قيد عكسي
        const reversalData: CreateJournalEntryData = {
            entry_date: getCurrentTimestamp().split('T')[0],
            description: `عكس قيد: ${original.description}`,
            reference_type: 'manual',
            reference_id: id,
            lines: (original.lines || []).map(line => ({
                account_id: line.account_id,
                description: `عكس: ${line.description || ''}`,
                debit_amount: line.credit_amount,   // عكس المبالغ
                credit_amount: line.debit_amount
            }))
        };

        const reversal = await this.createEntry(reversalData);
        if (!reversal) return null;

        // تحديث القيد العكسي لربطه بالأصلي
        await supabase
            .from(this.tableName)
            .update({
                // is_reversal: true, // Check if columns exist
                // reversed_entry_id: id
            } as any)
            .eq('id', reversal.id);

        // تحديث القيد الأصلي ليشار إليه كمعكوس
        await supabase
            .from(this.tableName)
            .update({
                status: 'voided', // Or 'reversed' if exists in enum
                // reversal_entry_id: reversal.id,
                // reversal_reason: reason,
                updated_at: getCurrentTimestamp()
            } as any)
            .eq('id', id);

        // اعتماد القيد العكسي فوراً
        await this.post(reversal.id);

        return reversal;
    }
}

export const journalEntriesService = new JournalEntriesService();
