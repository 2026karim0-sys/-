/**
 * Accounting Context - سياق المحاسبة
 * يوفر القيود المحاسبية والحسابات من Supabase
 */

import React, { createContext, useContext, useState, useCallback, useEffect } from 'react';
import { useUser } from './app/UserContext';
import { useApp } from './AppContext';
import { journalEntriesService } from '../services/journalEntriesService';
import { accountsService } from '../services/accountsService';

interface JournalEntry {
    id: string;
    entry_number: string;
    entry_date: string;
    description: string;
    total_debit: number;
    total_credit: number;
    status: string;
    reference_type?: string;
    reference_id?: string;
    is_auto?: boolean;
    lines?: JournalEntryLine[];
    created_at?: string;
}

interface JournalEntryLine {
    id: string;
    account_id: string;
    description?: string;
    debit_amount: number;
    credit_amount: number;
    account?: {
        id: string;
        code: string;
        name: string;
    };
}

interface Account {
    id: string;
    code: string;
    name_ar: string;
    name_en?: string;
    account_type_id?: string;
    parent_id?: string;
    level?: number;
    is_active: boolean;
    balance?: number;
}

// Using 'any' to avoid conflicts with imported types
interface AccountingContextValue {
    // القيود المحاسبية
    journalEntries: any[];
    addJournalEntry: (entry: any) => Promise<any>;
    postJournalEntry: (id: string) => Promise<boolean>;
    reverseJournalEntry: (id: string, reason: string) => Promise<any>;
    deleteJournalEntry: (id: string) => Promise<boolean>;

    // الحسابات
    accounts: any[];
    addAccount: (account: any) => Promise<any>;
    updateAccount: (id: string, updates: any) => Promise<any>;
    deleteAccount: (id: string) => Promise<boolean>;

    // إحصائيات
    totalDebit: number;
    totalCredit: number;
    entriesCount: number;

    loading: boolean;
    refreshData: () => Promise<void>;
}

const AccountingContext = createContext<AccountingContextValue | undefined>(undefined);

