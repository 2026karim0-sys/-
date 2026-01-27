/**
 * Fiscal Years Service - خدمة السنوات المالية
 * Inherits from BaseService for standardized operations
 */

import { supabase, generateUUID, getCurrentTimestamp } from '../lib/supabaseClient';
import { BaseService } from './baseService';
import { FiscalYear } from '../types/accounting';

export class FiscalYearsService extends BaseService<'fiscal_years'> {
    constructor() {
        super('fiscal_years');
    }

    /**
     * جلب جميع السنوات المالية
     */
    async getAll(): Promise<FiscalYear[]> {
        const companyId = await this.getCompanyId();
        if (!companyId) return [];

        const { data, error } = await supabase
            .from(this.tableName)
            .select('*')
            .eq('company_id', companyId)
            .order('start_date', { ascending: false });

        if (error) {
            console.error('Error fetching fiscal years:', error);
            return [];
        }

        return (data || []) as FiscalYear[];
    }

    /**
     * جلب السنة المالية النشطة
     */
    async getActive(): Promise<FiscalYear | null> {
        const companyId = await this.getCompanyId();
        if (!companyId) return null;

        const { data, error } = await supabase
            .from(this.tableName)
            .select('*')
            .eq('company_id', companyId)
            .eq('is_active', true)
            .single();

        if (error) return null;
        return data as FiscalYear;
    }

    /**
     * إنشاء سنة مالية جديدة
     */
    async create(data: Partial<FiscalYear> & { name: string; start_date: string; end_date: string }): Promise<FiscalYear> {
        const companyId = await this.getCompanyId();
        if (!companyId) throw new Error('No company ID');

        // إذا كانت نشطة، إلغاء تفعيل السنوات الأخرى
        if (data.is_active) {
            await supabase
                .from(this.tableName)
                .update({ is_active: false } as any)
                .eq('company_id', companyId);
        }

        const payload = {
            id: generateUUID(),
            company_id: companyId,
            name: data.name,
            start_date: data.start_date,
            end_date: data.end_date,
            is_active: data.is_active ?? false,
            is_closed: false,
            created_at: getCurrentTimestamp(),
            ...data
        };

        return super.create(payload as any) as Promise<FiscalYear>;
    }

    /**
     * تفعيل سنة مالية
     */
    async activate(id: string): Promise<boolean> {
        const companyId = await this.getCompanyId();
        if (!companyId) return false;

        // إلغاء تفعيل السنوات الأخرى
        await supabase
            .from(this.tableName)
            .update({ is_active: false } as any)
            .eq('company_id', companyId);

        // تفعيل السنة المطلوبة
        const { error } = await supabase
            .from(this.tableName)
            .update({ is_active: true } as any)
            .eq('id', id)
            // .eq('is_closed', false) // Optional check
            ;

        return !error;
    }

    /**
     * إغلاق سنة مالية
     */
    async close(id: string): Promise<boolean> {
        const { error } = await supabase
            .from(this.tableName)
            .update({
                is_closed: true,
                is_active: false,
                closed_at: getCurrentTimestamp()
            } as any)
            .eq('id', id);

        return !error;
    }

    /**
     * التحقق من وجود سنة مالية للتاريخ
     */
    async getForDate(date: string): Promise<FiscalYear | null> {
        const companyId = await this.getCompanyId();
        if (!companyId) return null;

        const { data, error } = await supabase
            .from(this.tableName)
            .select('*')
            .eq('company_id', companyId)
            .lte('start_date', date)
            .gte('end_date', date)
            .single();

        if (error) return null;
        return data as FiscalYear;
    }
}

export const fiscalYearsService = new FiscalYearsService();
