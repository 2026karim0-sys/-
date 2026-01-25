import { Database } from './supabase-database';

// Helper Types
export type Tables<T extends keyof Database['public']['Tables']> = Database['public']['Tables'][T]['Row'];
export type InsertType<T extends keyof Database['public']['Tables']> = Database['public']['Tables'][T]['Insert'];
export type UpdateType<T extends keyof Database['public']['Tables']> = Database['public']['Tables'][T]['Update'];

// Core Types
export type Company = Tables<'companies'>;
export type Profile = Tables<'profiles'>;
export type Currency = Tables<'currencies'>;

// Accounting Types
export type Account = Tables<'accounts'>;
export type FiscalYear = Tables<'fiscal_years'>;
export type JournalEntry = Tables<'journal_entries'>;
export type JournalEntryLine = Tables<'journal_entry_lines'>;

export type Product = Tables<'products'>;
export type ProductStock = Tables<'product_stock'>;
export type Warehouse = Tables<'warehouses'>;
export type StockMovement = Tables<'stock_movements'>;
export type Category = Tables<'categories'>;
export type ProductCategory = Category;

// Missing Types for Partners
export type Partner = Tables<'partners'>;
export type Branch = Tables<'branches'>;

// New Tables
export type Manufacturer = Tables<'manufacturers'>;
export type Notification = Tables<'notifications'>;

// Sales & Purchases (use DB types directly)
export type Sale = Tables<'sales'>;
export type SaleItem = Tables<'sale_items'>;
export type Purchase = Tables<'purchases'>;
export type PurchaseItem = Tables<'purchase_items'>;

// Aliases for easier use (matching service imports)
export type Insert<T extends keyof Database['public']['Tables']> = Database['public']['Tables'][T]['Insert'];
export type Update<T extends keyof Database['public']['Tables']> = Database['public']['Tables'][T]['Update'];

// ===== Fallback Types for Tables NOT YET in supabase-database.ts =====
// These are temporary local types until the database schema is regenerated.
// They allow services to compile without errors.

/** حالة التحويل - Transfer Status */
export type TransferStatus = 'pending' | 'approved' | 'in_transit' | 'completed' | 'cancelled';

/** مركز تكلفة - Cost Center */
export interface CostCenter {
    id: string;
    company_id: string;
    parent_id?: string | null;
    code: string;
    name: string;
    name_en?: string | null;
    description?: string | null;
    is_active: boolean;
    created_at?: string;
    updated_at?: string;
}

/** وحدة قياس - Unit */
export interface Unit {
    id: string;
    company_id: string;
    name: string;
    name_en?: string | null;
    symbol?: string | null;
    base_unit_id?: string | null;
    conversion_factor?: number | null;
    is_active?: boolean;
    created_at?: string;
}

/** موقع تخزين - Storage Location */
export interface StorageLocation {
    id: string;
    warehouse_id: string;
    code: string;
    name: string;
    description?: string | null;
    capacity?: number | null;
    created_at?: string;
}

/** سند - Voucher (matches DB schema) */
export interface Voucher {
    id: string;
    company_id: string;
    voucher_number: string;
    type: 'receipt' | 'payment';
    partner_id?: string | null;
    account_id?: string | null; // FK to accounts
    amount: number;
    date: string;
    currency_code?: string | null;
    exchange_rate?: number | null;
    reference_type?: 'sales' | 'purchases' | 'manual' | string | null;
    reference_id?: string | null;
    description?: string | null;
    status?: 'draft' | 'posted' | 'void' | string | null;
    created_by?: string | null;
    created_at?: string;
}

/** طريقة دفع - Payment Method */
export interface PaymentMethod {
    id: string;
    company_id: string;
    name: string;
    name_en?: string | null;
    type?: string | null;
    account_id?: string | null;
    is_active?: boolean;
    is_default?: boolean;
    created_at?: string;
}

/** أمر تحويل - Transfer Order */
export interface TransferOrder {
    id: string;
    company_id: string;
    transfer_number: string;
    from_warehouse_id: string;
    to_warehouse_id: string;
    status: TransferStatus;
    date?: string;
    notes?: string | null;
    created_by?: string | null;
    created_at?: string;
    updated_at?: string;
    items?: TransferItem[];
}

/** عنصر تحويل - Transfer Item */
export interface TransferItem {
    id: string;
    transfer_order_id: string;
    product_id: string;
    quantity: number;
    received_quantity?: number;
    notes?: string | null;
    created_at?: string;
}



/** متغير منتج - Product Variant */
export interface ProductVariant {
    id: string;
    product_id: string;
    sku?: string | null;
    name?: string | null;
    barcode?: string | null;
    cost_price?: number | null;
    sale_price?: number | null;
    attributes?: Record<string, string> | null;
    is_active?: boolean;
    created_at?: string;
}
