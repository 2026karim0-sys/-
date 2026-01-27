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

        try {
            // Try with joins first
            const { data, error, count } = await supabase
                .from('sales')
                .select(`
                    *,
                    customer:partners!customer_id(name, name_ar),
                    warehouse:warehouses(name)
                `, { count: 'exact' })
                .eq('company_id', companyId)
                .order('date', { ascending: false })
                .range(from, to);

            if (error) {
                console.warn('⚠️ Sales query with joins failed, trying simpler query:', error.message);
                return this.getSalesSimple(companyId, page, limit);
            }

            return { data: data as unknown as Sale[], count: count || 0 };
        } catch (err) {
            console.error('Error fetching sales:', err);
            return this.getSalesSimple(companyId, page, limit);
        }
    },

    /**
     * جلب المبيعات بدون joins (fallback)
     */
    async getSalesSimple(companyId: string, page = 1, limit = 50): Promise<{ data: Sale[], count: number }> {
        const from = (page - 1) * limit;
        const to = from + limit - 1;

        const { data, error, count } = await supabase
            .from('sales')
            .select('*', { count: 'exact' })
            .eq('company_id', companyId)
            .order('date', { ascending: false })
            .range(from, to);

        if (error) {
            console.error('Error fetching sales (simple):', error);
            return { data: [], count: 0 };
        }

        // Map without customer name (will show 'عميل' as fallback)
        return {
            data: (data || []).map(s => ({ ...s, customer: { name: 'عميل' } })) as unknown as Sale[],
            count: count || 0
        };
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
        try {
            // Prepare Payload for RPC
            const payloadHeader = {
                company_id: context.companyId,
                created_by: context.userId,
                // Invoice Number is generated on server, but we can pass a suggestion or let server decide
                // For RPC: we don't pass 'invoice_number' if we want auto-generation, 
                // but our current RPC signature accepts a JSONB which we unpack.
                // Let's rely on the RPC to generate it to be safe.
                date: saleData.date,
                customer_id: saleData.customer_id,
                warehouse_id: saleData.warehouse_id,
                subtotal: Number(saleData.subtotal || 0),
                tax_total: Number(saleData.tax_total || 0),
                discount_total: Number(saleData.discount_total || 0),
                grand_total: Number(saleData.grand_total || 0),
                paid_amount: Number(saleData.paid_amount || 0),
                payment_method: saleData.payment_method || 'cash',
                status: saleData.status || 'posted', // Default to posted if via RPC
                notes: saleData.notes,
                currency_code: saleData.currency_code || 'SAR',
                exchange_rate: Number(saleData.exchange_rate || 1)
            };

            const payloadItems = itemsData.map(item => ({
                product_id: item.product_id,
                product_name: item.product_name,
                quantity: Number(item.quantity),
                unit_price: Number(item.unit_price),
                tax_rate: Number(item.tax_rate || 0),
                total: Number(item.total || 0)
            }));

            // Call RPC
            const { data, error } = await supabase.rpc('create_sale_transaction', {
                sale_data: payloadHeader,
                items_data: payloadItems
            });

            if (error) {
                console.error('RPC create_sale_transaction failed:', error);
                throw error;
            }

            // Success
            if (data && (data as any).success) {
                const newId = (data as any).id;
                console.log('✅ Sale created via RPC:', newId);
                return this.getSaleById(newId);
            } else {
                throw new Error((data as any)?.error || 'Unknown RPC error');
            }

        } catch (error) {
            console.error('Error creating sale (RPC):', error);
            throw error;
        }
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
