/**
 * Company Core - العمليات الأساسية للشركات
 * Local Storage Implementation
 */

import { authService } from '../auth';
import { supabase } from '../../lib/supabaseClient';
import { DatabaseService } from '../databaseService';
import { CompanyData, CreateCompanyData } from './types';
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

const generateUUID = (): string => crypto.randomUUID();
const getCurrentTimestamp = (): string => new Date().toISOString();

/**
 * الحصول على جميع شركات المستخدم
 */
export async function getUserCompanies(): Promise<CompanyData[]> {
    try {
        const user = await authService.getUser();
        if (!user) {
            console.warn('⚠️ getUserCompanies: No authenticated user');
            return [];
        }

        // 1. Get links
        const { data: userCompanies } = await DatabaseService.select<any>('user_companies', {
            filter: { user_id: user.id }
        });

        if (!userCompanies || userCompanies.length === 0) {
            return [];
        }

        const companyIds = userCompanies.map(uc => uc.company_id);

        // 2. Get companies
        // DatabaseService.select doesn't support 'in' natively yet in our simple mock, 
        // but we can fetch all or fetch one by one. For small local data, fetching all is fine.
        const { data: allCompanies } = await DatabaseService.select<any>('companies');

        if (!allCompanies) return [];

        const myCompanies = allCompanies.filter(c => companyIds.includes(c.id));

        return myCompanies.map((c: any) => mapSupabaseCompany(c));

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
        const user = await authService.getUser();
        if (!user) return null;

        const savedCompanyId = getStoredCompanyId();
        const companies = await getUserCompanies();

        if (companies.length === 0) {
            // Create default company for new user
            const newCompany = await createCompanyFn({
                name: 'شركتي',
                name_en: 'My Company'
            });
            if (newCompany) {
                setCachedCompany(newCompany);
                return newCompany;
            }
            // Fallback if creation fails (shouldn't happen locally)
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
        const user = await authService.getUser();
        if (!user) {
            return null;
        }

        const company = await getCurrentCompanyFn();
        return company?.id || null;
    } catch (error) {
        console.error('❌ Error in getCompanyId:', error);
        return null;
    }
}

/**
 * إنشاء شركة جديدة
 */
export async function createCompany(data: { name: string; name_ar?: string; owner_id?: string; name_en?: string }): Promise<CompanyData | null> {
    try {
        const user = await authService.getUser();
        if (!user) return null;

        const ownerId = data.owner_id || user.id;

        // 1. Create Company
        const { data: companyData, error } = await (supabase as any)
            .from('companies')
            .insert([{
                name: data.name,
                name_ar: data.name_ar || data.name,
                owner_id: ownerId,
                // Add default name_en if needed or handle it in DB default
            }])
            .select()
            .single();

        if (error) {
            console.error('Supabase error creating company:', error);
            throw new Error(`فشل إنشاء الشركة: ${error.message}`);
        }

        // 2. Link User to Company (Owner)
        if (companyData) {
            const { error: userCompanyError } = await (supabase as any)
                .from('user_companies')
                .insert([{
                    user_id: ownerId,
                    company_id: companyData.id,
                    role: 'owner',
                    is_active: true
                }]);

            if (userCompanyError) {
                console.error('Error linking user to company:', userCompanyError);
            }

            const mapped = mapSupabaseCompany(companyData);
            setCachedCompany(mapped);
            setCurrentCompanyId(companyData.id);
            return mapped;
        }

        return null;

    } catch (error) {
        console.error('Error creating company:', error);
        throw error;
    }
}

/**
 * تحديث الشركة
 */
export async function updateCompany(id: string, updates: Partial<CompanyData>): Promise<CompanyData | null> {
    try {
        const payload = {
            name: updates.name,
            name_en: updates.name_en,
            phone: updates.phone,
            email: updates.email,
            address: updates.address,
            city: updates.city,
            country: updates.country,
            website: updates.website,
            logo_url: updates.logo,
            tax_number: updates.tax_number,
            commercial_register: updates.commercial_register,
            settings: updates.settings // JSONB
        };

        // Filter out undefined
        const cleanPayload = Object.fromEntries(
            Object.entries(payload).filter(([_, v]) => v !== undefined)
        );

        const { data, error } = await (supabase as any)
            .from('companies')
            .update(cleanPayload)
            .eq('id', id)
            .select()
            .single();

        if (error) {
            console.error('Supabase update company error:', error);
            return null;
        }

        if (!data) return null;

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
        const companies = await getUserCompanies();
        if (!companies.find(c => c.id === companyId)) {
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

export { clearCache };
