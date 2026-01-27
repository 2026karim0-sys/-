/**
 * Business Partners Service - خدمة الشركاء التجاريين (العملاء والموردين)
 * يوحد العملاء والموردين في جدول واحد
 */

import { supabase } from '../lib/supabaseClient';
import { companyService } from './companyService';
import type { Partner, Insert, Update, PartyType } from '../types/supabase-helpers';

export const businessPartnersService = {
    /**
     * جلب جميع الشركاء
     */
    async getAll(type?: PartyType): Promise<Partner[]> {
        try {
            const companyId = await companyService.getCompanyId();
            if (!companyId) return [];

            let query = (supabase as any)
                .from('partners')
                .select('*')
                .eq('company_id', companyId)
                .eq('is_active', true)
                .order('name');

            if (type) {
                query = query.eq('type', type);
            }

            const { data, error } = await query;

            if (error) {
                console.error('Error fetching partners:', error);
                return [];
            }

            return data || [];
        } catch (error) {
            console.error('Error in getAll partners:', error);
            return [];
        }
    },

    /**
     * جلب العملاء فقط
     */
    async getCustomers(): Promise<Partner[]> {
        return this.getAll('customer');
    },

    /**
     * جلب الموردين فقط
     */
    async getSuppliers(): Promise<Partner[]> {
        return this.getAll('supplier');
    },

    /**
     * جلب شريك واحد
     */
    async getById(id: string): Promise<Partner | null> {
        try {
            const { data, error } = await (supabase as any)
                .from('partners')
                .select('*')
                .eq('id', id)
                .single();

            if (error) return null;
            return data;
        } catch {
            return null;
        }
    },

    /**
     * إنشاء شريك جديد
     */
    async create(partner: Insert<Partner>): Promise<Partner | null> {
        console.log('🚀 Creating partner:', partner);
        try {
            const companyId = await companyService.getCompanyId();
            if (!companyId) throw new Error('Company ID not found');

            const payload = {
                ...partner,
                company_id: companyId,
                type: partner.type || 'customer', // Default to customer if missing
                created_at: new Date().toISOString(),
                updated_at: new Date().toISOString()
            };

            const { data, error } = await (supabase as any)
                .from('partners')
                .insert(payload)
                .select()
                .single();

            if (error) {
                console.error('Error creating partner:', error);
                throw error;
            }

            return data;
        } catch (error) {
            console.error('Error in create partner:', error);
            return null;
        }
    },

    /**
     * تحديث شريك
     */
    async update(id: string, updates: Update<Partner>): Promise<Partner | null> {
        try {
            const { data, error } = await (supabase as any)
                .from('partners')
                .update({
                    ...updates,
                    updated_at: new Date().toISOString()
                })
                .eq('id', id)
                .select()
                .single();

            if (error) {
                console.error('Error updating partner:', error);
                return null;
            }

            return data;
        } catch {
            return null;
        }
    },

    /**
     * حذف شريك (soft delete)
     */
    async delete(id: string): Promise<boolean> {
        try {
            const { error } = await (supabase as any)
                .from('partners')
                .update({ is_active: false })
                .eq('id', id);

            return !error;
        } catch {
            return false;
        }
    },

    /**
     * البحث عن شركاء
     */
    async search(query: string, type?: PartyType): Promise<Partner[]> {
        try {
            const companyId = await companyService.getCompanyId();
            if (!companyId) return [];

            let dbQuery = (supabase as any)
                .from('partners')
                .select('*')
                .eq('company_id', companyId)
                .eq('is_active', true)
                .or(`name.ilike.%${query}%,phone.ilike.%${query}%,email.ilike.%${query}%`)
                .limit(20);

            if (type) {
                dbQuery = dbQuery.eq('type', type);
            }

            const { data, error } = await dbQuery;

            if (error) return [];
            return data || [];
        } catch {
            return [];
        }
    }
};

export default businessPartnersService;
