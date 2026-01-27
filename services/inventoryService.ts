/**
 * Inventory Service - خدمة المخزون (قطع الغيار)
 * Inherits from BaseService for standardized operations
 */

import { supabase } from '../lib/supabaseClient';
import { BaseService } from './baseService';
import { Product, CreateProductData, UpdateProductData, Brand, ProductType } from '../types/inventory';

export class InventoryService extends BaseService<'products'> {
    constructor() {
        super('products');
    }

    /**
     * جلب المنتجات مع الفلترة (بحث متقدم)
     */
    async searchProducts(params: {
        query?: string; // Part number or Name
        brandId?: string;
        typeId?: string;
        limit?: number;
    }): Promise<Product[]> {
        const companyId = await this.getCompanyId();
        if (!companyId) return [];

        let query = supabase
            .from(this.tableName)
            .select(`
                *,
                brand:brands(*),
                product_type:product_types(*)
            `)
            .eq('company_id', companyId)
            .eq('is_active', true);

        if (params.brandId) {
            query = query.eq('brand_id', params.brandId);
        }

        if (params.typeId) {
            query = query.eq('type_id', params.typeId);
        }

        if (params.query) {
            // بحث برقم القطعة أو الاسم
            query = query.or(`part_number.ilike.%${params.query}%,name.ilike.%${params.query}%,sku.ilike.%${params.query}%`);
        }

        query = query.limit(params.limit || 50);

        const { data, error } = await query;
        if (error) {
            console.error('Error searching products:', error);
            return [];
        }

        return (data || []) as any as Product[];
    }

    /**
     * جلب منتج برقم القطعة (Part Number)
     */
    async getByPartNumber(partNumber: string): Promise<Product | null> {
        const companyId = await this.getCompanyId();
        if (!companyId) return null;

        const { data, error } = await supabase
            .from(this.tableName)
            .select(`
                *,
                brand:brands(*),
                product_type:product_types(*)
            `)
            .eq('company_id', companyId)
            .eq('part_number', partNumber)
            .single();

        if (error) return null;
        return data as any as Product;
    }

    /**
     * جلب العلامات التجارية (Brands)
     */
    async getBrands(): Promise<Brand[]> {
        const companyId = await this.getCompanyId();
        if (!companyId) return [];

        const { data, error } = await supabase
            .from('brands')
            .select('*')
            .eq('company_id', companyId)
            .eq('is_active', true)
            .order('name');

        if (error) return [];
        return data as Brand[];
    }

    /**
     * جلب أنواع المنتجات (Product Types)
     */
    async getProductTypes(): Promise<ProductType[]> {
        const companyId = await this.getCompanyId();
        if (!companyId) return [];

        const { data, error } = await supabase
            .from('product_types')
            .select('*')
            .eq('company_id', companyId)
            .eq('is_active', true)
            .order('name');

        if (error) return [];
        return data as ProductType[];
    }
}

export const inventoryService = new InventoryService();
