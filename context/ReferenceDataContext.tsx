import React, { createContext, useContext, useState, useCallback, useEffect } from 'react';
import { Currency, ExchangeRateRecord } from '../types/common';
import { Branch, InsertType, UpdateType } from '../types/database';
import { FiscalYear } from '../types/accounting';
import { loadAllSettings, branchesApi, fiscalPeriodsApi, exchangeRatesApi, currencyApi } from '../services/settingsApiService';
import { useUser } from './app/UserContext';
import { useCompany } from './CompanyContext';
import { logger } from '../lib/logger';
import { settingsApiService } from '../services/settingsApiService';

interface ReferenceDataContextValue {
    isLoading: boolean;
    refreshData: () => Promise<void>;

    // ===== الفروع =====
    branches: Branch[];
    addBranch: (branch: InsertType<Branch>) => Promise<void>;
    updateBranch: (id: string, branch: UpdateType<Branch>) => Promise<void>;
    deleteBranch: (id: string) => Promise<void>;

    // ===== الفترات المالية =====
    fiscalPeriods: FiscalYear[];
    addFiscalPeriod: (period: InsertType<FiscalYear>) => Promise<void>;
    updateFiscalPeriod: (id: string, period: UpdateType<FiscalYear>) => Promise<void>;
    closeFiscalPeriod: (id: string) => Promise<void>;

    // ===== العملات =====
    currencies: Currency[];
    addCurrency: (currency: Omit<Currency, 'createdAt'>) => Promise<void>;
    updateCurrency: (currency: Currency) => Promise<void>;
    deleteCurrency: (code: string) => Promise<void>;
    setDefaultCurrency: (code: string) => void; // Usually updates settings, but kept here if it affects currency list structure
    getCurrency: (code: string) => Currency | undefined;

    // ===== أسعار الصرف =====
    exchangeRates: ExchangeRateRecord[];
    addExchangeRate: (rate: Omit<ExchangeRateRecord, 'id' | 'createdAt'>) => Promise<void>;
    getExchangeRate: (from: string, to: string, date?: string) => number;
    getExchangeHistory: (from: string, to: string, limit?: number) => ExchangeRateRecord[];
    convertAmount: (amount: number, from: string, to: string, date?: string) => number;
    formatCurrency: (amount: number, currencyCode?: string) => string;
}

const ReferenceDataContext = createContext<ReferenceDataContextValue | undefined>(undefined);

