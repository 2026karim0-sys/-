/**
 * Sales Types - أنواع المبيعات
 * متوافقة مع قاعدة البيانات Supabase
 * تستخدم snake_case لتتوافق مع DB
 */

import { Database } from './supabase-database';

// DB Row types
export type SaleRow = Database['public']['Tables']['sales']['Row'];
export type SaleItemRow = Database['public']['Tables']['sale_items']['Row'];
export type SaleInsert = Database['public']['Tables']['sales']['Insert'];
export type SaleItemInsert = Database['public']['Tables']['sale_items']['Insert'];

// Status values allowed by DB
export type SaleStatus = 'draft' | 'confirmed' | 'posted' | 'void' | 'paid';

// Invoice types allowed by DB
export type InvoiceType = 'standard' | 'simplified' | 'credit_note' | 'debit_note';

// Payment methods allowed by DB
export type SalePaymentMethod = 'cash' | 'bank' | 'credit' | 'viza' | 'card' | 'credit_card' | 'debit_card';

/**
 * عنصر فاتورة بيع
 * يطابق جدول sale_items
 */
export interface SaleItem {
    id?: string;
    sale_id: string;
    product_id?: string | null;
    product_name: string;
    product_sku?: string | null;
    quantity: number;
    unit_id?: string | null;
    unit_price: number;
    discount_amount?: number | null;
    tax_rate?: number | null;
    // GENERATED columns - لا تُدخل، تُحسب تلقائياً
    subtotal_before_tax?: number | null;
    tax_amount?: number | null;
    total?: number | null;
    created_at?: string;
}

/**
 * فاتورة بيع
 * يطابق جدول sales
 */
export interface Sale {
    id: string;
    company_id: string;
    invoice_number: string;
    invoice_type?: InvoiceType | string | null;
    date: string;
    due_date?: string | null;
    customer_id?: string | null;
    warehouse_id?: string | null;

    // Financials
    currency_code?: string | null;
    exchange_rate?: number | null;
    subtotal?: number | null;
    tax_total?: number | null;
    discount_total?: number | null;
    shipping_cost?: number | null;
    grand_total?: number | null;
    paid_amount?: number | null;
    // GENERATED - لا تُدخل
    remaining_amount?: number | null;

    payment_method?: SalePaymentMethod | string | null;
    status?: SaleStatus | string | null;
    notes?: string | null;

    created_by?: string | null;
    updated_by?: string | null;
    created_at?: string;
    updated_at?: string;

    // Relations (joined data)
    items?: SaleItem[];
    customer?: { name: string } | null;
    warehouse?: { name: string } | null;
}

/**
 * عنصر فاتورة بيع (UI)
 */
export interface SaleItemUI extends SaleItem {
    saleId?: string;
    productId?: string | null;
    productName?: string;
    unitPrice?: number;
    taxRate?: number;
}

/**
 * Helper type for UI (camelCase aliases)
 */
export interface SaleUI extends Sale {
    invoiceNumber?: string;
    invoiceType?: string | null;
    dueDate?: string | null;
    customerId?: string | null;
    warehouseId?: string | null;
    currencyCode?: string | null;
    exchangeRate?: number | null;
    subTotal?: number | null;
    taxTotal?: number | null;
    discountTotal?: number | null;
    shippingCost?: number | null;
    grandTotal?: number | null;
    paidAmount?: number | null;
    remainingAmount?: number | null;
    paymentMethod?: string | null;
    createdBy?: string | null;
    customerName?: string;
    saleCurrency?: string;
    baseGrandTotal?: number;

    // UI Aliases that might not be in base Sale
    companyId?: string;

    // Override items with UI version
    items?: SaleItemUI[];
}

/**
 * تحويل من snake_case إلى camelCase للعرض
 */
export function toSaleUI(s: Sale): SaleUI {
    return {
        ...s,
        invoiceNumber: s.invoice_number,
        invoiceType: s.invoice_type,
        dueDate: s.due_date,
        customerId: s.customer_id,
        warehouseId: s.warehouse_id,
        currencyCode: s.currency_code,
        exchangeRate: s.exchange_rate,
        subTotal: s.subtotal,
        taxTotal: s.tax_total,
        discountTotal: s.discount_total,
        shippingCost: s.shipping_cost,
        grandTotal: s.grand_total,
        paidAmount: s.paid_amount,
        remainingAmount: s.remaining_amount,
        paymentMethod: s.payment_method,
        createdBy: s.created_by,
        customerName: s.customer?.name,
        saleCurrency: s.currency_code || undefined,
    };
}

/**
 * مرتجع مبيعات
 */
export interface SaleReturn {
    id: string;
    return_number: string;
    sale_id: string;
    return_date: string;
    customer_id?: string | null;
    customer_name?: string;
    items: SaleItem[];
    subtotal?: number | null;
    tax_total?: number | null;
    grand_total?: number | null;
    reason?: string;
    status: 'pending' | 'approved' | 'rejected' | 'completed';
    created_at?: string;
    // Helper
    invoice_number?: string;
}