export const AccountingProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
    const { showNotification } = useApp();
    const { companyId } = useUser();

    const [journalEntries, setJournalEntries] = useState<any[]>([]);
    const [accounts, setAccounts] = useState<any[]>([]);
    const [loading, setLoading] = useState(false);

    // تحميل البيانات
    const refreshData = useCallback(async () => {
        if (!companyId) return;

        setLoading(true);
        try {
            const [fetchedEntries, fetchedAccounts] = await Promise.all([
                journalEntriesService.getAll({ limit: 100 }),
                accountsService.getAll()
            ]);

            setJournalEntries(fetchedEntries || []);
            setAccounts(fetchedAccounts || []);
        } catch (error) {
            console.error('Error fetching accounting data:', error);
            showNotification('فشل تحديث البيانات المحاسبية', 'error');
        } finally {
            setLoading(false);
        }
    }, [companyId, showNotification]);

    useEffect(() => {
        if (companyId) {
            refreshData();
        }
    }, [companyId, refreshData]);

    // إضافة قيد
    const addJournalEntry = useCallback(async (entry: any): Promise<any> => {
        try {
            const created = await journalEntriesService.create(entry);
            if (created) {
                setJournalEntries(prev => [created, ...prev]);
                showNotification('تم إنشاء القيد بنجاح', 'success');
                return created;
            }
            return null;
        } catch (error) {
            console.error('Error adding journal entry:', error);
            showNotification('فشل إنشاء القيد', 'error');
            return null;
        }
    }, [showNotification]);

    // اعتماد قيد
    const postJournalEntry = useCallback(async (id: string): Promise<boolean> => {
        try {
            const success = await journalEntriesService.post(id);
            if (success) {
                setJournalEntries(prev =>
                    prev.map(e => e.id === id ? { ...e, status: 'posted' } : e)
                );
                showNotification('تم اعتماد القيد', 'success');
            }
            return success;
        } catch (error) {
            console.error('Error posting entry:', error);
            return false;
        }
    }, [showNotification]);

    // عكس قيد
    const reverseJournalEntry = useCallback(async (id: string, reason: string): Promise<any> => {
        try {
            const reversal = await journalEntriesService.reverse(id, reason);
            if (reversal) {
                await refreshData();
                showNotification('تم عكس القيد بنجاح', 'success');
            }
            return reversal;
        } catch (error) {
            console.error('Error reversing entry:', error);
            return null;
        }
    }, [refreshData, showNotification]);

    // حذف قيد
    const deleteJournalEntry = useCallback(async (id: string): Promise<boolean> => {
        try {
            const success = await journalEntriesService.delete(id);
            if (success) {
                setJournalEntries(prev => prev.filter(e => e.id !== id));
                showNotification('تم حذف القيد', 'success');
            }
            return success;
        } catch (error) {
            console.error('Error deleting entry:', error);
            return false;
        }
    }, [showNotification]);

    // إضافة حساب
    const addAccount = useCallback(async (account: any): Promise<any> => {
        if (!companyId) return null;
        try {
            const created = await accountsService.create(account);
            if (created) {
                setAccounts(prev => [...prev, created]);
                showNotification('تم إنشاء الحساب', 'success');
                return created;
            }
            return null;
        } catch (error) {
            console.error('Error adding account:', error);
            return null;
        }
    }, [companyId, showNotification]);

    // تحديث حساب
    const updateAccount = useCallback(async (id: string, updates: any): Promise<any> => {
        try {
            const updated = await accountsService.update(id, updates);
            if (updated) {
                setAccounts(prev => prev.map(a => a.id === id ? updated : a));
                showNotification('تم تحديث الحساب', 'success');
                return updated;
            }
            return null;
        } catch (error) {
            console.error('Error updating account:', error);
            return null;
        }
    }, [showNotification]);

    // حذف حساب
    const deleteAccount = useCallback(async (id: string): Promise<boolean> => {
        try {
            const success = await accountsService.delete(id);
            if (success) {
                setAccounts(prev => prev.filter(a => a.id !== id));
                showNotification('تم حذف الحساب', 'success');
            }
            return success;
        } catch (error) {
            console.error('Error deleting account:', error);
            return false;
        }
    }, [showNotification]);

    // إحصائيات
    const totalDebit = journalEntries
        .filter(e => e.status === 'posted')
        .reduce((sum, e) => sum + (e.total_debit || 0), 0);

    const totalCredit = journalEntries
        .filter(e => e.status === 'posted')
        .reduce((sum, e) => sum + (e.total_credit || 0), 0);

    const value = React.useMemo<AccountingContextValue>(() => ({
        journalEntries,
        addJournalEntry,
        postJournalEntry,
        reverseJournalEntry,
        deleteJournalEntry,
        accounts,
        addAccount,
        updateAccount,
        deleteAccount,
        totalDebit,
        totalCredit,
        entriesCount: journalEntries.length,
        loading,
        refreshData
    }), [
        journalEntries,
        addJournalEntry,
        postJournalEntry,
        reverseJournalEntry,
        deleteJournalEntry,
        accounts,
        addAccount,
        updateAccount,
        deleteAccount,
        totalDebit,
        totalCredit,
        loading,
        refreshData
    ]);

    return (
        <AccountingContext.Provider value={value}>
            {children}
        </AccountingContext.Provider>
    );
};

export const useAccounting = () => {
    const context = useContext(AccountingContext);
    if (context === undefined) {
        throw new Error('useAccounting must be used within an AccountingProvider');
    }
    return context;
};

/**
 * Safe version for components that may render before provider
 */
export const useAccountingSafe = (): AccountingContextValue => {
    const context = useContext(AccountingContext);
    if (context === undefined) {
        return {
            journalEntries: [],
            addJournalEntry: async () => null,
            postJournalEntry: async () => false,
            reverseJournalEntry: async () => null,
            deleteJournalEntry: async () => false,
            accounts: [],
            addAccount: async () => null,
            updateAccount: async () => null,
            deleteAccount: async () => false,
            totalDebit: 0,
            totalCredit: 0,
            entriesCount: 0,
            loading: true,
            refreshData: async () => { }
        };
    }
    return context;
};

export default AccountingContext;
