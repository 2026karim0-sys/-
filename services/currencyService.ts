/**
 * Currency Service - خدمة العملات
 * إدارة العملات وأسعار الصرف
 */

import { supabase } from '../lib/supabaseClient';
import type { Currency, ExchangeRate, InsertType, UpdateType } from '../types/supabase-types';

export const CurrencyService = {
    // ========================================
    // CURRENCIES
    // ========================================

    /**
     * جلب كافة العملات المتاحة
     */
    async getAllCurrencies(): Promise<Currency[]> {
        const { data, error } = await supabase
            .from('currencies')
            .select('*')
            .eq('is_active', true)
            .order('name_ar');

        if (error) throw error;
        return data || [];
    },

    /**
     * إضافة عملة جديدة (للنظام)
     */
    async addCurrency(currency: Currency): Promise<Currency> {
        const { data, error } = await supabase
            .from('currencies')
            .insert(currency as never)
            .select()
            .single();

        if (error) throw error;
        return data;
    },

    // ========================================
    // EXCHANGE RATES
    // ========================================

    /**
     * جلب أسعار الصرف الحالية للشركة
     */
    async getCurrentRates(companyId: string): Promise<ExchangeRate[]> {
        // نجلب الأسعار التي ما زالت سارية (valid_to is null OR valid_to > now)
        const now = new Date().toISOString();

        const { data, error } = await supabase
            .from('exchange_rates')
            .select('*')
            .eq('company_id', companyId)
            .eq('company_id', companyId)
            // Get latest rates (could filter by date if needed, but for now just latest)
            .order('date', { ascending: false })
            .order('created_at', { ascending: false });

        if (error) throw error;
        return data || [];
    },

    /**
     * الحصول على سعر صرف محدد بين عملتين
     */
    async getExchangeRate(
        companyId: string,
        fromCurrency: string,
        toCurrency: string
    ): Promise<number> {
        if (fromCurrency === toCurrency) return 1;

        const rates = await CurrencyService.getCurrentRates(companyId);

        // البحث عن سعر مباشر
        const directRate = rates.find(r =>
            r.from_currency === fromCurrency && r.to_currency === toCurrency
        );
        if (directRate) return directRate.rate;

        // البحث عن سعر عكسي (1 / Rate)
        const inverseRate = rates.find(r =>
            r.from_currency === toCurrency && r.to_currency === fromCurrency
        );
        if (inverseRate && inverseRate.rate !== 0) return 1 / inverseRate.rate;

        // يمكن إضافة منطق للبحث عن سعر مركب عبر عملة وسيطة (مثل الدولار) هنا

        return 1; // الافتراضي إذا لم يوجد سعر
    },

    /**
     * إضافة/تحديث سعر صرف
     */
    async setExchangeRate(exchangeRate: InsertType<'exchange_rates'>): Promise<ExchangeRate> {
        // Just insert the new rate. History is preserved by date/created_at.
        const { data, error } = await supabase
            .from('exchange_rates')
            .insert({
                ...exchangeRate,
                date: new Date().toISOString().split('T')[0], // Ensure date is set
            } as never)
            .select()
            .single();

        if (error) throw error;
        return data;
    }
};
