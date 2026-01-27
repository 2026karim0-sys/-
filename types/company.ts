/**
 * Organization Types - أنواع الشركة والمستخدمين
 * متوافق مع قاعدة البيانات الجديدة (Supabase)
 */

// Remove Database import
// import { Database } from './supabase-database';

// Define loose types for now since we removed the generated schema
export interface CompanyRow {
    id: string;
    created_at: string;
    name_ar?: string;
    name_en?: string;
    company_code?: string;
    owner_id?: string;
    logo_url?: string;
    website?: string;
    email?: string;
    phone?: string;
    address?: string;
    city?: string;
    country?: string;
    is_active?: boolean;
    subscription_plan?: string;
    subscription_status?: string;
    updated_at?: string;
}

export interface ProfileRow {
    id: string;
    user_id?: string;
    created_at: string;
    updated_at?: string;
    username?: string;
    full_name?: string;
    avatar_url?: string;
    website?: string;
    email?: string;
}

export interface UserCompanyRow {
    id: string;
    user_id: string;
    company_id: string;
    role: string;
    is_active: boolean;
    created_at: string;
    joined_at?: string;
    is_owner?: boolean;
}

// أدوار المستخدمين
export type UserRole = 'admin' | 'manager' | 'accountant' | 'cashier' | 'viewer' | 'employee';

export const ROLE_NAMES: Record<UserRole, string> = {
    admin: 'مدير النظام',
    manager: 'مدير',
    accountant: 'محاسب',
    cashier: 'كاشير',
    viewer: 'مشاهد',
    employee: 'موظف'
};

// الشركة
export interface Company extends CompanyRow {
    // Legacy mapping helpers
    taxNumber?: string;
    baseCurrencyCode?: string;
}

// المستخدم
export interface User extends ProfileRow {
    // Current active role in the app
    role: UserRole | string;
    companyId?: string;
    name?: string; // For backward compatibility
    isActive?: boolean; // For backward compatibility
}

// بروفايل المستخدم في شركة
export interface UserProfile extends ProfileRow {
    // Extended with current company context
    company_id: string;
    is_active: boolean;
    name?: string; // For backward compatibility
    phone?: string;
    role: UserRole;
}

// مستخدم الشركة - CompanyUser
export interface CompanyUser {
    id: string;
    name: string;
    email?: string;
    phone?: string;
    role: UserRole;
    isActive: boolean;
    createdAt: string;
    updatedAt: string;
}

// عضوية المستخدم في شركة
export interface CompanyMembership extends UserCompanyRow {

}

// إعدادات الشركة
export interface CompanySettings {
    invoice_prefix: string;
    invoice_start_number: number;
    default_tax_rate: number;
    default_terms: number;
    date_format: string;
    decimal_places: number;
    currency_symbol: string;
    auto_generate_vouchers: boolean;
    [key: string]: any;
}

export const DEFAULT_COMPANY_SETTINGS = {
    invoice_prefix: "INV",
    invoice_start_number: 1000,
    default_tax_rate: 0,
    default_terms: 30,
    date_format: "DD/MM/YYYY",
    decimal_places: 2,
    currency_symbol: "د.ع",
    auto_generate_vouchers: true
};

// ==========================================
// Legacy exports for backward compatibility
// ==========================================

// Organization aliases removed
// export interface Organization extends Company { }
// export interface OrganizationSettings extends CompanySettings { }

// مشاركة بيانات الفرع - Branch Data Sharing
export interface BranchDataSharing {
    inventory: boolean;
    customers: boolean;
    suppliers: boolean;
    products: boolean;
    accounts: boolean;
    [key: string]: boolean;
}

// Branch stub for compatibility (branches table exists but handled differently now)
export interface Branch {
    id: string;
    companyId: string;
    name: string;
    nameEn?: string;
    code: string; // Not in new schema, purely virtual
    address?: string;
    phone?: string;
    email?: string;
    managerId?: string;
    isMain: boolean; // Not in new schema
    isActive: boolean;
    createdAt: string;
    updatedAt: string;
    dataSharing: BranchDataSharing;
}

export const DEFAULT_DATA_SHARING: BranchDataSharing = {
    inventory: true,
    customers: true,
    suppliers: true,
    products: true,
    accounts: true
};

export interface BranchInvitation {
    id: string;
    branchId: string;
    email: string;
    roleId: string;
    invitedBy: string;
    expiresAt: string;
    status: 'pending' | 'accepted' | 'expired' | 'cancelled';
    createdAt: string;
}
