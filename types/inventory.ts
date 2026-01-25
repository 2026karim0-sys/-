
import { Database } from './supabase-database';

export type ProductRow = Database['public']['Tables']['products']['Row'];
export type WarehouseRow = Database['public']['Tables']['warehouses']['Row'];
export type StockRow = Database['public']['Tables']['product_stock']['Row'];
export type CategoryRow = Database['public']['Tables']['categories']['Row'];

export interface Warehouse extends WarehouseRow {
    status: 'active' | 'full' | 'maintenance' | null;
}

// Warehouse stock info for InventoryItem
export interface WarehouseStock {
    warehouseId: string;
    warehouseName: string;
    quantity: number;
}

export interface InventoryItem extends ProductRow {
    // Basic props mapped from DB
    // name, barcode, sku, cost_price, sale_price are already in ProductRow

    // Computed / Joined fields
    category?: string;
    quantity: number; // Sum of stock

    // Additional fields used by legacy components
    // These might need to be computed or mapped in the service layer
    itemNumber?: string;
    date?: string;

    // ===== Backward Compatibility Properties (camelCase aliases) =====
    // These are aliases for snake_case database fields
    costPrice?: number;      // Alias for cost_price
    salePrice?: number;      // Alias for sale_price
    minQuantity?: number;    // Alias for min_quantity

    // Extended properties for legacy components
    warehouses?: WarehouseStock[];
    manufacturer?: string;
    size?: string;
    specifications?: string;
    unit?: string;           // Alias for unit already in ProductRow but for clarity
    cost?: number;           // Another alias for cost_price
    price?: number;          // Another alias for sale_price
}

export interface StockAudit {
    id: string;
    date: string;
    warehouseId: string;
    warehouseName: string;
    status: 'draft' | 'completed';
    items: AuditItem[];
    totalVarianceValue: number;
    notes?: string;
}

export interface AuditItem {
    itemId: string;
    itemName: string;
    expectedQty: number;
    actualQty: number;
    variance: number;
    unitCost: number;
    varianceValue: number;
}

export interface StockTransfer {
    id: string;
    date: string;
    itemId: string;
    itemName: string;
    quantity: number;
    fromLocationId: string;
    fromLocationName: string;
    toLocationId: string;
    toLocationName: string;
    status: 'pending' | 'completed' | 'cancelled';
    reference?: string;
}
