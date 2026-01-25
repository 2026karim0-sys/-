/**
 * Purchases Service - خدمة المشتريات
 * Updated for Separate Schema (2026-01-24)
 * Uses 'purchases' and 'purchase_items' tables
 *
 * This version replaces the legacy 'documents' wrapper.
 */

import { supabase } from '../lib/supabaseClient';
import { ActivityLogger } from './activityLogger';
import { Database } from '../types/supabase-database';

// Types derived from DB
export type PurchaseRow = Database['public']['Tables']['purchases']['Row'];
export type PurchaseItemRow = Database['public']['Tables']['purchase_items']['Row'];
export type PurchaseInsert = Database['public']['Tables']['purchases']['Insert'];
export type PurchaseItemInsert = Database['public']['Tables']['purchase_items']['Insert'];

// Extended Type
export type Purchase = PurchaseRow & {
    items?: PurchaseItemRow[];
    supplier?: { name: string };
    warehouse?: { name: string };
};

export const PurchasesService = {
    /**
     * جلب جميع المشتريات
     */
    async getPurchases(companyId: string, page = 1, limit = 50): Promise<{ data: Purchase[], count: number }> {
        const from = (page - 1) * limit;
        const to = from + limit - 1;

        const { data, error, count } = await supabase
            .from('purchases')
            .select(`
                *,
                supplier:partners(name),
                warehouse:warehouses(name)
            `, { count: 'exact' })
            .eq('company_id', companyId)
            .order('date', { ascending: false })
            .range(from, to);

        if (error) {
            console.error('Error fetching purchases:', error);
            throw error;
        }

        return { data: data as unknown as Purchase[], count: count || 0 };
    },

    /**
     * جلب فاتورة مشتريات واحدة مع التفاصيل
     */
    async getPurchaseById(id: string): Promise<Purchase | null> {
        const { data, error } = await supabase
            .from('purchases')
            .select(`
                *,
                items:purchase_items(*),
                supplier:partners(name),
                warehouse:warehouses(name)
            `)
            .eq('id', id)
            .single();

        if (error) {
            console.error(`Error fetching purchase ${id}:`, error);
            return null;
        }
        return data as unknown as Purchase;
    },

    /**
     * إنشاء فاتورة مشتريات جديدة
     */
    /**
     * إنشاء فاتورة مشتريات جديدة
     */
    async createPurchase(
        purchaseData: PurchaseInsert,
        itemsData: Omit<PurchaseItemInsert, 'purchase_id'>[],
        context: { userId: string; companyId: string }
    ): Promise<Purchase | null> {
        // Validate required fields
        if (!context.companyId) throw new Error('Company ID is required');

        // Prepare Header Payload
        const payload = {
            ...purchaseData,
            company_id: context.companyId,
            created_by: context.userId,
            // Defaults
            bill_number: purchaseData.bill_number || `PUR-${Date.now()}`,
            date: purchaseData.date || new Date().toISOString().split('T')[0],
            // Fix: Map 'completed' to allowed DB status 'received' (as per check constraint)
            status: (purchaseData.status === 'completed' ? 'received' : purchaseData.status) || 'draft',
            payment_method: purchaseData.payment_method || 'credit',
            currency_code: purchaseData.currency_code || 'SAR',
            exchange_rate: purchaseData.exchange_rate || 1,
            subtotal: purchaseData.subtotal || 0,
            tax_total: purchaseData.tax_total || 0,
            grand_total: purchaseData.grand_total || 0,
            paid_amount: purchaseData.paid_amount || 0,
            // Sanitize UUIDs (Empty strings cause 400 Bad Request)
            supplier_id: purchaseData.supplier_id || null,
            warehouse_id: purchaseData.warehouse_id || null
        };

        // 1. Insert Header
        const { data: purchase, error: purchaseError } = await supabase
            .from('purchases')
            .insert(payload)
            .select()
            .single();

        if (purchaseError || !purchase) {
            console.error('Error creating purchase header:', JSON.stringify(purchaseError, null, 2));
            console.error('Error details:', purchaseError?.message, purchaseError?.details, purchaseError?.hint);
            console.error('Payload was:', JSON.stringify(payload, null, 2));
            throw purchaseError;
        }

        // 2. Insert Items
        if (itemsData.length > 0) {
            const itemsWithPurchaseId = itemsData.map(item => ({
                ...item,
                purchase_id: purchase.id,
                // Ensure item defaults
                quantity: item.quantity || 1,
                cost_price: item.cost_price || 0,
                discount_amount: item.discount_amount || 0, // Now a normal column
                // Generated columns: total, tax_amount (automatically calculated by DB)
            }));

            const { error: itemsError } = await supabase
                .from('purchase_items')
                .insert(itemsWithPurchaseId);

            if (itemsError) {
                console.error('Error creating purchase items:', itemsError);
                // Rollback attempts could go here
                await supabase.from('purchases').delete().eq('id', purchase.id);
                throw itemsError;
            }
        }

        // 3. Log Activity
        try {
            ActivityLogger.log({
                action: 'create',
                entityType: 'purchase',
                entityId: purchase.id,
                entityName: `فاتورة شراء ${purchase.bill_number}`,
                userId: context.userId,
                userName: 'System', // Fallback
                organizationId: context.companyId,
                branchId: purchase.warehouse_id || '',
                newData: { purchase, itemsCount: itemsData.length }
            });
        } catch (e) {
            console.warn('Failed to log activity:', e);
        }

        return this.getPurchaseById(purchase.id);
    },

    /**
     * تحديث فاتورة مشتريات
     */
    async updatePurchase(
        id: string,
        updates: Partial<PurchaseInsert>,
        context?: { userId: string }
    ): Promise<Purchase | null> {
        const { data, error } = await supabase
            .from('purchases')
            .update({
                ...updates,
                updated_by: context?.userId,
                updated_at: new Date().toISOString()
            })
            .eq('id', id)
            .select()
            .single();

        if (error) {
            console.error('Error updating purchase:', error);
            throw error;
        }
        return data as unknown as Purchase;
    },

    /**
     * حذف فاتورة
     */
    async deletePurchase(id: string): Promise<boolean> {
        const { error } = await supabase
            .from('purchases')
            .delete()
            .eq('id', id);

        if (error) {
            console.error('Error deleting purchase:', error);
            return false;
        }
        return true;
    },

    /**
     * إحصائيات سريعة
     */
    async getStats(companyId: string): Promise<{
        totalPurchases: number;
        totalAmount: number;
        totalPaid: number;
        pending: number;
    }> {
        const { data } = await supabase
            .from('purchases')
            .select('grand_total, paid_amount, status')
            .eq('company_id', companyId);

        if (!data) return { totalPurchases: 0, totalAmount: 0, totalPaid: 0, pending: 0 };

        return data.reduce((acc, curr) => ({
            totalPurchases: acc.totalPurchases + 1,
            totalAmount: acc.totalAmount + (curr.grand_total || 0),
            totalPaid: acc.totalPaid + (curr.paid_amount || 0),
            pending: acc.pending + (curr.status !== 'posted' && curr.status !== 'received' ? 1 : 0)
        }), {
            totalPurchases: 0,
            totalAmount: 0,
            totalPaid: 0,
            pending: 0
        });
    }
};

export default PurchasesService;
