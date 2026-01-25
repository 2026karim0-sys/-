/**
 * Accounts Service - خدمة شجرة الحسابات
 * Supabase Only - بدون localStorage
 */

import { supabase } from '../lib/supabase';
import { Account, AccountInsert, AccountUpdate, AccountBalance, TrialBalanceRow } from '../types/accounting';

// Helper functions
const generateUUID = (): string => crypto.randomUUID();
const getCurrentTimestamp = (): string => new Date().toISOString();

// Get company ID from user metadata or context
const getCompanyId = async (): Promise<string | null> => {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return null;

    // Try to get from user_companies
    const { data } = await supabase
        .from('user_companies')
        .select('company_id')
        .eq('user_id', user.id)
        .eq('is_active', true)
        .limit(1)
        .single();

    return data?.company_id || null;
};

export const accountsService = {
    /**
     * جلب جميع الحسابات
     */
    async getAll(): Promise<Account[]> {
        try {
            const companyId = await getCompanyId();
            if (!companyId) return [];

            const { data, error } = await supabase
                .from('accounts')
                .select('*')
                .eq('company_id', companyId)
                .eq('is_active', true)
                .order('code');

            if (error) {
                console.error('Error fetching accounts:', error);
                return [];
            }

            return data || [];
        } catch (error) {
            console.error('Error in getAll accounts:', error);
            return [];
        }
    },

    /**
     * جلب حساب واحد
     */
    async getById(id: string): Promise<Account | null> {
        try {
            const { data, error } = await supabase
                .from('accounts')
                .select('*')
                .eq('id', id)
                .single();

            if (error) return null;
            return data;
        } catch {
            return null;
        }
    },

    /**
     * جلب حساب بالكود
     */
    async getByCode(code: string): Promise<Account | null> {
        try {
            const companyId = await getCompanyId();
            if (!companyId) return null;

            const { data, error } = await supabase
                .from('accounts')
                .select('*')
                .eq('company_id', companyId)
                .eq('code', code)
                .single();

            if (error) return null;
            return data;
        } catch {
            return null;
        }
    },

    /**
     * إنشاء حساب جديد
     */
    async create(account: AccountInsert): Promise<Account | null> {
        try {
            const companyId = await getCompanyId();
            if (!companyId) return null;

            const { data, error } = await supabase
                .from('accounts')
                .insert({
                    id: generateUUID(),
                    ...account,
                    company_id: companyId,
                    created_at: getCurrentTimestamp()
                } as never)
                .select()
                .single();

            if (error) {
                console.error('Error creating account:', error);
                return null;
            }

            return data;
        } catch (error) {
            console.error('Error in create account:', error);
            return null;
        }
    },

    /**
     * تحديث حساب
     */
    async update(id: string, updates: AccountUpdate): Promise<Account | null> {
        try {
            const { data, error } = await supabase
                .from('accounts')
                .update(updates as never)
                .eq('id', id)
                .select()
                .single();

            if (error) {
                console.error('Error updating account:', error);
                return null;
            }

            return data;
        } catch {
            return null;
        }
    },

    /**
     * حذف حساب (soft delete)
     */
    async delete(id: string): Promise<boolean> {
        try {
            const { error } = await supabase
                .from('accounts')
                .update({ is_active: false } as never)
                .eq('id', id);

            return !error;
        } catch {
            return false;
        }
    },

    /**
     * جلب أرصدة الحسابات
     */
    async getBalances(): Promise<AccountBalance[]> {
        try {
            const companyId = await getCompanyId();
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
        } catch {
            return [];
        }
    },

    /**
     * جلب ميزان المراجعة
     */
    async getTrialBalance(): Promise<TrialBalanceRow[]> {
        try {
            const companyId = await getCompanyId();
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
        } catch {
            return [];
        }
    },

    /**
     * جلب حسابات حسب النوع
     */
    async getByType(type: string): Promise<Account[]> {
        try {
            const companyId = await getCompanyId();
            if (!companyId) return [];

            const { data, error } = await supabase
                .from('accounts')
                .select('*')
                .eq('company_id', companyId)
                .eq('account_type', type)
                .eq('is_active', true)
                .eq('allow_transactions', true)
                .order('code');

            if (error) return [];
            return data || [];
        } catch {
            return [];
        }
    },

    /**
     * جلب الحسابات الفرعية
     */
    async getChildren(parentId: string): Promise<Account[]> {
        try {
            const { data, error } = await supabase
                .from('accounts')
                .select('*')
                .eq('parent_id', parentId)
                .eq('is_active', true)
                .order('code');

            if (error) return [];
            return data || [];
        } catch {
            return [];
        }
    }
};

export default accountsService;
