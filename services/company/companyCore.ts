/**
 * Company Core - العمليات الأساسية للشركات
 * Supabase Only
 */

import { supabase } from '../../lib/supabase';
import { profileService } from '../profileService';
import { CompanyData, CreateCompanyData, DEFAULT_COMPANY_SETTINGS } from './types';

// Helper functions
const generateUUID = (): string => crypto.randomUUID();
const getCurrentTimestamp = (): string => new Date().toISOString();
import { mapSupabaseCompany } from './mappers';
import {
    getCurrentCompanyId as getStoredCompanyId,
    setCurrentCompanyId
} from './localStorage';
import {
    getCachedCompany,
    setCachedCompany,
    clearCache
} from './cache';

/**
 * الحصول على جميع شركات المستخدم
 */
export async function getUserCompanies(): Promise<CompanyData[]> {
    try {
        const { data: { user } } = await supabase.auth.getUser();
        if (!user) {
            console.warn('⚠️ getUserCompanies: No authenticated user');
            return [];
        }

        console.log('🔍 Fetching companies for user:', user.id);

        // First try user_companies table
        const { data: userCompanies, error: ucError } = await supabase
            .from('user_companies')
            .select('company_id')
            .eq('user_id', user.id);

        if (ucError) {
            console.error('❌ Error fetching user_companies:', ucError);
        }

        if (userCompanies && userCompanies.length > 0) {
            const companyIds = userCompanies.map(uc => uc.company_id);
            const { data, error } = await supabase
                .from('companies')
                .select('*')
                .in('id', companyIds);

            if (error) {
                console.error('❌ Error fetching companies:', error);
                return [];
            }

            if (data && data.length > 0) {
                console.log('✅ Found', data.length, 'companies');
                return data.map((c: any) => mapSupabaseCompany(c));
            }
        }

        // Fallback: try to get company from profile - REMOVED (Legacy)
        // Profiles table no longer has company_id. Use user_companies instead.

        console.warn('⚠️ No companies found for user');
        return [];
    } catch (error) {
        console.error('❌ Error getting user companies:', error);
        return [];
    }
}

/**
 * الحصول على الشركة الحالية للمستخدم
 */
export async function getCurrentCompany(
    createCompanyFn: (data: CreateCompanyData) => Promise<CompanyData | null>
): Promise<CompanyData | null> {
    const cached = getCachedCompany();
    if (cached) return cached;

    try {
        const { data: { user } } = await supabase.auth.getUser();
        if (!user) return null;

        const savedCompanyId = getStoredCompanyId();
        const companies = await getUserCompanies();

        if (companies.length === 0) {
            const newCompany = await createCompanyFn({
                name: 'شركتي',
                name_en: 'My Company'
            });
            if (newCompany) {
                setCachedCompany(newCompany);
                return newCompany;
            }
            return null;
        }

        const company = savedCompanyId
            ? companies.find(c => c.id === savedCompanyId) || companies[0]
            : companies[0];

        setCachedCompany(company);
        return company;
    } catch (error) {
        console.error('Error getting current company:', error);
        return null;
    }
}

/**
 * الحصول على معرف الشركة الحالية
 */
export async function getCompanyId(
    getCurrentCompanyFn: () => Promise<CompanyData | null>
): Promise<string | null> {
    try {
        const { data: { user } } = await supabase.auth.getUser();
        if (!user) {
            console.error('❌ getCompanyId: No user logged in');
            return null;
        }

        // Try to get company from profile - REMOVED (Legacy)

        // Try user_companies table
        try {
            const { data: userCompany } = await supabase
                .from('user_companies')
                .select('company_id')
                .eq('user_id', user.id)
                .limit(1)
                .single();

            if (userCompany?.company_id) {
                console.log('✅ Got company ID from user_companies:', userCompany.company_id);
                return userCompany.company_id;
            }
        } catch (err) {
            console.warn('⚠️ Could not get company ID from user_companies:', err);
        }

        const company = await getCurrentCompanyFn();
        if (company?.id) {
            console.log('✅ Got company ID from getCurrentCompany:', company.id);
            return company.id;
        }

        console.error('❌ getCompanyId: Could not get current company. Data operations will fail!');
        return null;
    } catch (error) {
        console.error('❌ Error in getCompanyId:', error);
        return null;
    }
}

/**
 * إنشاء شركة جديدة
 */
export async function createCompany(data: CreateCompanyData): Promise<CompanyData | null> {
    try {
        const { data: { user } } = await supabase.auth.getUser();
        if (!user) return null;

        const rpcParams = {
            company_name: data.name,
            owner_name: user.user_metadata?.name || data.name,
            owner_phone: data.phone || ''
        };
        console.log('📤 createCompany: Calling RPC with:', rpcParams);

        const { data: rpcResult, error: rpcError } = await supabase.rpc('register_new_company', rpcParams);

        if (rpcError) {
            console.error('❌ Error creating company (RPC):', rpcError);
            return null;
        }

        console.log('✅ Created company via RPC:', rpcResult);

        // Fetch the newly created company
        const newCompanyId = (rpcResult as any)?.company_id;

        if (newCompanyId) {
            const { data: companyData } = await supabase
                .from('companies')
                .select('*')
                .eq('id', newCompanyId)
                .single();

            if (companyData) {
                const mappedCompany = mapSupabaseCompany(companyData);
                setCachedCompany(mappedCompany);
                setCurrentCompanyId(newCompanyId);
                return mappedCompany;
            }
        }
        return null;
    } catch (error) {
        console.error('Error creating company:', error);
        return null;
    }
}

/**
 * تحديث الشركة
 */
export async function updateCompany(id: string, updates: Partial<CompanyData>): Promise<CompanyData | null> {
    try {
        const now = getCurrentTimestamp();

        const { data, error } = await supabase
            .from('companies')
            .update({ ...updates, updated_at: now })
            .eq('id', id)
            .select()
            .single();

        if (error || !data) {
            console.error('❌ Error updating company:', error);
            return null;
        }

        const updatedCompany = mapSupabaseCompany(data);
        const cached = getCachedCompany();
        if (cached?.id === id) {
            setCachedCompany(updatedCompany);
        }
        return updatedCompany;
    } catch (error) {
        console.error('Error updating company:', error);
        return null;
    }
}

/**
 * التبديل بين الشركات
 */
export async function switchCompany(companyId: string): Promise<boolean> {
    try {
        const { data: { user } } = await supabase.auth.getUser();
        if (!user) return false;

        const isMember = await profileService.isMember(user.id, companyId);
        if (!isMember) {
            console.error('User is not a member of this company');
            return false;
        }

        setCurrentCompanyId(companyId);
        clearCache();

        console.log('✅ تم التبديل إلى الشركة:', companyId);
        return true;
    } catch (error) {
        console.error('Error switching company:', error);
        return false;
    }
}

// إعادة تصدير clearCache
export { clearCache };
