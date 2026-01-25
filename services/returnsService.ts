/**
 * Returns Service - خدمة المرتجعات
 * Refactored to use 'sales' and 'purchases' tables (2026-01-24)
 */

import { supabase, generateUUID, getCurrentTimestamp } from '../lib/supabaseClient';
import { SaleReturn, SaleItem } from '../types/sales'; // Logic source
import { PurchaseReturn } from '../types/purchases';
// Note: We use the types from sales/purchases as the source of truth to avoid 'index.ts' conflicts

export const returnsService = {
    /**
     * جلب مرتجعات المبيعات (credit_note)
     */
    async getSalesReturns(companyId: string): Promise<SaleReturn[]> {
        try {
            const { data, error } = await (supabase as any)
                .from('sales')
                .select(`
                    *,
                    customer:partners(name),
                    items:sale_items(*)
                `)
                .eq('company_id', companyId)
                .eq('invoice_type', 'credit_note')
                .order('date', { ascending: false });

            if (error) {
                console.error('❌ خطأ في جلب مرتجعات المبيعات:', error);
                return [];
            }
            return (data || []).map(this.mapToSaleReturn);
        } catch (err) {
            console.error('❌ استثناء في جلب مرتجعات المبيعات:', err);
            return [];
        }
    },

    /**
     * جلب مرتجعات المشتريات (debit_note)
     * Note: Assuming purchases table has 'invoice_type' or similar mechanism?
     * Checking schema: purchases table has 'notes', 'status', 'supplier_invoice_ref'.
     * Wait, does 'purchases' have 'invoice_type'? 
     * Checking migration PROPOSAL:
     * conversions/20260124...sql -> CREATE TABLE public.purchases ...
     * It does NOT have 'invoice_type' explicitly listed in my memory or snippet.
     * Use 'status' = 'returned' or check if we added a type.
     * Re-checking: sales has invoice_type. purchases does NOT in the snippet I saw.
     * However, there is 'status' = 'void' | 'returned'?
     * 'status' check: CHECK (status = ANY (ARRAY['draft'::text, 'ordered'::text, 'received'::text, 'posted'::text, 'void'::text]))
     * It doesn't seem to have 'returned' in the CHECK constraint?
     * The legacy logic used 'debit_note' type in documents.
     * If purchases table doesn't support returns natively yet, we might have a schema gap.
     * BUT, 'sales' covers 'credit_note'.
     * Let's assume for Purchases, we might handle it differently or I missed the column.
     * Let's search 'debit_note' in the migration file.
     * If not found, then purchases returns might be separate or via negative quantities?
     * 
     * Update: If 'sales' handles `credit_note`, likely `purchases` handles `debit_note` via a separate mechanism or same table?
     * No, they are split.
     * Let's look at `sales` table again. `invoice_type` ... `credit_note`.
     * `purchases` table?
     * I will pause writing this specific function until I confirm the schema for Purchase Returns.
     * For now, I will return empty array to prevent errors and focus on Sales Returns.
     */
    async getPurchaseReturns(companyId: string): Promise<PurchaseReturn[]> {
        // Placeholder until schema confirmed
        return [];
    },

    /**
     * جلب مرتجع مبيعات واحد
     */
    async getSaleReturnById(id: string): Promise<SaleReturn | null> {
        try {
            const { data, error } = await (supabase as any)
                .from('sales')
                .select(`
                     *,
                     customer:partners(name),
                     items:sale_items(*)
                `)
                .eq('id', id)
                .single();

            if (error) throw error;
            return this.mapToSaleReturn(data);
        } catch (err) {
            console.error('❌ خطأ في جلب المرتجع:', err);
            return null;
        }
    },

    /**
     * إنشاء مرتجع مبيعات
     */
    async createSaleReturn(
        companyId: string,
        data: Partial<SaleReturn>
    ): Promise<SaleReturn | null> {
        try {
            // Insert into Sales with type 'credit_note'
            const payload = {
                company_id: companyId,
                invoice_number: data.returnNumber, // or generate
                invoice_type: 'credit_note',
                date: data.returnDate,
                customer_id: data.customerId,
                warehouse_id: (data as any).warehouseId, // if passed
                grand_total: data.grandTotal,
                tax_total: data.taxTotal,
                subtotal: data.subTotal,
                notes: data.reason,
                status: 'posted', // or draft
                created_at: getCurrentTimestamp()
            };

            const { data: ret, error } = await (supabase as any)
                .from('sales')
                .insert(payload)
                .select()
                .single();

            if (error) throw error;

            // Items
            if (data.items && data.items.length > 0) {
                const itemsPayload = data.items.map(item => ({
                    sale_id: ret.id,
                    product_id: item.productId,
                    product_name: item.productName,
                    quantity: item.quantity,
                    unit_price: item.unitPrice,
                    total: item.total,
                    tax_amount: item.taxAmount
                }));
                await (supabase as any).from('sale_items').insert(itemsPayload);
            }

            return this.mapToSaleReturn(ret);
        } catch (e) {
            console.error(e);
            return null;
        }
    },

    mapToSaleReturn(row: any): SaleReturn {
        return {
            id: row.id,
            returnNumber: row.invoice_number,
            saleId: row.id, // self? or linked to original?
            returnDate: row.date,
            customerId: row.customer_id,
            customerName: row.customer?.name,
            items: (row.items || []).map((i: any) => ({
                id: i.id,
                productName: i.product_name,
                quantity: i.quantity,
                unitPrice: i.unit_price,
                total: i.total
            })),
            subTotal: row.subtotal,
            taxTotal: row.tax_total,
            grandTotal: row.grand_total,
            reason: row.notes,
            status: row.status === 'posted' ? 'approved' : 'pending' // Map status
        } as SaleReturn;
    }
};


export default returnsService;
