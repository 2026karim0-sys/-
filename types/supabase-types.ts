/**
 * Supabase Types - Type re-exports for backward compatibility
 * This file re-exports types from database.ts for modules that import from here
 */

export * from './database';

// Additional types used by components

export interface TrialBalanceEntry {
    id: string;
    code: string;
    name: string;
    type: 'asset' | 'liability' | 'equity' | 'revenue' | 'expense';
    total_debit: number;
    total_credit: number;
    net_balance: number;
}

export interface Notification {
    id: string;
    user_id: string;
    company_id?: string;
    type: 'info' | 'warning' | 'error' | 'success';
    title: string;
    message: string;
    is_read: boolean;
    link?: string;
    created_at: string;
}

export interface BranchData {
    id: string;
    organization_id: string;
    name: string;
    name_en?: string;
    code: string;
    address?: string;
    city?: string;
    country: string;
    phone?: string;
    email?: string;
    manager_id?: string;
    is_main: boolean;
    is_active: boolean;
    created_at: string;
    updated_at: string;
}

// Report Types - أنواع التقارير
export interface IncomeStatement {
    company_id: string;
    total_revenue: number;
    total_expenses: number;
    net_profit: number;
}

export interface BalanceSheet {
    company_id: string;
    total_assets: number;
    total_liabilities: number;
    total_equity: number;
    current_earnings: number;
}

export interface PartnerBalance {
    partner_id: string;
    partner_name: string;
    company_id: string;
    current_balance: number;
    last_transaction_date?: string;
}

// Return Types - أنواع المرتجعات
export interface Return {
    id: string;
    company_id: string;
    return_number: string;
    type: 'sale' | 'purchase';
    original_document_id?: string;
    partner_id?: string;
    date: string;
    subtotal: number;
    tax_total: number;
    total_amount: number;
    reason?: string;
    status: 'pending' | 'approved' | 'completed' | 'cancelled';
    notes?: string;
    created_by?: string;
    created_at: string;
    updated_at?: string;
    items?: ReturnItem[];
}

export interface ReturnItem {
    id: string;
    return_id: string;
    product_id: string;
    product_name?: string;
    quantity: number;
    unit_price: number;
    total: number;
    reason?: string;
}
