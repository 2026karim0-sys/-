/**
 * Inventory Service - خدمة المخزون
 * المتوافقة مع Schema V6 (Clean Rebuild)
 */

import { supabase, generateUUID, getCurrentTimestamp } from '../lib/supabaseClient';
import { companyService } from './companyService';
import type {
    Product,
    ProductStock,
    StockMovement,
    Warehouse,
    InsertType
} from '../types/supabase-helpers';

export type TransactionType = 'in' | 'out' | 'transfer' | 'adjustment' | 'initial';

export const inventoryService = {
    /**
     * جلب مستويات المخزون (Product + Stock)
     */
    async getInventoryLevels(companyId: string, warehouseId?: string): Promise<any[]> {
        let query = (supabase as any)
            .from('products')
            .select(`
                *,
                product_stock (
                    quantity,
                    warehouses ( name )
                )
            `)
            .eq('company_id', companyId);

        const { data, error } = await query;
        if (error) {
            console.error('Error fetching inventory:', error);
            return [];
        }

        // Transform to flat structure if needed
        return data.map((p: any) => ({
            ...p,
            total_quantity: p.product_stock?.reduce((sum: number, s: any) => sum + (s.quantity || 0), 0) || 0
        }));
    },

    /**
     * تسجيل حركة مخزون
     */
    async recordTransaction(data: {
        product_id: string;
        warehouse_id: string;
        transaction_type: TransactionType;
        quantity: number;
        cost_price?: number;
        notes?: string;
        reference_type?: string;
        reference_id?: string;
    }): Promise<boolean> {
        const companyId = await companyService.getCompanyId();
        if (!companyId) return false;

        // 1. Record Movement
        const movementPayload: InsertType<'stock_movements'> = {
            id: generateUUID(),
            company_id: companyId,
            product_id: data.product_id,
            warehouse_id: data.warehouse_id,
            movement_type: data.transaction_type,
            quantity: data.quantity,
            cost_price: data.cost_price,
            notes: data.notes,
            reference_type: data.reference_type,
            reference_id: data.reference_id,
            created_at: getCurrentTimestamp()
        };

        const { error: moveError } = await (supabase as any)
            .from('stock_movements')
            .insert(movementPayload);

        if (moveError) {
            console.error('Error creating stock movement:', moveError);
            return false;
        }

        // 2. Update Stock Level (Upsert)
        // Note: Ideally this should be a DB Trigger or RPC to ensure atomicity
        // For now, we fetch current, calculate new, and upsert

        const { data: currentStock } = await (supabase as any)
            .from('product_stock')
            .select('quantity')
            .eq('product_id', data.product_id)
            .eq('warehouse_id', data.warehouse_id)
            .single();

        const newQuantity = (currentStock?.quantity || 0) + data.quantity;

        const { error: stockError } = await (supabase as any)
            .from('product_stock')
            .upsert({
                product_id: data.product_id,
                warehouse_id: data.warehouse_id,
                quantity: newQuantity,
                updated_at: getCurrentTimestamp()
            }, { onConflict: 'product_id,warehouse_id' });

        if (stockError) {
            console.error('Error updating stock level:', stockError);
            return false;
        }

        return true;
    },

    /**
     * تسوية المخزون
     */
    async adjustStock(productId: string, warehouseId: string, actualQuantity: number, reason: string): Promise<boolean> {
        const { data: currentStock } = await (supabase as any)
            .from('product_stock')
            .select('quantity')
            .eq('product_id', productId)
            .eq('warehouse_id', warehouseId)
            .single();

        const currentQty = currentStock?.quantity || 0;
        const difference = actualQuantity - currentQty;

        if (difference === 0) return true;

        return this.recordTransaction({
            product_id: productId,
            warehouse_id: warehouseId,
            transaction_type: 'adjustment',
            quantity: difference,
            notes: reason
        });
    }
};

export default inventoryService;
