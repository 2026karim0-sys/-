/**
 * Products Service - خدمة المنتجات
 * CRUD operations للمنتجات مع Supabase
 */

import { supabase } from '../lib/supabaseClient';
import { companyService } from './companyService';
import type { Product, Insert, Update } from '../types/supabase-helpers';

export const productsService = {
    /**
     * جلب جميع المنتجات
     */
    async getAll(): Promise<Product[]> {
        try {
            const companyId = await companyService.getCompanyId();
            if (!companyId) {
                console.warn('No company ID found');
                return [];
            }

            // Using the SQL View 'inventory_view' to get joined data (Category Name + Total Stock)
            const { data, error } = await (supabase as any)
                .from('inventory_view')
                .select('*')
                .eq('company_id', companyId)
                .eq('is_active', true)
                .eq('is_active', true)
                .order('name_ar');

            if (error) {
                console.error('Error fetching products from view:', error);
                // Fallback to table on ANY error (e.g. view missing 42P01, or column missing 42703)
                console.warn('View error, falling back to products table');
                return this.getAllFallback(companyId);
            }

            return data || [];
        } catch (error) {
            console.error('Error in getAll products:', error);
            return [];
        }
    },

    // Fallback method in case view is missing
    async getAllFallback(companyId: string): Promise<Product[]> {
        const { data, error } = await (supabase as any)
            .from('products')
            .select('*')
            .eq('company_id', companyId)
            .eq('is_active', true)
            .eq('is_active', true)
            .order('name_ar');
        return data || [];
    },

    /**
     * جلب منتج واحد
     */
    async getById(id: string): Promise<Product | null> {
        try {
            const { data, error } = await (supabase as any)
                .from('products')
                .select('*')
                .eq('id', id)
                .single();

            if (error || !data) {
                console.error('Error fetching product:', error);
                return null;
            }

            return data;
        } catch (error) {
            console.error('Error in getById product:', error);
            return null;
        }
    },

    /**
     * إنشاء منتج جديد
     */
    async create(product: Insert<Product>): Promise<Product> {
        console.log('🚀 productsService.create() called with:', product.name_ar);

        const companyId = await companyService.getCompanyId();
        if (!companyId) {
            throw new Error('لم يتم العثور على معرف الشركة (Company ID Missing)');
        }

        // Ensure 'name' is populated from 'name_ar' if missing
        // This is crucial because some parts of the system rely on 'name'
        const payload: Insert<Product> = {
            ...product,
            company_id: companyId,
            name: product.name || product.name_ar || 'Unnamed Product' // Fallback to name_ar or default
        };

        console.log('📦 Sending to Supabase:', payload);

        const { data, error } = await (supabase as any)
            .from('products')
            .insert(payload)
            .select()
            .single();

        if (error) {
            console.error('❌ Supabase error creating product:', error);
            if (error.code === '23505') {
                throw new Error('يوجد منتج آخر بنفس الاسم أو الباركود');
            }
            throw new Error(`خطأ في قاعدة البيانات: ${error.message} (${error.code})`);
        }

        if (!data) {
            throw new Error('لم يتم إرجاع أي بيانات من الخادم');
        }

        console.log('✅ Product created successfully:', data.id);
        return data;
    },

    /**
     * تحديث منتج
     */
    async update(id: string, updates: Update<Product>): Promise<Product | null> {
        try {
            // Ensure 'name' is updated if 'name_ar' is changing
            const updateData = {
                ...updates,
                updated_at: new Date().toISOString()
            };

            if (updates.name_ar && !updates.name) {
                updateData.name = updates.name_ar;
            }

            const { data, error } = await (supabase as any)
                .from('products')
                .update(updateData)
                .eq('id', id)
                .select()
                .single();

            if (error) {
                console.error('Error updating product:', error);
                return null;
            }

            return data;
        } catch (error) {
            console.error('Error in update product:', error);
            return null;
        }
    },

    /**
     * حذف منتج (soft delete)
     */
    async delete(id: string): Promise<boolean> {
        try {
            const { error } = await (supabase as any)
                .from('products')
                .update({ is_active: false, updated_at: new Date().toISOString() })
                .eq('id', id);

            if (error) {
                console.error('Error deleting product:', error);
                return false;
            }

            return true;
        } catch (error) {
            console.error('Error in delete product:', error);
            return false;
        }
    },

    /**
     * تحديث الكمية
     */
    /**
     * تحديث الكمية
     * @deprecated Quantity is now managed in product_stock table
     */
    async updateQuantity(id: string, quantityChange: number): Promise<boolean> {
        console.warn('⚠️ updateQuantity on products table is deprecated. Use inventoryService or warehousesService to update stock.');
        return true;
    },



    /**
     * البحث عن منتج بالباركود
     */
    async findByBarcode(barcode: string): Promise<Product | null> {
        try {
            const companyId = await companyService.getCompanyId();
            if (!companyId) return null;

            const { data, error } = await (supabase as any)
                .from('products')
                .select('*')
                .eq('company_id', companyId)
                .eq('barcode', barcode)
                .eq('is_active', true)
                .single();

            if (error || !data) return null;

            return data;
        } catch (error) {
            console.error('Error in findByBarcode:', error);
            return null;
        }
    }
};

export default productsService;