export const ReferenceDataProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
    const { activeCompanyId } = useCompany();
    const [isLoading, setIsLoading] = useState(false);

    const [branches, setBranches] = useState<Branch[]>([]);
    const [fiscalPeriods, setFiscalPeriods] = useState<FiscalYear[]>([]);
    const [currencies, setCurrencies] = useState<Currency[]>([]);
    const [exchangeRates, setExchangeRates] = useState<ExchangeRateRecord[]>([]);

    const refreshData = useCallback(async () => {
        if (!activeCompanyId || !settingsApiService.isValidUUID(activeCompanyId)) return;

        setIsLoading(true);
        try {
            // Load all reference data
            const result = await loadAllSettings(activeCompanyId);
            if (result.success) {
                setBranches(result.data.branches || []);
                setFiscalPeriods(result.data.fiscalPeriods || []);
                setCurrencies(result.data.currencies || []);
                setExchangeRates(result.data.exchangeRates || []);
            }
        } catch (error) {
            logger.error('Failed to load reference data', error as Error);
        } finally {
            setIsLoading(false);
        }
    }, [activeCompanyId]);

    useEffect(() => {
        refreshData();
    }, [refreshData]);

    // ===== Branch Implementations =====
    const addBranch = useCallback(async (branch: InsertType<Branch>) => {
        try {
            const newBranch = await branchesApi.add(branch);
            setBranches(prev => [...prev, newBranch]);
        } catch (e) {
            logger.error('Failed to add branch', e as Error);
            throw e;
        }
    }, []);

    const updateBranch = useCallback(async (id: string, updates: UpdateType<Branch>) => {
        try {
            const updated = await branchesApi.update(id, updates);
            setBranches(prev => prev.map(b => b.id === id ? updated : b));
        } catch (e) {
            logger.error('Failed to update branch', e as Error);
            throw e;
        }
    }, []);

    const deleteBranch = useCallback(async (id: string) => {
        try {
            await branchesApi.delete(id);
            setBranches(prev => prev.filter(b => b.id !== id));
        } catch (e) {
            logger.error('Failed to delete branch', e as Error);
            throw e;
        }
    }, []);

    // ===== Fiscal Year Implementations =====
    const addFiscalPeriod = useCallback(async (period: InsertType<FiscalYear>) => {
        try {
            const newPeriod = await fiscalPeriodsApi.add(period);
            if (newPeriod) {
                setFiscalPeriods(prev => [...prev, newPeriod]);
            }
        } catch (e) {
            logger.error('Failed to add fiscal period', e as Error);
            throw e;
        }
    }, []);

    const updateFiscalPeriod = useCallback(async (id: string, updates: UpdateType<FiscalYear>) => {
        try {
            const updated = await fiscalPeriodsApi.update(id, updates);
            if (updated) {
                setFiscalPeriods(prev => prev.map(p => p.id === id ? updated : p));
            }
        } catch (e) {
            logger.error('Failed to update fiscal period', e as Error);
            throw e;
        }
    }, []);

    const closeFiscalPeriod = useCallback(async (id: string) => {
        try {
            const updated = await fiscalPeriodsApi.close(id);
            setFiscalPeriods(prev => prev.map(p => p.id === id ? updated : p));
        } catch (e) {
            logger.error('Failed to close fiscal period', e as Error);
            throw e;
        }
    }, []);

    // ===== Currency Implementations =====
    const addCurrency = useCallback(async (currency: Omit<Currency, 'createdAt'>) => {
        // Placeholder: usually currencyApi.add or similar
        // For now just update local state if no API endpoint
        setCurrencies(prev => [...prev, currency as Currency]);
    }, []);

    const updateCurrency = useCallback(async (currency: Currency) => {
        setCurrencies(prev => prev.map(c => c.code === currency.code ? currency : c));
    }, []);

    const deleteCurrency = useCallback(async (code: string) => {
        setCurrencies(prev => prev.filter(c => c.code !== code));
    }, []);

    const setDefaultCurrency = useCallback((code: string) => {
        setCurrencies(prev => prev.map(c => ({ ...c, isDefault: c.code === code })));
        // Warning: This should ideally sync with AppSettings JSONB via Sync or separate update
    }, []);

    const getCurrency = useCallback((code: string) => {
        return currencies.find(c => c.code === code);
    }, [currencies]);

    // ===== Exchange Rate Implementations =====
    const addExchangeRate = useCallback(async (rate: Omit<ExchangeRateRecord, 'id' | 'createdAt'>) => {
        try {
            // Assuming exchangeRatesApi has add method, otherwise mock
            // const newRate = await exchangeRatesApi.add(rate);
            const newRate = { ...rate, id: Date.now().toString(), createdAt: new Date().toISOString() };
            setExchangeRates(prev => [...prev, newRate]);
        } catch (e) { console.error(e); }
    }, []);

    const getExchangeRate = useCallback((from: string, to: string, date?: string) => {
        if (from === to) return 1;
        // Simple latest rate logic
        const rate = exchangeRates.find(r => r.fromCurrency === from && r.toCurrency === to);
        return rate ? rate.rate : 1;
    }, [exchangeRates]);

    const getExchangeHistory = useCallback((from: string, to: string, limit = 10) => {
        return exchangeRates.filter(r => r.fromCurrency === from && r.toCurrency === to).slice(0, limit);
    }, [exchangeRates]);

    const convertAmount = useCallback((amount: number, from: string, to: string, date?: string) => {
        const rate = getExchangeRate(from, to, date);
        return amount * rate;
    }, [getExchangeRate]);

    const formatCurrency = useCallback((amount: number, currencyCode = 'SAR') => {
        return new Intl.NumberFormat('ar-SA', { style: 'currency', currency: currencyCode }).format(amount);
    }, []);

    const value = React.useMemo<ReferenceDataContextValue>(() => ({
        isLoading,
        refreshData,
        branches,
        addBranch,
        updateBranch,
        deleteBranch,
        fiscalPeriods,
        addFiscalPeriod,
        updateFiscalPeriod,
        closeFiscalPeriod,
        currencies,
        addCurrency,
        updateCurrency,
        deleteCurrency,
        setDefaultCurrency,
        getCurrency,
        exchangeRates,
        addExchangeRate,
        getExchangeRate,
        getExchangeHistory,
        convertAmount,
        formatCurrency
    }), [
        isLoading,
        refreshData,
        branches,
        addBranch,
        updateBranch,
        deleteBranch,
        fiscalPeriods,
        addFiscalPeriod,
        updateFiscalPeriod,
        closeFiscalPeriod,
        currencies,
        addCurrency,
        updateCurrency,
        deleteCurrency,
        setDefaultCurrency,
        getCurrency,
        exchangeRates,
        addExchangeRate,
        getExchangeRate,
        getExchangeHistory,
        convertAmount,
        formatCurrency
    ]);

    return <ReferenceDataContext.Provider value={value}>{children}</ReferenceDataContext.Provider>;
};

export const useReferenceData = () => {
    const context = useContext(ReferenceDataContext);
    if (context === undefined) {
        throw new Error('useReferenceData must be used within a ReferenceDataProvider');
    }
    return context;
};
