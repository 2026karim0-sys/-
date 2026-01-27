/**
 * Settings API Service
 * خدمة API موحدة لإعدادات التطبيق
 * 
 * تم استخراج هذه الخدمة من SettingsContext.tsx لفصل منطق API عن State Management
 */

import { supabase } from '../lib/supabaseClient';
import { BranchService } from './branchService';
import { CurrencyService as currencyApi } from './currencyService'; // Exported as currencyApi
import { fiscalYearsService } from './fiscalYearsService';
import { companyService } from './companyService';
import type { Branch, UpdateType, InsertType } from '../types/supabase-helpers';
import type { FiscalYear } from '../types/accounting';
import type { Currency, ExchangeRateRecord } from '../types/common';
import type { CompanyInfo, AppSettingsExtended } from '../types/settings-extended';
import { logger } from '../lib/logger';

// ===================== Types =====================
export interface SettingsApiData {
    company: CompanyInfo | null;
    branches: Branch[];
    fiscalPeriods: FiscalYear[];
    currencies: Currency[];
    exchangeRates: ExchangeRateRecord[];
    settings?: Partial<AppSettingsExtended>; // Added settings
}

export interface LoadSettingsResult {
    success: boolean;
    data: SettingsApiData;
    error?: string;
}

// ===================== UUID Validation =====================
const isValidUUID = (id: string): boolean => {
    return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id);
};

// ===================== Company =====================
export const loadCompanyFromSupabase = async (companyId: string): Promise<{ company: CompanyInfo | null, settings: Partial<AppSettingsExtended> | null }> => {
    if (!companyId || companyId === 'default-company-id' || !isValidUUID(companyId)) {
        return { company: null, settings: null };
    }

    try {
        const { data: company, error } = await supabase
            .from('companies')
            .select('*')
            .eq('id', companyId)
            .single();

        if (error || !company) {
            logger.error('Error loading company from Supabase', error);
            return { company: null, settings: null };
        }

        const companyData = company as any;

        logger.info('✅ Loaded company from Supabase', { name: companyData.name });

        const companyInfo: CompanyInfo = {
            id: companyData.id,
            name: companyData.name || 'شركتي',
            nameEn: companyData.name_en,
            phone: companyData.phone || '',
            email: companyData.email,
            address: companyData.address || '',
            city: companyData.city,
            country: companyData.country,
            website: companyData.website,
            taxNumber: companyData.tax_number,
            commercialRegister: companyData.commercial_register,
            logo: companyData.logo_url || companyData.logo, // Handle potential naming diff
            baseCurrency: companyData.base_currency_code || 'IQD',
            fiscalYearStart: companyData.fiscal_year_start_month ? `01-${companyData.fiscal_year_start_month.toString().padStart(2, '0')}` : '01-01',
            createdAt: companyData.created_at || new Date().toISOString()
        };

        const settings = companyData.settings as Partial<AppSettingsExtended>;

        return { company: companyInfo, settings };
    } catch (err) {
        logger.error('Error in loadCompanyFromSupabase', err as Error);
        return { company: null, settings: null };
    }
};

export const updateCompanyInSupabase = async (company: CompanyInfo): Promise<boolean> => {
    try {
        await companyService.updateCompany(company.id, {
            name: company.name,
            name_en: company.nameEn,
            phone: company.phone,
            email: company.email,
            address: company.address,
            city: company.city,
            country: company.country,
            tax_number: company.taxNumber,
            commercial_register: company.commercialRegister,
            logo: company.logo // Changed from logo_url to logo as per type error
        });
        logger.info('Company saved to Supabase', { companyId: company.id });
        return true;
    } catch (error) {
        logger.error('Failed to save company to Supabase', error as Error);
        return false;
    }
};

// ===================== Settings Persistence =====================
export const saveSettingsToSupabase = async (companyId: string, settings: Partial<AppSettingsExtended>): Promise<boolean> => {
    if (!isValidUUID(companyId)) return false;

    try {
        // We only save the dynamic parts of settings, not the company info which is separate
        // Filter out what we don't want to save if necessary, or save entire blob
        const { error } = await (supabase
            .from('companies') as any)
            .update({ settings: settings as any })
            .eq('id', companyId);

        if (error) throw error;

        logger.debug('Settings jsonb saved to Supabase', { companyId });
        return true;
    } catch (error) {
        logger.error('Failed to save settings to Supabase', error as Error);
        return false;
    }
};

