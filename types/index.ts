// Re-export all types from sub-files for easy importing

// Basic types first (no dependencies)
export * from './common';
export * from './ui';

// Organization before auth/permissions (they depend on it)
// Note: User is exported from both common.ts and organization.ts
// We explicitly re-export from organization to avoid ambiguity
export type {
    CompanyRow,
    ProfileRow,
    UserCompanyRow,
    UserRole,
    Company,
    User,
    UserProfile,
    CompanyMembership,
    CompanySettings,
    Organization,
    OrganizationSettings,
    Branch,
    BranchInvitation,
    CompanyUser,
    BranchDataSharing
} from './organization';

export { ROLE_NAMES, DEFAULT_COMPANY_SETTINGS, DEFAULT_DATA_SHARING } from './organization';

// Core business types  
export * from './settings-extended';
export * from './sales';
export * from './expenses';

export * from './inventory';
export * from './suppliers';
export * from './purchases';
export * from './finance';
export * from './customers';
export * from './vouchers';

export * from './webhooks';

// Auth after organization (depends on it)
export * from './auth';
export * from './activityLog';
export * from './sync';

// Database types including Product
export type { Product } from './database';