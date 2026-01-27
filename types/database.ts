/**
 * Database Types - أنواع قاعدة البيانات
 * مطابقة لـ schema_v2 & 03_sales_purchases_schema في Supabase
 */

// ========================================
// ENUMS
// ========================================

export type AccountType =
    | 'asset'
    | 'liability'
    | 'equity'
    | 'revenue'
    | 'expense'
    | 'contra_asset'
    | 'contra_liability';

export type EntryStatus =
    | 'draft'
    | 'pending'
    | 'approved'
    | 'posted'
    | 'voided';

export type PeriodStatus =
    | 'open'
    | 'closed'
    | 'locked';

export type DocumentStatus =
    | 'draft'
    | 'posted'
    | 'completed' // Added to support frontend usage
    | 'void'
    | 'paid'
    | 'partial'
    | 'sent'
    | 'accepted'
    | 'rejected'
    | 'converted';

export type StockMovementType =
    | 'purchase'
    | 'sale'
    | 'purchase_return'
    | 'sale_return'
    | 'adjustment_in'
    | 'adjustment_out'
    | 'transfer_in'
    | 'transfer_out'
    | 'opening_balance'
    | 'damage'
    | 'expired';

export type VoucherType = 'receipt' | 'payment';
export type PartyType = 'customer' | 'supplier' | 'both';

// ========================================
// PROFILES
// ========================================

export interface Profile {
    id: string;
    company_id?: string;
    email: string;
    full_name: string;
    full_name_en?: string;
    phone?: string;
    avatar_url?: string;
    preferred_language: 'ar' | 'en';
    timezone: string;
    is_active: boolean;
    created_at: string;
    updated_at: string;
}

// ========================================
// ORGANIZATIONS
// ========================================

export interface Company {
    id: string;
    name: string;
    name_en?: string;
    logo_url?: string;
    owner_id: string;
    default_currency: string;
    is_active: boolean;
    settings?: Record<string, any>;
    created_at: string;
    updated_at: string;
}

// ========================================
// WAREHOUSES & BRANCHES
// ========================================

export interface Warehouse {
    id: string;
    company_id: string;
    branch_id: string;
    name: string;
    name_en?: string;
    code: string;
    is_main: boolean;
    is_active: boolean;
    created_at: string;
    updated_at: string;
}

export interface Branch {
    id: string;
    company_id: string;
    name: string;
    name_en?: string;
    code: string;
    is_main: boolean;
    is_active: boolean;
    address?: string;
    phone?: string;
    created_at: string;
    updated_at: string;
}

// ========================================
// PARTNERS (Customers & Suppliers)
// ========================================

export interface Partner {
    id: string;
    company_id: string;
    branch_id?: string;

    name: string;
    name_ar?: string;
    name_en?: string;

    type: PartyType;

    // Contact
    phone?: string;
    mobile?: string;
    email?: string;
    website?: string;

    // Address
    address?: string;
    city?: string;
    country?: string; // Optional in DB
    postal_code?: string;

    // Financials
    tax_number?: string;
    commercial_register?: string;
    credit_limit?: number; // Optional in DB (default 0)
    current_balance?: number; // Optional (default 0)

    payment_terms?: number; // Optional (default 0)
    is_active?: boolean; // Optional (default true)
    notes?: string;

    created_at: string;
    updated_at: string;
}

// Alias for legacy code compatibility
export type Customer = Partner;
export type Supplier = Partner;

// ========================================
// ACCOUNTS (Chart of Accounts)
// ========================================

export interface Account {
    id: string;
    company_id: string;
    parent_id?: string;
    code: string;
    name: string;
    name_en?: string;
    account_type: AccountType;
    level: number;
    is_active: boolean;
    allow_transactions: boolean; // Renamed from allow_manual_entry in schema
    current_balance: number;
    description?: string;
    created_at: string;
    updated_at: string;
}

// ========================================
// JOURNAL ENTRIES
// ========================================

export interface JournalEntry {
    id: string;
    company_id: string;
    entry_date: string;
    description: string;
    reference_type?: string;
    reference_id?: string;
    reference_number?: string;
    status: EntryStatus;
    total_debit: number;
    total_credit: number;
    posted_at?: string;
    created_at: string;
    updated_at: string;
}

export interface JournalEntryLine {
    id: string;
    journal_entry_id: string;
    account_id: string;
    debit_amount: number;
    credit_amount: number;
    description?: string;
    party_type?: string;
    party_id?: string;
    line_number: number;
    created_at: string;
}

// ========================================
// PRODUCTS & INVENTORY
// ========================================

export interface Product {
    id: string;
    company_id: string;

    part_number: string;
    sku?: string;
    barcode?: string;

    name: string;     // Usually English name or Primary Name
    name_ar?: string; // Arabic Name (Added per user request)
    name_en?: string; // Explicit English Name

    brand_id?: string;
    type_id?: string;
    category_id?: string;

    description?: string;
    unit: string;
    cost_price: number;
    sale_price: number;
    min_sale_price: number;

