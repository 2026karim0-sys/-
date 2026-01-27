/**
 * Expenses Service - خدمة المصروفات
 * Refactored for Schema V6 (wraps vouchersService with type='payment')
 */

import { vouchersService } from './vouchersService';
import { supabase } from '../lib/supabaseClient';
import type { Voucher } from '../types/supabase-helpers';
import type { Expense } from '../types';

// Helper to map Voucher (DB) -> Expense (Frontend)
const mapVoucherToExpense = (v: Voucher): Expense => {
    // Extract category from description "Category: X" matching our save logic
    // Expected format: "Category: Rent - Office rent for Jan"
    // Or just simple description if no category prefix.

    let category = 'عام';
    let description = v.description || '';

    const catMatch = description.match(/Category: ([^-\n]+)/);
    if (catMatch) {
        category = catMatch[1].trim();
        // Remove "Category: X" and any following dash
        description = description.replace(/Category: [^-\n]+/, '').replace(/^ - /, '').trim();
    }

    // Fallback: If description is empty (e.g. user only selected category), use the category name
    if (!description || description === '-') {
        description = category;
    }

    return {
        id: v.id,
        expenseNumber: v.voucher_number || '---',
        date: v.date,
        category: category,
        description: description,
        amount: v.amount,
        tax: 0, // Vouchers table currently doesn't split tax. Assuming 0
        total: v.amount, // Voucher amount is the total paid
        paymentMethod: 'cash', // Default fallback
        currency: v.currency_code || 'SAR'
    };
};

export const expensesService = {
    /**
     * جلب جميع المصروفات (سندات الصرف)
     */
    async getAll(companyId: string): Promise<Expense[]> {
        const vouchers = await vouchersService.getAll(companyId);
        // Filter payments and map
        return vouchers
            .filter(v => v.type === 'payment')
            .map(mapVoucherToExpense);
    },

    /**
     * جلب مصروفات حسب التصنيف
     */
    async getByCategory(companyId: string, category: string): Promise<Expense[]> {
        const all = await this.getAll(companyId);
        return all.filter(e => e.category === category);
    },

    /**
     * جلب مصروفات بفترة زمنية
     */
    async getByDateRange(
        companyId: string,
        startDate: string,
        endDate: string
    ): Promise<Expense[]> {
        const all = await this.getAll(companyId);
        return all.filter(e => e.date >= startDate && e.date <= endDate);
    },

    /**
     * إنشاء مصروف جديد
     */
    async create(
        companyId: string,
        expense: {
            amount: number;
            category?: string;
            date?: string;
            description?: string;
            currency?: string;
            paymentMethod?: string;
            tax?: number;
            total?: number;
        }
    ): Promise<Expense | null> {
        // Map Expense data to Voucher data
        // We append Category to description to persist it in Vouchers table
        const description = expense.category ? `Category: ${expense.category} - ${expense.description || ''}` : expense.description;

        const voucher = await vouchersService.create(companyId, {
            type: 'payment',
            amount: expense.amount || expense.total || 0, // prefer total if amount is net/undefined
            date: expense.date || new Date().toISOString(),
            description: description || expense.description,
            partner_id: null,
            currency_code: expense.currency
        });

        return voucher ? mapVoucherToExpense(voucher) : null;
    },

    /**
     * تحديث مصروف
     */
    async update(id: string, updates: Partial<Expense>): Promise<Expense | null> {
        // Map updates
        const voucherUpdates: any = {};
        if (updates.total !== undefined) voucherUpdates.amount = updates.total;
        else if (updates.amount !== undefined) voucherUpdates.amount = updates.amount;

        if (updates.date) voucherUpdates.date = updates.date;

        // Complex logic to preserve category if only desc is updated?
        // For simplicity, we just update what is passed. 
        if (updates.description) voucherUpdates.description = updates.description;

        const updatedVoucher = await vouchersService.update(id, voucherUpdates);
        return updatedVoucher ? mapVoucherToExpense(updatedVoucher) : null;
    },

    /**
     * حذف مصروف
     */
    async delete(id: string): Promise<boolean> {
        return await vouchersService.delete(id);
    },

    /**
     * إحصائيات المصروفات
     */
    async getStats(companyId: string): Promise<{
        total: number;
        byCategory: Record<string, number>;
        thisMonth: number;
    }> {
        const expenses = await this.getAll(companyId);

        const now = new Date();
        const thisMonthStart = new Date(now.getFullYear(), now.getMonth(), 1)
            .toISOString().split('T')[0];

        return expenses.reduce((acc, e) => {
            acc.total += e.total;

            const cat = e.category || 'عام';
            acc.byCategory[cat] = (acc.byCategory[cat] || 0) + e.total;

            if (e.date && e.date >= thisMonthStart) {
                acc.thisMonth += e.total;
            }
            return acc;
        }, {
            total: 0,
            byCategory: {} as Record<string, number>,
            thisMonth: 0
        });
    },

    // ==========================================================
    // Categories Management
    // ==========================================================

    async getCategories(companyId: string): Promise<string[]> {
        const { data, error } = await (supabase as any)
            .from('expense_categories')
            .select('name')
            .eq('company_id', companyId)
            .order('name');

        if (error) {
            console.error('Error fetching categories:', error);
            return [];
        }
        return data.map((c: any) => c.name);
    },

    async addCategory(companyId: string, name: string): Promise<boolean> {
        const { error } = await (supabase as any)
            .from('expense_categories')
            .insert({ company_id: companyId, name, description: name });

        if (error) {
            console.error('Error adding category:', error);
            return false;
        }
        return true;
    },

    async deleteCategory(companyId: string, name: string): Promise<boolean> {
        const { error } = await (supabase as any)
            .from('expense_categories')
            .delete()
            .eq('company_id', companyId)
            .eq('name', name);

        if (error) {
            console.error('Error deleting category:', error);
            return false;
        }
        return true;
    },

    // ==========================================================
    // Recurring Expenses Management
    // ==========================================================

    async getRecurring(companyId: string): Promise<any[]> {
        const { data, error } = await (supabase as any)
            .from('recurring_expenses')
            .select('*')
            .eq('company_id', companyId)
            .eq('is_active', true);

        if (error) {
            console.error('Error fetching recurring expenses:', error);
            return [];
        }
        return data;
    },

    async addRecurring(companyId: string, expense: any): Promise<any | null> {
        const { data, error } = await (supabase as any)
            .from('recurring_expenses')
            .insert({ ...expense, company_id: companyId })
            .select()
            .single();

        if (error) {
            console.error('Error creating recurring expense:', error);
            return null;
        }
        return data;
    },

    async deleteRecurring(id: string): Promise<boolean> {
        const { error } = await (supabase as any)
            .from('recurring_expenses')
            .delete()
            .eq('id', id);

        if (error) {
            console.error('Error deleting recurring expense:', error);
            return false;
        }
        return true;
    }
};

export default expensesService;
