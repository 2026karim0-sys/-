/**
 * Company Context
 * سياق خاص لإدارة الشركات (الإنشاء، التبديل، التحديث)
 * تم فصله عن SettingsContext لتخفيف الحمل وتحسين الأداء.
 */

import React, { createContext, useContext, useState, useEffect, useCallback, useMemo } from 'react';
import { supabase } from '../lib/supabase';
import { CompanyInfo } from '../types/settings-extended';
import { useUser } from './app/UserContext';
import { settingsApiService, loadCompanyFromSupabase } from '../services/settingsApiService';
import { logger } from '../lib/logger';
import { getDefaultCompany } from './settings/defaults';

interface CompanyContextValue {
    companies: CompanyInfo[];
    activeCompanyId: string;
    activeCompany: CompanyInfo | null;
    isLoading: boolean;

    // Actions
    addCompany: (company: Omit<CompanyInfo, 'id' | 'createdAt'>) => Promise<void>;
    updateCompany: (company: CompanyInfo) => Promise<void>;
    deleteCompany: (id: string) => Promise<void>;
    switchCompany: (id: string) => void;
    refreshCompanies: () => Promise<void>;
}

const CompanyContext = createContext<CompanyContextValue | undefined>(undefined);

export const CompanyProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
    const { user, companyId } = useUser();

    // State
    const [companies, setCompanies] = useState<CompanyInfo[]>([getDefaultCompany()]);
    const [activeCompanyId, setActiveCompanyId] = useState<string>('default');
    const [isLoading, setIsLoading] = useState(false);

    // Initial Load based on UserContext
    useEffect(() => {
        const initCompany = async () => {
            // Case 1: User has a companyId in their profile
            if (companyId) {
                setIsLoading(true);
                try {
                    const { company } = await loadCompanyFromSupabase(companyId);
                    if (company) {
                        setCompanies([company]);
                        setActiveCompanyId(company.id);
                        logger.info('✅ Company context initialized', { companyId: company.id });
                    } else {
                        // CompanyId exists but record not found (deleted?)
                        logger.warn('Company ID found but record missing', { companyId });
                        // Fallback: Create or Reset
                        // If we are in a fresh env, we might need to create one.
                    }
                } catch (error) {
                    logger.error('Failed to load company in CompanyContext', error as Error);
                } finally {
                    setIsLoading(false);
                }
            }
            // Case 2: User has NO companyId (Fresh Install / New User)
            else if (user) {
                logger.info('🆕 No company associated with user. Checking for any existing company...');

                // Check if ANY company exists (maybe manual insert?)
                // Or auto-create default 'My Company'
                try {
                    // Start Loading
                    setIsLoading(true);

                    // 1. Double Check DB for existing companies (Avoid Duplicates)
                    const { data: existingLinks } = await supabase
                        .from('user_companies')
                        .select('company_id')
                        .eq('user_id', user.id)
                        .limit(1);

                    if (existingLinks && existingLinks.length > 0) {
                        const foundId = existingLinks[0].company_id;
                        logger.warn('⚠️ Found existing company link during auto-create check. Using it instead.', { foundId });

                        const { company } = await loadCompanyFromSupabase(foundId);
                        if (company) {
                            setCompanies([company]);
                            setActiveCompanyId(company.id);
                            setIsLoading(false);
                            return; // Stop here, do not create new one
                        }
                    }

                    // 2. If truly no company, auto-create default 'My Company'
                    const defaultC = getDefaultCompany();
                    // We need a proper service method for creation that returns the full object
                    // Importing 'companyService' to use 'createCompany'
                    const { companyService } = await import('../services/companyService');

                    // Provide minimal required fields
                    const newCompany = await companyService.createCompany({
                        name: defaultC.name,
                        email: user.email,
                        // owner_id will be handled by service or RLS
                    });

                    if (newCompany) {
                        logger.info('✨ Auto-created default company', { id: newCompany.id });
                        setCompanies([newCompany]);
                        setActiveCompanyId(newCompany.id);
                        // UserContext should theoretically update if we link it, 
                        // but for now local state is enough to unblock UI.
                        // Ideally we update the user profile too.
                    }
                } catch (e) {
                    logger.error('Failed to auto-create company', e);
                } finally {
                    setIsLoading(false);
                }
            }
        };

        const timer = setTimeout(initCompany, 1000); // Slight delay to ensure Auth/UserContext is settled
        return () => clearTimeout(timer);
    }, [companyId, user]);

    // Active Company Derived State
    const activeCompany = useMemo(() =>
        companies.find(c => c.id === activeCompanyId) || companies[0] || null
        , [companies, activeCompanyId]);

    // Actions
    const addCompany = useCallback(async (companyData: Omit<CompanyInfo, 'id' | 'createdAt'>) => {
        // Logic placeholder - usually creates via RPC then reloads
        // For now, localized logic similar to SettingsContext legacy
        const newCompany: CompanyInfo = {
            ...companyData,
            id: `company_${Date.now()}`,
            createdAt: new Date().toISOString()
        };
        setCompanies(prev => [...prev, newCompany]);
        // TODO: Call proper service to create in DB
    }, []);

    const updateCompany = useCallback(async (company: CompanyInfo) => {
        try {
            await settingsApiService.updateCompany(company);
            setCompanies(prev => prev.map(c => c.id === company.id ? { ...company, updatedAt: new Date().toISOString() } : c));
            logger.info('Company updated', { companyId: company.id });
        } catch (error) {
            logger.error('Failed to update company', error as Error);
            throw error;
        }
    }, []);

    const deleteCompany = useCallback(async (id: string) => {
        if (companies.length <= 1) {
            logger.warn('Cannot delete last company');
            return;
        }
        // TODO: Call service delete
        setCompanies(prev => prev.filter(c => c.id !== id));
        if (activeCompanyId === id) {
            setActiveCompanyId(companies[0]?.id || 'default');
        }
        logger.info('Company deleted', { companyId: id });
    }, [companies, activeCompanyId]);

    const switchCompany = useCallback((id: string) => {
        if (companies.find(c => c.id === id)) {
            setActiveCompanyId(id);
            logger.info('Company switched', { companyId: id });
            // In a real multi-tenant app, this might trigger a window reload or auth token refresh
        }
    }, [companies]);

    const refreshCompanies = useCallback(async () => {
        if (companyId) {
            const { company } = await loadCompanyFromSupabase(companyId);
            if (company) {
                setCompanies(prev => {
                    const exists = prev.find(p => p.id === company.id);
                    if (exists) return prev.map(p => p.id === company.id ? company : p);
                    return [...prev, company];
                });
            }
        }
    }, [companyId]);

    const value: CompanyContextValue = {
        companies,
        activeCompanyId,
        activeCompany,
        isLoading,
        addCompany,
        updateCompany,
        deleteCompany,
        switchCompany,
        refreshCompanies
    };

    return (
        <CompanyContext.Provider value={value}>
            {children}
        </CompanyContext.Provider>
    );
};

export const useCompany = () => {
    const context = useContext(CompanyContext);
    if (!context) {
        throw new Error('useCompany must be used within a CompanyProvider');
    }
    return context;
};