// ===================== Load All Settings =====================
export const loadAllSettings = async (companyId: string): Promise<LoadSettingsResult> => {
    if (!isValidUUID(companyId)) {
        return {
            success: false,
            data: {
                company: null,
                branches: [],
                fiscalPeriods: [],
                currencies: [],
                exchangeRates: [],
                settings: undefined
            },
            error: 'Invalid company ID'
        };
    }

    try {
        // 0. Fetch Company & Settings (Joined)
        const { company, settings } = await loadCompanyFromSupabase(companyId);

        // 1. Fetch Branches
        const branches = await BranchService.getBranches(companyId);

        // 2. Fetch Fiscal Periods
        const fiscalPeriods = await fiscalYearsService.getAll();

        // 3. Fetch Currencies
        const allCurrencies = await currencyApi.getAllCurrencies();
        const currencies: Currency[] = allCurrencies.map((c: any) => ({
            code: c.code,
            nameAr: c.name_ar,
            nameEn: c.name_en,
            symbol: c.symbol || '',
            decimalPlaces: c.decimal_places || 2,
            isActive: c.is_active ?? true,
            isDefault: c.is_base || false,
            createdAt: c.created_at || new Date().toISOString(),
            position: 'after' as const
        }));

        // 4. Fetch Exchange Rates
        const rates = await currencyApi.getCurrentRates(companyId);
        const exchangeRates: ExchangeRateRecord[] = rates.map((r: any) => ({
            id: r.id,
            fromCurrency: r.from_currency,
            toCurrency: r.to_currency,
            rate: r.rate,
            date: r.valid_from,
            note: 'From Database',
            createdBy: 'system',
            createdAt: r.created_at
        }));

        return {
            success: true,
            data: {
                company,
                branches,
                fiscalPeriods,
                currencies,
                exchangeRates,
                settings: settings || undefined
            }
        };
    } catch (error: any) {
        if (process.env.NODE_ENV === 'development' && error?.name !== 'AbortError') {
            logger.debug('Settings refresh skipped due to backend issue');
        }
        return {
            success: false,
            data: {
                company: null,
                branches: [],
                fiscalPeriods: [],
                currencies: [],
                exchangeRates: []
            },
            error: error?.message || 'Failed to load settings'
        };
    }
};

// ===================== Branches =====================
export const branchesApi = {
    add: async (branch: InsertType<Branch>): Promise<Branch> => {
        const newBranch = await BranchService.addBranch(branch);
        logger.info('Branch added', { id: newBranch.id });
        return newBranch;
    },

    update: async (id: string, branch: UpdateType<Branch>): Promise<Branch> => {
        const updated = await BranchService.updateBranch(id, branch);
        logger.info('Branch updated', { id });
        return updated;
    },

    delete: async (id: string): Promise<void> => {
        await BranchService.deleteBranch(id);
        logger.info('Branch deleted', { id });
    }
};

// ===================== Fiscal Periods =====================
export const fiscalPeriodsApi = {
    add: async (period: InsertType<FiscalYear>): Promise<FiscalYear | null> => {
        const newYear = await fiscalYearsService.create(period);
        if (newYear) {
            logger.info('Fiscal period added', { id: newYear.id });
        }
        return newYear;
    },

    update: async (id: string, period: UpdateType<FiscalYear>): Promise<FiscalYear | null> => {
        const updated = await fiscalYearsService.update(id, period);
        if (updated) {
            logger.info('Fiscal period updated', { id });
        }
        return updated;
    },

    delete: async (id: string): Promise<boolean> => {
        const success = await fiscalYearsService.delete(id);
        if (success) {
            logger.info('Fiscal period deleted', { id });
        }
        return success;
    },

    close: async (id: string): Promise<boolean> => {
        const success = await fiscalYearsService.close(id);
        if (success) {
            logger.info('Fiscal period closed', { id });
        }
        return success;
    }
};

// ===================== Exchange Rates =====================
export const exchangeRatesApi = {
    add: async (companyId: string, rate: {
        fromCurrency: string;
        toCurrency: string;
        rate: number;
        date: string;
    }): Promise<boolean> => {
        if (!isValidUUID(companyId)) {
            logger.warn('Cannot save exchange rate: Invalid Company ID', { companyId });
            return false;
        }

        try {
            await currencyApi.setExchangeRate({
                company_id: companyId,
                from_currency: rate.fromCurrency,
                to_currency: rate.toCurrency,
                rate: rate.rate,
                valid_from: rate.date
            } as any);
            logger.info('Exchange rate saved to backend');
            return true;
        } catch (error) {
            logger.error('Failed to save exchange rate', error as Error);
            return false;
        }
    }
};

export { currencyApi }; // Explicit export for ReferenceDataContext

// ===================== Export =====================
export const settingsApiService = {
    loadCompany: loadCompanyFromSupabase,
    updateCompany: updateCompanyInSupabase,
    saveSettings: saveSettingsToSupabase, // Added export
    loadAllSettings,
    branches: branchesApi,
    fiscalPeriods: fiscalPeriodsApi,
    exchangeRates: exchangeRatesApi,
    isValidUUID
};

export default settingsApiService;