    track_inventory: boolean;
    min_stock_level: number;
    max_stock_level?: number;

    is_active: boolean;
    is_service: boolean;
    image_url?: string;

    created_at: string;
    updated_at: string;
}

// Legacy Category (optional, preferring product_types/categories from schema)
export interface Category {
    id: string;
    company_id: string;
    parent_id?: string;
    name: string;
    name_en?: string;
    code?: string;
    is_active: boolean;
    created_at: string;
    updated_at: string;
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

    movement_type: StockMovementType;
    quantity: number;
    cost_price: number;

    reference_type?: string;
    reference_id?: string;
    description?: string;

    created_by?: string;
    created_at: string;
}

// ========================================
// SALES
// ========================================

export interface Sale {
    id: string;
    company_id: string;
    branch_id: string;
    customer_id: string;
    warehouse_id?: string;

    invoice_number: string;
    invoice_type?: 'invoice' | 'credit_note';
    date: string;
    due_date?: string;

    subtotal: number;
    tax_total: number;
    discount_total: number;
    grand_total: number;
    paid_amount: number;
    remaining_amount: number;

    currency_code: string;
    exchange_rate: number;

    status: DocumentStatus;
    payment_method: string;

    notes?: string;
    terms?: string;

    created_by: string;
    updated_by?: string;
    created_at: string;
    updated_at: string;

    // UI Helpers (Joined fields)
    customer?: Partner;
    items?: SaleItem[];
}

export interface SaleItem {
    id: string;
    sale_id: string;
    company_id: string;

    product_id?: string;
    product_name: string;

    quantity: number;
    unit_price: number;
    tax_rate: number;

    subtotal: number;
    tax_amount: number;
    total: number;

    created_at: string;
}

// ========================================
// PURCHASES
// ========================================

export interface Purchase {
    id: string;
    company_id: string;
    branch_id: string;
    supplier_id: string;
    warehouse_id?: string;

    bill_number?: string;
    supplier_invoice_number?: string;
    supplier_invoice_ref?: string; // Added

    date: string;
    due_date?: string;

    subtotal: number;
    tax_total: number;
    discount_total: number;
    shipping_cost: number; // Added
    grand_total: number;
    paid_amount: number;
    remaining_amount: number;

    currency_code: string;
    exchange_rate: number;

    status: DocumentStatus;
    payment_method: string;

    notes?: string;

    created_by: string;
    updated_by?: string;
    created_at: string;
    updated_at: string;

    // UI Helpers
    supplier?: Partner;
    items?: PurchaseItem[];
}

export interface PurchaseItem {
    id: string;
    purchase_id: string;
    company_id: string;

    product_id?: string | null;
    product_name: string;

    quantity: number;
    unit_price: number;
    tax_rate: number;

    subtotal?: number;
    tax_amount?: number;
    total?: number;

    created_at: string;
}

// ========================================
// VOUCHERS
// ========================================

export interface Voucher {
    id: string;
    company_id: string;
    branch_id: string;

    type: VoucherType;
    number: string;
    date: string;

    partner_id?: string;
    amount: number;
    payment_method: string;
    reference_number?: string;

    account_id?: string; // Treasury/Bank Account

    description?: string;
    notes?: string;
    status: DocumentStatus;

    created_by: string;
    created_at: string;
    updated_at: string;
}

// ========================================
// QUOTATIONS
// ========================================

export interface Quotation {
    id: string;
    company_id: string;
    branch_id: string;
    customer_id: string;

    quotation_number: string;
    date: string;
    expiry_date?: string;

    subtotal: number;
    tax_total: number;
    discount_total: number;
    grand_total: number;

    status: DocumentStatus;
    notes?: string;
    terms?: string;

    created_by: string;
    created_at: string;
    updated_at: string;

    // UI Helpers
    customer?: Partner;
    items?: QuotationItem[];
}

export interface QuotationItem {
    id: string;
    quotation_id: string;
    company_id: string;

    product_id?: string;
    product_name: string;

    quantity: number;
    unit_price: number;
    tax_rate: number;

    subtotal: number;
    tax_amount: number;
    total: number;

    created_at: string;
}

// ========================================
// HELPERS
// ========================================

export type InsertType<T> = Omit<T, 'id' | 'created_at' | 'updated_at'> & { id?: string };
export type UpdateType<T> = Partial<Omit<T, 'id' | 'created_at' | 'company_id'>>;

export interface ExchangeRate {
    id: string;
    company_id: string;
    from_currency: string;
    to_currency: string;
    rate: number;
    effective_date: string;
    created_at: string;
}

export interface FiscalPeriod {
    id: string;
    company_id: string;
    name: string;
    start_date: string;
    end_date: string;
    is_active: boolean;
    is_closed: boolean;
    created_at: string;
}

export interface Unit {
    id: string;
    company_id: string;
    name: string;
    name_en?: string;
    base_unit_id?: string;
    conversion_factor?: number;
    is_active: boolean; // Assumed
    created_at: string;
    updated_at: string;
}
