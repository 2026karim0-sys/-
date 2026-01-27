/**
 * Company Service - Index
 * ملف التصدير الرئيسي لخدمة الشركات
 * 
 * تم إعادة هيكلة الملف الأصلي (902 سطر) إلى:
 * - types.ts - الأنواع
 * - localStorage.ts - التخزين المحلي
 * - cache.ts - الكاش
 * - mappers.ts - دوال التحويل
 * - companyCore.ts - العمليات الأساسية
 * - companyUsers.ts - إدارة المستخدمين
 * - companyDiagnostics.ts - التشخيص والإصلاح
 */

// تصدير الأنواع
export * from './types';

// تصدير الدوال
export * from './localStorage';
export * from './cache';
export * from './mappers';
export * from './companyCore';
export * from './companyUsers';
export * from './companyDiagnostics';

// للتوافق مع الكود القديم - نُنشئ كائن companyService
import * as core from './companyCore';
import * as users from './companyUsers';
import * as diagnostics from './companyDiagnostics';
import { mapSupabaseCompany } from './mappers';
import { clearCache } from './cache';
import { supabase } from '../../lib/supabaseClient';
import { CompanyData, UserProfile } from './types';
import { profileService } from '../profileService';
import { authService } from '../auth';
import { getCachedProfile, setCachedProfile } from './cache';
import { companyService as smartService } from './CompanyService';

// Helper functions
const generateUUID = (): string => crypto.randomUUID();
const getCurrentTimestamp = (): string => new Date().toISOString();

export const companyService = {
    // Core operations (Delegated to Smart Service)
    getUserCompanies: smartService.getUserCompanies.bind(smartService),

    async getCurrentCompany(): Promise<CompanyData | null> {
        const company = await smartService.getCurrentCompany();
        return company ? mapSupabaseCompany(company) : null;
    },

    async getCompanyId(): Promise<string | null> {
        const company = await smartService.getCurrentCompany();
        return company?.id || null;
    },

    async getCurrentProfile(): Promise<UserProfile | null> {
        // Implementation ported to CompanyService? Not yet, kept local logic or use smartService if added
        // For now, keep ensuring profile existence via authService/profileService
        // But let's use the logic we had, adapted
        const cached = getCachedProfile();
        if (cached) return cached;
        const user = await authService.getUser();
        if (!user) return null;
        const company = await this.getCurrentCompany();
        if (!company) return null;

        const profile = await profileService.getProfile(user.id, company.id);
        if (profile) {
            const userProfile: UserProfile = {
                id: profile.id,
                company_id: profile.company_id,
                name: profile.name || '',
                email: profile.email,
                phone: profile.phone,
                role: profile.role,
                is_active: profile.is_active,
                created_at: profile.created_at
            };
            setCachedProfile(userProfile);
            return userProfile;
        }
        return null;
    },

    createCompany: core.createCompany,

    async updateCompany(id: string, updates: Partial<CompanyData>): Promise<CompanyData | null> {
        // Use smart service to update
        // Need to map keys if necessary? CompanyData vs Company table.
        // Assuming keys match for now or just generic object
        const updated = await smartService.update(id, updates as any);
        return mapSupabaseCompany(updated);
    },

    switchCompany: core.switchCompany,

    // Deprecated initialization (handled by Triggers)
    async initializeCompanyData(companyId: string): Promise<void> {
        console.warn('initializeCompanyData is deprecated. Realtime triggers handle this.');
    },

    // User management (Legacy)
    addUserToCompany: users.addUserToCompany,
    removeUserFromCompany: users.removeUserFromCompany,
    getCompanyUsers: users.getCompanyUsers,
    changeUserRole: users.changeUserRole,
    hasAccessToCompany: users.hasAccessToCompany,

    isAdmin: smartService.isAdmin.bind(smartService),

    // Diagnostics
    diagnoseUserSetup: diagnostics.diagnoseUserSetup,
    ensureUserCompanyRoleExists: diagnostics.ensureUserCompanyRoleExists,

    // Helpers
    mapSupabaseCompany,
    clearCache
};

export default companyService;
