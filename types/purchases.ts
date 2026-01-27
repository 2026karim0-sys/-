/**
 * Purchase Types - أنواع المشتريات
 * متوافقة مع قاعدة البيانات Supabase
 * تستخدم snake_case لتتوافق مع DB
 */

import { Database } from './supabase-database';

// DB Row types
export type PurchaseRow = Database['public']['Tables']['purchases']['Row'];
export type PurchaseItemRow = Database['public']['Tables']['purchase_items']['Row'];
export type PurchaseInsert = Database['public']['Tables']['purchases']['Insert'];
export type PurchaseItemInsert = Database['public']['Tables']['purchase_items']['Insert'];

// Status values allowed by DB
export type PurchaseStatus = 'draft' | 'ordered' | 'received' | 'posted' | 'void';

// Payment methods allowed by DB
export type PurchasePaymentMethod = 'cash' | 'bank' | 'credit' | 'viza' | 'card' | 'credit_card' | 'debit_card';

/**
 * عنصر فاتورة شراء
 * يطابق جدول purchase_items
 */
export interface PurchaseItem {
    id: string;
    purchase_id: string;
    product_id?: string | null;
    product_name: string;
    product_sku?: string | null;
    quantity: number;
    unit_id?: string | null;
    cost_price: number;
    discount_amount?: number | null;
    tax_rate?: number | null;
    // GENERATED columns - لا تُدخل، تُحسب تلقائياً
    tax_amount?: number | null;
    total?: number | null;
    created_at?: string;

    // UI Helpers (not in DB)
    currentStock?: number;
    unit?: { name: string };
    warehouseName?: string;
}

/**
 * فاتورة شراء
 * يطابق جدول purchases
 */
export interface Purchase {
    id: string;
    company_id: string;
    bill_number: string;
    date: string;
    due_date?: string | null;
    supplier_id?: string | null;
    warehouse_id?: string | null;
    branch_id?: string | null;
    project_id?: string | null;
    employee_id?: string | null;
    currency_code?: string | null;
    exchange_rate?: number | null;
    posted_at?: string | null; // NEW: ISO Timestamp

    subtotal?: number | null;
    tax_total?: number | null;
    discount_total?: number | null;
    shipping_cost?: number | null;
    grand_total?: number | null;
    paid_amount?: number | null;
    // GENERATED - لا تُدخل
    remaining_amount?: number | null;

    payment_method?: PurchasePaymentMethod | string | null;
    payment_status?: 'unpaid' | 'partial' | 'paid' | string | null; // NEW
    status?: PurchaseStatus | string | null;

    supplier_invoice_ref?: string | null;
    notes?: string | null;

    created_by?: string | null;
    updated_by?: string | null;
    created_at?: string;
    updated_at?: string;

    // Relations (joined data)
    items?: PurchaseItem[];
    supplier?: { name: string } | null;
    warehouse?: { name: string } | null;
}

/**
 * عنصر فاتورة شراء (UI)
 */
export interface PurchaseItemUI extends PurchaseItem {
    purchaseId?: string;
    productId?: string | null;
    productName?: string;
    productSku?: string | null;
    unitId?: string | null;
    costPrice?: number;
    taxRate?: number;
    taxAmount?: number;
}

/**
 * Helper type for UI (camelCase aliases)
 * استخدم هذا النوع في الحالات التي تحتاج camelCase
 */
export interface PurchaseUI extends Purchase {
    // camelCase aliases for UI convenience
    billNumber?: string;
    invoiceNumber?: string; // Alias for shared components
    issueDate?: string;
    dueDate?: string | null;
    supplierId?: string | null;
    warehouseId?: string | null;
    branchId?: string | null;
    currencyCode?: string | null;
    exchangeRate?: number | null;
    subTotal?: number | null; // Added
    taxTotal?: number | null;
    discountTotal?: number | null;
    shippingCost?: number | null;
    grandTotal?: number | null;
    paidAmount?: number | null;
    remainingAmount?: number | null;
    paymentMethod?: string | null;
    supplierInvoiceRef?: string | null;
    createdBy?: string | null;
    updatedBy?: string | null;
    createdAt?: string;
    updatedAt?: string;
    supplierName?: string;
    warehouseName?: string;

    // UI Aliases
    companyId?: string;

    // Override items
    items?: PurchaseItemUI[];
}

/**
 * تحويل من snake_case إلى camelCase للعرض
 */
export function toPurchaseUI(p: Purchase): PurchaseUI {
    return {
        ...p,
        billNumber: p.bill_number,
        issueDate: p.date,
        dueDate: p.due_date,
        supplierId: p.supplier_id,
        warehouseId: p.warehouse_id,
        currencyCode: p.currency_code,
        exchangeRate: p.exchange_rate,
        taxTotal: p.tax_total,
        discountTotal: p.discount_total,
        shippingCost: p.shipping_cost,
        grandTotal: p.grand_total,
        paidAmount: p.paid_amount,
        remainingAmount: p.remaining_amount,
        paymentMethod: p.payment_method,
        supplierInvoiceRef: p.supplier_invoice_ref,
        createdBy: p.created_by,
        updatedBy: p.updated_by,
        createdAt: p.created_at,
        updatedAt: p.updated_at,
        supplierName: p.supplier?.name,
        warehouseName: p.warehouse?.name,
    };
}

/**
 * سند دفع للمورد
 */
/**
 * Payment Record (from payments table)
 */
export interface Payment {
    id: string;
    company_id: string;
    payment_date: string;
    amount: number;
    payment_method: string;
    reference_type: 'purchase' | 'sale';
    reference_id: string;
    description?: string;
    created_at?: string;
}

/**
 * Legacy SupplierPayment (deprecated, kept for compatibility if needed)
 */
export interface SupplierPayment {
    id: string;
    purchase_id: string;
    amount: number;
    date: string;
    method: string;
    reference?: string;
    notes?: string;
}

/**
 * مرتجع مشتريات
 */
export interface PurchaseReturn {
    id: string;
    return_number: string;
    date: string;
    supplier_id: string;
    supplier_name?: string;
    reason?: string;
    items: PurchaseItem[];
    total_amount: number;
    status: 'pending' | 'approved' | 'rejected' | 'completed';
    created_at?: string;
}
