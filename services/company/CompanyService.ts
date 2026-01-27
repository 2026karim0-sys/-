
import { BaseService } from '../baseService';
import { Company } from '../../types/database';
import { supabase } from '../../lib/supabaseClient';

export class CompanyService extends BaseService<'companies'> {
    constructor() {
        super('companies');
    }

    /**
     * Get the current user's company (via Profile)
     */
    async getCurrentCompany(): Promise<Company | null> {
        const { data: { user } } = await supabase.auth.getUser();
        if (!user) return null;

        // Optimized: fetching profile with company join if possible, or just id
        const { data: profile } = await supabase
            .from('profiles')
            .select('company_id')
            .eq('id', user.id)
            .maybeSingle();

        if (profile?.company_id) {
            return this.getById(profile.company_id);
        }

        return null; // No company assigned or profile missing
    }

    /**
     * Update company settings
     * Validates and updates the JSONB settings column
     */
    async updateSettings(companyId: string, settings: Partial<Company['settings']>) {
        const current = await this.getById(companyId);
        if (!current) throw new Error('Company not found');

        const newSettings = {
            ...(current.settings || {}),
            ...settings
        };

        return this.update(companyId, { settings: newSettings });
    }

    /**
     * Get all companies the user is a member of (RLS filtered)
     */
    async getUserCompanies(): Promise<Company[]> {
        return this.getAll();
    }

    /**
     * Check if current user is an admin/owner
     */
    async isAdmin(): Promise<boolean> {
        const { data: { user } } = await supabase.auth.getUser();
        if (!user) return false;

        const { data: profile } = await supabase
            .from('profiles')
            .select('role')
            .eq('id', user.id)
            .maybeSingle();

        return profile?.role === 'owner' || profile?.role === 'admin';
    }
}

export const companyService = new CompanyService();
