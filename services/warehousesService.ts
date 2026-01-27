/**
 * Warehouses Service - خدمة المستودعات
 * إدارة المستودعات والمخزون مع Supabase
 */

import { supabase } from '../lib/supabaseClient';
import type { Warehouse, StockMovement, InsertType } from '../types/database';

// Define temporary interface if InventoryStock is missing in helpers or use generic
export interface InventoryStock {
    id: string;
    product_id: string;
    warehouse_id: string;
    quantity: number;
    product_name?: string;
    sku?: string;
    updated_at: string;
}

export const warehousesService = {
    /**
     * جلب جميع المستودعات
     * يستخدم جدول warehouses الجديد
     */
    async getAll(companyId: string): Promise<Warehouse[]> {
        try {
            const { data, error } = await (supabase as any)
                .from('warehouses')
                .select('*')
                .order('name');

            if (error) throw error;

            return (data || []) as any as Warehouse[];
        } catch (err) {
            console.error('❌ خطأ في جلب المستودعات:', err);
            return [];
        }
    },

    /**
     * إنشاء مستودع
     */
    async create(
        companyId: string,
        warehouse: any
    ): Promise<Warehouse | null> {
        try {
            // Map Input to DB Schema
            // Map Input to DB Schema
            const dbPayload = {
                company_id: companyId,
                name: warehouse.name, // CORRECTED: name instead of name_ar
                name_en: warehouse.name_en || warehouse.name,
                address: warehouse.address || warehouse.location,
                is_active: warehouse.is_active !== false,
                // branch_id: optional now
            };

            const { data, error } = await (supabase as any)
                .from('warehouses')
                .insert(dbPayload)
                .select()
                .single();

            if (error) throw error;
            console.log('✅ تم إنشاء مستودع جديد:', data.id);

            return data as any as Warehouse;
        } catch (err) {
            console.error('❌ خطأ في إنشاء المستودع:', err);
            return null;
        }
    },

    /**
     * تحديث مستودع
     */
    async update(id: string, updates: any): Promise<Warehouse | null> {
        try {
            // Map Updates to DB Schema
            const dbUpdates: any = {};
            if (updates.name) {
                dbUpdates.name_ar = updates.name;
                dbUpdates.name_en = updates.name;
            }
            if (updates.address) dbUpdates.address = updates.address;
            if (updates.location) dbUpdates.address = updates.location;
            if (updates.is_active !== undefined) dbUpdates.is_active = updates.is_active;
            // Removed fields not in schema: contact_number, manager, status (mapped to is_active)

            const { data, error } = await (supabase as any)
                .from('warehouses')
                .update(dbUpdates)
                .eq('id', id)
                .select()
                .single();

            if (error) throw error;
            return data as any as Warehouse;
        } catch (err) {
            console.error('❌ خطأ في تحديث المستودع:', err);
            return null;
        }
    },

    /**
     * حذف مستودع
     */
    async delete(id: string): Promise<boolean> {
        try {
            const { error } = await (supabase as any)
                .from('warehouses')
                .delete()
                .eq('id', id);

            if (error) throw error;
            console.log('✅ تم حذف المستودع:', id);
            return true;
        } catch (err) {
            console.error('❌ خطأ في حذف المستودع:', err);
            return false;
        }
    },

    /**
     * جلب مخزون مستودع
     */
    async getStock(companyId: string, warehouseId: string): Promise<InventoryStock[]> {
        try {
            const { data, error } = await (supabase as any)
                .from('product_stock')
                .select(`
                    quantity,
                    updated_at,
                    products (
                        id,
                        name,
                        sku,
                        barcode
                    )
                `)
                .eq('warehouse_id', warehouseId);

            if (error) throw error;

            return data.map((item: any) => ({
                id: item.products?.id, // fallback ID
                product_id: item.products?.id,
                warehouse_id: warehouseId,
                quantity: item.quantity,
                product_name: item.products?.name,
                sku: item.products?.sku,
                updated_at: item.updated_at
            }));

        } catch (err) {
            console.error('❌ خطأ في جلب المخزون:', err);
            return [];
        }
    },

    /**
     * تسجيل حركة مخزون
     */
    async recordMovement(
        companyId: string,
        movement: Omit<InsertType<StockMovement>, 'company_id'>
    ): Promise<StockMovement | null> {
        try {
            const movementPayload = {
                company_id: companyId,
                product_id: movement.product_id,
                warehouse_id: movement.warehouse_id,
                movement_type: movement.movement_type,
                quantity: movement.quantity,
                notes: ((movement as any).notes) || '',
                // transaction_type: deprecated, mapped to movement_type
                created_at: new Date().toISOString()
            };

            // 1. Insert Movement
            const { data, error } = await (supabase as any)
                .from('stock_movements')
                .insert(movementPayload)
                .select()
                .single();

            if (error) throw error;

            // 2. Update Stock Level (Manual Upsert)
            // Ideally use RPC, but manual for now to match inventoryService
            const { data: currentStock } = await (supabase as any)
                .from('product_stock')
                .select('quantity')
                .eq('product_id', movement.product_id)
                .eq('warehouse_id', movement.warehouse_id)
                .single();

            const currentQty = currentStock?.quantity || 0;
            // Calculate new quantity based on movement type logic
            // Calculate new quantity based on movement type logic
            let change = movement.quantity;
            const type = movement.movement_type;

            // Define negative movement types
            const negativeTypes = ['sale', 'purchase_return', 'adjustment_out', 'transfer_out', 'damage', 'expired'];
            if (negativeTypes.includes(type)) {
                change = -Math.abs(change);
            } else {
                change = Math.abs(change);
            }

            const newQuantity = currentQty + change;

            await (supabase as any)
                .from('product_stock')
                .upsert({
                    product_id: movement.product_id,
                    warehouse_id: movement.warehouse_id,
                    quantity: newQuantity,
                    updated_at: new Date().toISOString()
                }, { onConflict: 'product_id,warehouse_id' });


            console.log('✅ تم تسجيل حركة مخزون (stock_movements)');
            return data as any as StockMovement;

        } catch (err) {
            console.error('❌ خطأ في تسجيل الحركة:', err);
            return null;
        }
    },

    /**
     * تحديث كمية المخزون
     */
    async updateStockQuantity(
        companyId: string,
        productId: string,
        warehouseId: string,
        quantityChange: number
    ): Promise<boolean> {
        // Fallback implementation if needed directly
        const { data: currentStock } = await (supabase as any)
            .from('product_stock')
            .select('quantity')
            .eq('product_id', productId)
            .eq('warehouse_id', warehouseId)
            .single();

        const newQty = (currentStock?.quantity || 0) + quantityChange;

        const { error } = await (supabase as any)
            .from('product_stock')
            .upsert({
                product_id: productId,
                warehouse_id: warehouseId,
                quantity: newQty,
                updated_at: new Date().toISOString()
            }, { onConflict: 'product_id,warehouse_id' });

        return !error;
    }
};

export default warehousesService;

