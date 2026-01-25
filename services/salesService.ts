/**
 * Sales Service - خدمة المبيعات
 * Updated for Separate Schema (2026-01-24)
 * Uses 'sales' and 'sale_items' tables
 *
 * This version replaces the legacy 'documents' wrapper.
 */

import { supabase } from '../lib/supabaseClient';
import { ActivityLogger } from './activityLogger';
import { Database } from '../types/supabase-database';

// Types derived from DB
export type SaleRow = Database['public']['Tables']['sales']['Row'];
export type SaleItemRow = Database['public']['Tables']['sale_items']['Row'];
export type SaleInsert = Database['public']['Tables']['sales']['Insert'];
export type SaleItemInsert = Database['public']['Tables']['sale_items']['Insert'];

// Extended Type for UI
export type Sale = SaleRow & {
    items?: SaleItemRow[];
    customer?: { name: string };
    warehouse?: { name: string };
};

export const SalesService = {
    /**
     * جلب جميع المبيعات
     */
    async getSales(companyId: string, page = 1, limit = 50): Promise<{ data: Sale[], count: number }> {
        const from = (page - 1) * limit;
        const to = from + limit - 1;

        const { data, error, count } = await supabase
            .from('sales')
            .select(`
                *,
                customer:partners(name),
                warehouse:warehouses(name)
            `, { count: 'exact' })
            .eq('company_id', companyId)
            .order('date', { ascending: false })
            .range(from, to);

        if (error) {
            console.error('Error fetching sales:', JSON.stringify(error, null, 2));
            console.error('Error details:', error.message, error.details, error.hint);
            throw error;
        }

        return { data: data as unknown as Sale[], count: count || 0 };
    },

    /**
     * جلب فاتورة واحدة مع التفاصيل
     */
    async getSaleById(id: string): Promise<Sale | null> {
        const { data, error } = await supabase
            .from('sales')
            .select(`
                *,
                items:sale_items(*),
                customer:partners(name),
                warehouse:warehouses(name)
            `)
            .eq('id', id)
            .single();

        if (error) {
            console.error(`Error fetching sale ${id}:`, error);
            return null;
        }
        return data as unknown as Sale;
    },

    /**
     * إنشاء فاتورة مبيعات جديدة
     */
    async createSale(
        saleData: SaleInsert,
        itemsData: Omit<SaleItemInsert, 'sale_id'>[],
        context: { userId: string; companyId: string }
    ): Promise<Sale | null> {
        // 1. Insert Header
        const { data: sale, error: saleError } = await supabase
            .from('sales')
            .insert({
                ...saleData,
                company_id: context.companyId,
                created_by: context.userId
            })
            .select()
            .single();

        if (saleError || !sale) {
            console.error('Error creating sale header:', saleError);
            throw saleError;
        }

        // 2. Insert Items
        if (itemsData.length > 0) {
            const itemsWithSaleId = itemsData.map(item => ({
                ...item,
                sale_id: sale.id
            }));

            const { error: itemsError } = await supabase
                .from('sale_items')
                .insert(itemsWithSaleId);

            if (itemsError) {
                console.error('Error creating sale items:', itemsError);
                // Optional: Rollback generic strategy (delete sale)
                await supabase.from('sales').delete().eq('id', sale.id);
                throw itemsError;
            }
        }

        // 3. Log Activity
        ActivityLogger.log({
            action: 'create',
            entityType: 'sale',
            entityId: sale.id,
            entityName: `فاتورة ${sale.invoice_number}`,
            userId: context.userId,
            userName: '', // ActivityLogger requires userName
            organizationId: context.companyId,
            branchId: sale.warehouse_id || '',
            newData: { sale, itemsCount: itemsData.length }
        });

        return this.getSaleById(sale.id);
    },

    /**
     * تحديث فاتورة
     */
    async updateSale(
        id: string,
        updates: Partial<SaleInsert>,
        context?: { userId: string }
    ): Promise<Sale | null> {
        const { data, error } = await supabase
            .from('sales')
            .update({
                ...updates,
                updated_by: context?.userId,
                updated_at: new Date().toISOString()
            })
            .eq('id', id)
            .select()
            .single();

        if (error) {
            console.error('Error updating sale:', error);
            throw error;
        }
        return data as unknown as Sale;
    },

    /**
     * حذف فاتورة (Cascade will handle items)
     */
    async deleteSale(id: string): Promise<boolean> {
        const { error } = await supabase
            .from('sales')
            .delete()
            .eq('id', id);

        if (error) {
            console.error('Error deleting sale:', error);
            return false;
        }
        return true;
    },

    /**
     * إلغاء فاتورة (تغيير الحالة إلى void)
     */
    async cancelSale(id: string): Promise<boolean> {
        const { error } = await supabase
            .from('sales')
            .update({ status: 'void', updated_at: new Date().toISOString() })
            .eq('id', id);

        if (error) {
            console.error('Error cancelling sale:', error);
            return false;
        }
        return true;
    },

    /**
     * توليد رقم فاتورة تلقائي
     */
    async generateInvoiceNumber(companyId: string): Promise<string> {
        const year = new Date().getFullYear();
        // Simple count-based, in production use a sequence or more robust logic
        const { count } = await supabase
            .from('sales')
            .select('*', { count: 'exact', head: true })
            .eq('company_id', companyId)
            .gte('date', `${year}-01-01`);

        const nextNum = (count || 0) + 1;
        return `INV-${year}-${nextNum.toString().padStart(5, '0')}`;
    },

    /**
     * إحصائيات سريعة
     */
    async getStats(companyId: string): Promise<{
        totalSales: number;
        totalAmount: number;
        totalPaid: number;
        pending: number;
    }> {
        const { data } = await supabase
            .from('sales')
            .select('grand_total, paid_amount, remaining_amount, status')
            .eq('company_id', companyId);

        if (!data) return { totalSales: 0, totalAmount: 0, totalPaid: 0, pending: 0 };

        return data.reduce((acc, curr) => ({
            totalSales: acc.totalSales + 1,
            totalAmount: acc.totalAmount + (curr.grand_total || 0),
            totalPaid: acc.totalPaid + (curr.paid_amount || 0),
            pending: acc.pending + (curr.remaining_amount && curr.remaining_amount > 0 ? 1 : 0)
        }), {
            totalSales: 0,
            totalAmount: 0,
            totalPaid: 0,
            pending: 0
        });
    }
};

export default SalesService;
