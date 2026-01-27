/**
 * Accounts Service - خدمة شجرة الحسابات
 * Inherits from BaseService for standardized data access
 */

import { supabase } from '../lib/supabaseClient';
import { BaseService } from './baseService';
import { Account, AccountBalance, TrialBalanceRow } from '../types/accounting';

export class AccountsService extends BaseService<'accounts'> {
    constructor() {
        super('accounts');
    }

    /**
     * جلب جميع الحسابات
     */
    async getAll(): Promise<Account[]> {
        const companyId = await this.getCompanyId();
        if (!companyId) return [];

        const { data, error } = await supabase
            .from(this.tableName)
            .select('*')
            .eq('company_id', companyId)
            .eq('is_active', true)
            .order('code');

        if (error) {
            console.error('Error fetching accounts:', error);
            return [];
        }

        return (data || []) as Account[];
    }

    /**
     * جلب حساب بالكود
     */
    async getByCode(code: string): Promise<Account | null> {
        const companyId = await this.getCompanyId();
        if (!companyId) return null;

        const { data, error } = await supabase
            .from(this.tableName)
            .select('*')
            .eq('company_id', companyId)
            .eq('code', code)
            .maybeSingle();

        if (error) return null;
        return data as Account;
    }

    /**
     * جلب أرصدة الحسابات
     * يستخدم view خاصة في قاعدة البيانات
     */
    async getBalances(): Promise<AccountBalance[]> {
        const companyId = await this.getCompanyId();
        if (!companyId) return [];

        const { data, error } = await supabase
            .from('vw_account_balances')
            .select('*')
            .eq('company_id', companyId);

        if (error) {
            console.error('Error fetching balances:', error);
            return [];
        }

        return data || [];
    }

    /**
     * جلب ميزان المراجعة
     */
    async getTrialBalance(): Promise<TrialBalanceRow[]> {
        const companyId = await this.getCompanyId();
        if (!companyId) return [];

        const { data, error } = await supabase
            .from('vw_trial_balance')
            .select('*')
            .eq('company_id', companyId);

        if (error) {
            console.error('Error fetching trial balance:', error);
            return [];
        }

        return data || [];
    }

    /**
     * جلب حسابات حسب النوع
     */
    async getByType(type: string): Promise<Account[]> {
        const companyId = await this.getCompanyId();
        if (!companyId) return [];

        const { data, error } = await supabase
            .from(this.tableName)
            .select('*')
            .eq('company_id', companyId)
            .eq('account_type', type)
            .eq('is_active', true)
            .eq('allow_transactions', true)
            .order('code');

        // Correction: 'allow_transactions' needs to be checked if it exists on type or query
        // If not in type, use .eq('allow_transactions', true)

        if (error) return [];
        return (data || []) as Account[];
    }

    /**
     * جلب الحسابات الفرعية
     */
    async getChildren(parentId: string): Promise<Account[]> {
        const { data, error } = await supabase
            .from(this.tableName)
            .select('*')
            .eq('parent_id', parentId)
            .eq('is_active', true)
            .order('code');

        if (error) return [];
        return (data || []) as Account[];
    }
}

export const accountsService = new AccountsService();
