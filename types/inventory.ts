/**
 * Inventory Types - أنواع المخزون
 * متوافقة مع schema_inventory.sql (Automotive Focus)
 */

import { Database } from './supabase-database';

// Base Types from Database (Will be updated in supabase-database.ts later via introspection if needed, but we define here for now)
export type Brand = {
    id: string;
    company_id: string;
    name: string;
    name_en?: string;
    country_of_origin?: string;
    website?: string;
    logo_url?: string;
    is_active: boolean;
    created_at: string;
    updated_at: string;
};

export type ProductType = {
    id: string;
    company_id: string;
    name: string;
    name_en?: string;
    code?: string;
    description?: string;
    is_active: boolean;
    created_at: string;
    updated_at: string;
};

export type ProductSpecification = {
    [key: string]: string | number | boolean | undefined;
    size?: string;
    voltage?: string;
    amperage?: string;
    viscosity?: string;
    material?: string;
    warranty_period?: string;
};

// Legacy Interface for Backward Compatibility
export interface InventoryItem {
    id: string;
    name: string;
    itemNumber: string;
    sku: string;
    category: string;
    quantity: number;
    minQuantity: number;
    salePrice: number;
    costPrice: number;
    unit: string; // 'حبة' etc
    specifications: string;
    manufacturer: string;
    location: string;
    size: string;
    images: string[];
    color: string;
    date: string;

    // New fields optional for legacy
    part_number?: string;
    brand_id?: string;
    type_id?: string;
}

export interface Product {
    id: string;
    company_id: string;

    // Identity
    part_number: string; // Key identifier
    sku?: string;
    barcode?: string;

    // Relations
    brand_id?: string;
    type_id?: string;
    category_id?: string;

    // Details
    name: string;
    name_ar?: string;
    name_en?: string;
    description?: string;
    specifications: ProductSpecification;

    // Media
    image_url?: string;

    // Commercial
    unit: string;
    cost_price: number;
    sale_price: number;
    min_sale_price: number;

    // Inventory
    track_inventory: boolean;
    min_stock_level: number;
    max_stock_level?: number;

    is_active: boolean;
    is_service: boolean;

    created_at: string;
    updated_at: string;

    // Joined Fields (Optional)
    brand?: Brand;
    product_type?: ProductType;
    stock?: ProductStock[]; // One to many (per warehouse)
    total_stock?: number; // Computed
}

export interface ProductStock {
    id: string;
    company_id: string;
    branch_id: string;
    warehouse_id: string;
    product_id: string;

    quantity: number;
    reserved_quantity: number;
    available_quantity: number;
    average_cost: number;

    last_count_at?: string;
    created_at: string;
    updated_at: string;
}

export interface StockMovement {
    id: string;
    company_id: string;
    branch_id: string;
    warehouse_id: string;
    product_id: string;
    movement_type: 'purchase' | 'sale' | 'transfer_in' | 'transfer_out' | 'adjustment';
    quantity: number;
    cost_price: number;
    reference_type?: string;
    reference_id?: string;
    description?: string;
    created_by: string;
    created_at: string;
}

export interface Warehouse {
    id: string;
    company_id: string;
    name: string;
    name_ar?: string;
    name_en?: string;
    location: string;
    address?: string;
    manager: string;
    status: 'active' | 'maintenance' | 'full';
    capacity: number;
    usedCapacity: number;
    is_active?: boolean;
}

export interface StockAuditItem {
    itemId: string;
    itemName: string;
    expectedQty: number;
    actualQty: number;
    variance: number;
    costPrice: number;
}

export interface StockAudit {
    id: string;
    company_id: string;
    warehouseId: string;
    warehouseName: string;
    date: string;
    status: 'draft' | 'completed' | 'verified';
    items: StockAuditItem[];
    totalVarianceValue: number;
    notes?: string;
    created_by: string;
}

export interface StockTransfer {
    id: string;
    date: string;
    itemName: string;
    quantity: number;
    fromLocationName: string;
    toLocationName: string;
    status: 'pending' | 'completed' | 'cancelled';
    reference_number?: string;
}

