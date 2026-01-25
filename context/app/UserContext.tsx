/**
 * User Context - سياق المستخدم
 * نسخة نظيفة - Supabase فقط
 */

import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';
import { User, Language } from '../../types';
import { authService } from '../../services/auth';
import { supabase } from '../../lib/supabase';
import { translations } from '../../i18n/translations';
import type { Session, User as SupabaseUser } from '@supabase/supabase-js';

interface UserContextValue {
    user: User | null;
    isAuthenticated: boolean;
    isLoading: boolean;
    setUser: (user: User | null) => void;
    logout: () => Promise<void>;
    language: Language;
    setLanguage: (lang: Language) => void;
    t: (key: string) => string;

    // الأدوار
    userRole: string;
    setUserRole: (role: string) => void;
    isAdmin: boolean;
    isManager: boolean;

    // الشركة الحالية
    // الشركة الحالية
    companyId: string | null;

    // Legacy Compatibility
    currentCompany: any | null;
    companies: any[];
    switchCompany: (companyId: string) => Promise<boolean>;
    refreshCompanies: () => Promise<void>;
    roleName: string;
    availableRoles: { id: string; name: string }[];
}

const UserContext = createContext<UserContextValue | undefined>(undefined);

export const UserProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
    const [isLoading, setIsLoading] = useState(true);
    const [user, setUserState] = useState<User | null>(null);
    const [userRole, setUserRoleState] = useState<string>('user');
    const [isAuthenticated, setIsAuthenticated] = useState<boolean>(false);
    const [language, setLanguageState] = useState<Language>('ar');
    const [companyId, setCompanyId] = useState<string | null>(null);
    const [currentCompany, setCompanyState] = useState<any | null>(null);
    const [companies, setCompanies] = useState<any[]>([]);

    // تحويل مستخدم Supabase إلى نموذج المستخدم المحلي
    const mapSupabaseUser = useCallback((supabaseUser: SupabaseUser | null): User | null => {
        if (!supabaseUser) return null;

        return {
            id: supabaseUser.id,
            email: supabaseUser.email || '',
            name: supabaseUser.user_metadata?.full_name || supabaseUser.email?.split('@')[0] || 'مستخدم',
            role: supabaseUser.user_metadata?.role || 'user',
            companyId: supabaseUser.user_metadata?.company_id || null,
            isActive: true
        };
    }, []);

    // جلب بيانات البروفايل من قاعدة البيانات
    const fetchProfile = useCallback(async (userId: string) => {
        try {
            const { data, error } = await supabase
                .from('profiles')
                .select('*')
                .eq('id', userId)
                .single();

            if (error) {
                console.warn('⚠️ Profile not found, will be created on first action');
                return null;
            }

            return data;
        } catch (err) {
            console.error('❌ Error fetching profile:', err);
            return null;
        }
    }, []);

    // جلب الشركة من user_companies
    const fetchUserCompany = useCallback(async (userId: string) => {
        try {
            // First try profiles table
            const profile = await fetchProfile(userId);
            if (profile) {
                // Look for user_companies link
                const { data: ucData } = await supabase
                    .from('user_companies')
                    .select('company_id, is_owner, role')
                    .eq('user_id', profile.id)
                    .eq('is_active', true)
                    .limit(1)
                    .single();

                if (ucData) {
                    setCompanyId(ucData.company_id);

                    // Fetch full company details
                    const { data: companyData } = await supabase
                        .from('companies')
                        .select('*')
                        .eq('id', ucData.company_id)
                        .single();

                    if (companyData) {
                        setCompanyState(companyData);
                    }

                    return ucData.company_id;
                }
            }
            return null;
        } catch (err) {
            console.warn('⚠️ No company found for user');
            return null;
        }
    }, [fetchProfile]);

    // Legacy: Fetch Companies
    const refreshCompanies = useCallback(async () => {
        // This should be implemented using companyService.getUserCompanies()
        // For now, we stub it or fetch basic info if possible
        try {
            // We can dynamically import to avoid circular dependencies if needed, 
            // but here we will just manage the state if passed or updated
            // For valid implementation, we need to import getUserCompanies from services/company/companyCore
            // See import below
        } catch (e) {
            console.error("Error refreshing companies", e);
        }
    }, []);

    // التحقق من المستخدم الحالي عند التحميل
    useEffect(() => {
        const initializeAuth = async () => {
            console.log('🔍 Checking current user...');

            try {
                const session = await authService.getSession();

                if (session?.user) {
                    console.log('✅ User found:', session.user.email);

                    const mappedUser = mapSupabaseUser(session.user);
                    setUserState(mappedUser);
                    setIsAuthenticated(true);
                    setUserRoleState(mappedUser?.role || 'user');

                    // جلب الشركة
                    await fetchUserCompany(session.user.id);
                } else {
                    console.log('ℹ️ No user logged in');
                    setUserState(null);
                    setIsAuthenticated(false);
                }
            } catch (error: any) {
                console.error('❌ Auth check error:', error.message);
                setUserState(null);
                setIsAuthenticated(false);
            } finally {
                console.log('✅ Loading complete');
                setIsLoading(false);
            }
        };

        initializeAuth();

        // الاستماع لتغييرات المصادقة
        const { data: { subscription } } = authService.onAuthStateChange(async (event, session) => {
            console.log('🔄 Auth state changed:', event);

            if (session?.user) {
                const mappedUser = mapSupabaseUser(session.user);
                setUserState(mappedUser);
                setIsAuthenticated(true);
                setUserRoleState(mappedUser?.role || 'user');
                await fetchUserCompany(session.user.id);
            } else {
                setUserState(null);
                setIsAuthenticated(false);
                setCompanyId(null);
                setCompanyState(null);
            }
        });

        return () => {
            subscription.unsubscribe();
        };
    }, [mapSupabaseUser, fetchUserCompany]); // Removed redundant dependencies

    // تطبيق اللغة على الصفحة
    useEffect(() => {
        document.documentElement.dir = language === 'ar' ? 'rtl' : 'ltr';
        document.documentElement.lang = language;
    }, [language]);

    const setUser = useCallback((newUser: User | null) => {
        setUserState(newUser);
        setIsAuthenticated(!!newUser);
    }, []);

    const logout = useCallback(async () => {
        console.log('🚪 Logging out...');
        await authService.signOut();
        setUserState(null);
        setIsAuthenticated(false);
        setCompanyId(null);
        setCompanyState(null);
    }, []);

    const setLanguage = useCallback((lang: Language) => {
        setLanguageState(lang);
    }, []);

    const setLanguageAndSave = useCallback((lang: Language) => {
        setLanguage(lang);
        localStorage.setItem('app_language', lang);
    }, [setLanguage]);

    const setUserRole = useCallback((role: string) => {
        setUserRoleState(role);
    }, []);

    const t = useCallback((key: string) => translations[language][key] || key, [language]);

    // حساب الصلاحيات
    const isAdmin = userRole === 'admin' || userRole === 'super_admin';
    const isManager = userRole === 'admin' || userRole === 'manager' || userRole === 'company_owner';

    // Legacy Helpers
    const switchCompany = useCallback(async (id: string) => {
        // Stub implementation
        console.log("Switching to company", id);
        setCompanyId(id);
        // Refresh company data
        const { data } = await supabase.from('companies').select('*').eq('id', id).single();
        if (data) setCompanyState(data);
        return true;
    }, []);

    // Derived Legacy Props
    // const currentCompany = companyId ? { id: companyId, name: 'Company' } : null; // Minimal stub


    // Role Names
    const roleNames: Record<string, string> = {
        admin: 'مدير النظام',
        manager: 'مدير',
        accountant: 'محاسب',
        cashier: 'كاشير',
        viewer: 'مشاهد'
    };
    const roleName = roleNames[userRole] || userRole;

    const availableRoles = [
        { id: 'admin', name: roleNames.admin },
        { id: 'manager', name: roleNames.manager },
        { id: 'accountant', name: roleNames.accountant },
        { id: 'cashier', name: roleNames.cashier },
        { id: 'viewer', name: roleNames.viewer }
    ];

    return (
        <UserContext.Provider value={{
            user,
            isAuthenticated,
            isLoading,
            setUser,
            logout,
            language,
            setLanguage: setLanguageAndSave,
            t,
            userRole,
            setUserRole,
            isAdmin,
            isManager,
            companyId,

            // Legacy
            currentCompany,
            companies,
            switchCompany,
            refreshCompanies,
            roleName,
            availableRoles
        }}>
            {children}
        </UserContext.Provider>
    );
};

export const useUser = () => {
    const context = useContext(UserContext);
    if (!context) throw new Error('useUser must be used within UserProvider');
    return context;
};
