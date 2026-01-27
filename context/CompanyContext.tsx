/**
 * Company Context
 * سياق خاص لإدارة الشركات (الإنشاء، التبديل، التحديث)
 * تم فصله عن SettingsContext لتخفيف الحمل وتحسين الأداء.
 */

import React, { createContext, useContext, useState, useEffect, useCallback, useMemo } from 'react';
import { supabase } from '../lib/supabaseClient';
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

    // Ref to track if initialization for the current user/companyId is in progress or done
    const initRef = React.useRef({ userId: '', companyId: '', done: false });

    // Initial Load based on UserContext
    useEffect(() => {
        let mounted = true;
        const currentUserId = user?.id;

        // Skip if invalid user or already initialized for this exact ID
        if (!currentUserId) return;
        if (initRef.current.userId === currentUserId && initRef.current.done) {
            return;
        }

        const initCompany = async () => {
            if (initRef.current.userId === currentUserId && initRef.current.done) return;

            // Lock immediately to prevent parallel runs
            initRef.current = { userId: currentUserId, companyId: '', done: true };

            if (mounted) setIsLoading(true);

            try {
                // Determine effective company ID
                let effectiveCompanyId = companyId;

                // If no company ID provided by UserContext, try to find one
                if (!effectiveCompanyId) {
                    const { data: existingLinks } = await supabase
                        .from('user_companies')
                        .select('company_id')
                        .eq('user_id', currentUserId)
                        .limit(1);

                    if (existingLinks && existingLinks.length > 0) {
                        effectiveCompanyId = (existingLinks[0] as any).company_id;
                        logger.info('🔗 Found linked company:', effectiveCompanyId);
                    }
                }

                if (effectiveCompanyId) {
                    const { company } = await loadCompanyFromSupabase(effectiveCompanyId);
                    if (mounted && company) {
                        setCompanies([company]);
                        setActiveCompanyId(company.id);
                        logger.info('✅ Company initialized:', company.id);
                    }
                }
            } catch (error) {
                logger.error('Failed to initialize company', error as Error);
            } finally {
                if (mounted) setIsLoading(false);
            }
        };

        // Run initialization
        initCompany();

        return () => {
            mounted = false;
        };
        // Depend explicitly on user.id only. companyId is read once inside.
        // We do NOT want to re-run just because companyId context updates, as that might be circular.
    }, [user?.id]);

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

    const value = useMemo<CompanyContextValue>(() => ({
        companies,
        activeCompanyId,
        activeCompany,
        isLoading,
        addCompany,
        updateCompany,
        deleteCompany,
        switchCompany,
        refreshCompanies
    }), [
        companies,
        activeCompanyId,
        activeCompany,
        isLoading,
        addCompany,
        updateCompany,
        deleteCompany,
        switchCompany,
        refreshCompanies
    ]);

    return (
        <CompanyContext.Provider value={value}>
            {children}
        </CompanyContext.Provider>
    );
};

// Hook to consume the company context
export const useCompany = () => {
    const context = useContext(CompanyContext);

    // If used outside provider, we can fallback or throw. 
    // For safety in this legacy-mixed codebase, we'll try to return a safe structure but warn.
    if (!context) {
        console.warn('⚠️ useCompany used outside of CompanyProvider. Fetches will be disabled or limited.');
        return {
            companies: [],
            activeCompanyId: '',
            activeCompany: null,
            isLoading: false,
            company: null,
            loading: false,
            addCompany: async () => { },
            updateCompany: async () => { },
            deleteCompany: async () => { },
            switchCompany: () => { },
            refreshCompanies: async () => { },
            refreshCompany: async () => { }
        };
    }

    // Map context values to the shape expected by consumers
    return {
        ...context,
        // Legacy aliases
        company: context.activeCompany,
        loading: context.isLoading,
        refreshCompany: context.refreshCompanies
    };
};
