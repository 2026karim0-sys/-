
import React, { createContext, useContext, useState, useCallback, useEffect } from 'react';
import { FinancialEntry, Expense, RecurringExpense } from '../types';
import { logger } from '../lib/logger';
import { useApp } from './AppContext';
import { useUser } from './app/UserContext';
import { expensesService } from '../services/expensesService';
import { AutoJournalService } from '../services/autoJournalService';

interface FinanceContextValue {
    transactions: FinancialEntry[];
    addTransaction: (entry: FinancialEntry) => void;
    expenses: any[]; // Using any to facilitate migration
    addExpense: (expense: any) => Promise<void>;
    deleteExpense: (id: string) => Promise<void>;
    recurringExpenses: RecurringExpense[];
    addRecurringExpense: (re: RecurringExpense) => void;
    deleteRecurringExpense: (id: string) => void;
    expenseCategories: string[];
    addExpenseCategory: (cat: string) => void;
    deleteExpenseCategory: (cat: string) => void;
    financialSummary: string;
    loading: boolean;
    refreshData: () => Promise<void>;
}

const FinanceContext = createContext<FinanceContextValue | undefined>(undefined);

export const FinanceProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
    const { showNotification } = useApp();
    const { user, companyId } = useUser();

    // Transactions might be better fetched from Journal Entries in the future
    const [transactions, setTransactions] = useState<FinancialEntry[]>([]);
    const [expenses, setExpenses] = useState<any[]>([]);
    const [recurringExpenses, setRecurringExpenses] = useState<RecurringExpense[]>([]);
    const [expenseCategories, setExpenseCategories] = useState<string[]>([]);

    const [loading, setLoading] = useState(false);

    const refreshData = useCallback(async () => {
        if (!companyId) return;

        setLoading(true);
        try {
            // Parallel fetch for better performance
            const [fetchedExpenses, fetchedCategories, fetchedRecurring] = await Promise.all([
                expensesService.getAll(companyId),
                expensesService.getCategories(companyId),
                expensesService.getRecurring(companyId)
            ]);

            setExpenses(fetchedExpenses);
            setExpenseCategories(fetchedCategories);
            setRecurringExpenses(fetchedRecurring);

            // TODO: Fetch other financial data if needed
        } catch (error) {
            console.error('Error fetching finance data:', error);
            showNotification('فشل تحديث البيانات المالية', 'error');
        } finally {
            setLoading(false);
        }
    }, [companyId, showNotification]);

    useEffect(() => {
        if (companyId) {
            refreshData();
        }
    }, [companyId, refreshData]);

    const addTransaction = useCallback((tr: FinancialEntry) => {
        setTransactions(prev => [tr, ...prev]);
        logger.debug('Transaction added', { trId: tr.id });
    }, []);

    const addExpense = useCallback(async (expense: any) => {
        if (!companyId || !user?.id) return;
        try {
            const added = await expensesService.create(companyId, expense);
            if (added) {
                // 🔗 إنشاء القيد المحاسبي تلقائياً
                try {
                    const journalSuccess = await AutoJournalService.createExpenseEntry(
                        {
                            id: added.id,
                            expense_number: (added as any).expense_number || `EXP-${added.id.slice(0, 8)}`,
                            expense_date: (added as any).expense_date || added.date,
                            amount: added.amount || 0,
                            description: added.description || 'مصروف',
                            expense_account_id: (added as any).expense_account_id
                        },
                        companyId,
                        user.id
                    );
                    if (journalSuccess) {
                        console.log('✅ Journal entry created for expense:', added.id);
                    } else {
                        console.warn('⚠️ Failed to create journal entry for expense:', added.id);
                    }
                } catch (journalError) {
                    console.error('❌ Error creating journal entry:', journalError);
                }

                setExpenses(prev => [added, ...prev]);

                // Add to transactions locally for UI feedback (optional)
                addTransaction({
                    id: added.id,
                    date: added.date || new Date().toISOString(),
                    description: `مصروف: ${added.description}`,
                    amount: -(added.amount || 0),
                    currency: 'SAR',
                    account: 'مصاريف', // Should match chart of accounts
                    category: (added as any).category || (added as any).description || 'عام',

                });

                showNotification('تم إضافة المصروف بنجاح');
            }
        } catch (error) {
            console.error('Error adding expense:', error);
            showNotification('فشل إضافة المصروف', 'error');
        }
    }, [companyId, user?.id, showNotification, addTransaction]);

    const deleteExpense = useCallback(async (id: string) => {
        if (!companyId) return;
        try {
            await expensesService.delete(id);
            setExpenses(prev => prev.filter(e => e.id !== id));
            showNotification('تم حذف المصروف');
        } catch (error) {
            console.error('Error deleting expense:', error);
            showNotification('فشل حذف المصروف', 'error');
        }
    }, [companyId, showNotification]);

    const addRecurringExpense = useCallback(async (re: RecurringExpense) => {
        if (!companyId) return;
        try {
            const added = await expensesService.addRecurring(companyId, re);
            if (added) {
                setRecurringExpenses(prev => [added, ...prev]);
                showNotification('تم إضافة المصروف المتكرر');
            }
        } catch (error) {
            console.error('Error adding recurring:', error);
            showNotification('فشل حفظ المصروف المتكرر', 'error');
        }
    }, [companyId, showNotification]);

    const deleteRecurringExpense = useCallback(async (id: string) => {
        if (!companyId) return;
        try {
            const success = await expensesService.deleteRecurring(id);
            if (success) {
                setRecurringExpenses(prev => prev.filter(re => re.id !== id));
                showNotification('تم حذف المصروف المتكرر');
            }
        } catch (error) {
            console.error('Error deleting recurring:', error);
        }
    }, [companyId, showNotification]);

    const addExpenseCategory = useCallback(async (cat: string) => {
        if (!companyId) return;
        try {
            const success = await expensesService.addCategory(companyId, cat);
            if (success) {
                setExpenseCategories(prev => [...prev, cat]);
            }
        } catch (error) {
            console.error('Error adding category:', error);
            showNotification('فشل إضافة التصنيف', 'error');
        }
    }, [companyId, showNotification]);

    const deleteExpenseCategory = useCallback(async (cat: string) => {
        if (!companyId) return;
        try {
            const success = await expensesService.deleteCategory(companyId, cat);
            if (success) {
                setExpenseCategories(prev => prev.filter(c => c !== cat));
                showNotification('تم حذف التصنيف');
            }
        } catch (error) {
            console.error('Error deleting category:', error);
        }
    }, [companyId, showNotification]);

    const value = React.useMemo<FinanceContextValue>(() => ({
        transactions,
        addTransaction,
        expenses,
        addExpense,
        deleteExpense,
        recurringExpenses,
        addRecurringExpense,
        deleteRecurringExpense,
        expenseCategories,
        addExpenseCategory,
        deleteExpenseCategory,
        financialSummary: '',
        loading,
        refreshData
    }), [
        transactions,
        addTransaction,
        expenses,
        addExpense,
        deleteExpense,
        recurringExpenses,
        addRecurringExpense,
        deleteRecurringExpense,
        expenseCategories,
        addExpenseCategory,
        deleteExpenseCategory,
        loading,
        refreshData
    ]);

    return <FinanceContext.Provider value={value}>{children}</FinanceContext.Provider>;
};

export const useFinance = () => {
    const context = useContext(FinanceContext);
    if (context === undefined) {
        throw new Error('useFinance must be used within a FinanceProvider');
    }
    return context;
};

/**
 * Safe version of useFinance that returns fallback values instead of throwing
 * Use this in components that may render before providers are fully initialized
 */
export const useFinanceSafe = (): FinanceContextValue => {
    const context = useContext(FinanceContext);
    if (context === undefined) {
        // Return safe fallback values
        return {
            transactions: [],
            addTransaction: () => { },
            expenses: [],
            addExpense: async () => { },
            deleteExpense: async () => { },
            recurringExpenses: [],
            addRecurringExpense: () => { },
            deleteRecurringExpense: () => { },
            expenseCategories: [],
            addExpenseCategory: () => { },
            deleteExpenseCategory: () => { },
            financialSummary: '',
            loading: true,
            refreshData: async () => { }
        };
    }
    return context;
};

