/**
 * User Context - سياق المستخدم
 * نسخة نظيفة - Local Storage
 */

import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';
import { User, Language } from '../../types';
import { authService, setupAuthListener } from '../../services/auth';
import { DatabaseService } from '../../services/databaseService';
import { translations } from '../../i18n/translations';
import type { Session } from '../../services/auth'; // Import local Session type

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

    // تحويل مستخدم إلى نموذج المستخدم المحلي
    const mapAuthUser = useCallback((authUser: any | null): User | null => {
        if (!authUser) return null;

        return {
            id: authUser.id,
            email: authUser.email || '',
            name: authUser.user_metadata?.full_name || authUser.email?.split('@')[0] || 'مستخدم',
            role: authUser.user_metadata?.role || 'user',
            companyId: authUser.user_metadata?.company_id || null,
            isActive: true,
            created_at: authUser.created_at
        };
    }, []);

    // جلب بيانات البروفايل
    const fetchProfile = useCallback(async (userId: string) => {
        try {
            // Local Storage: Profile likely created on signup or just use user metadata
            const { data } = await DatabaseService.selectOne('profiles', userId);
            return data;
        } catch (err) {
            console.error('❌ Error fetching profile:', err);
            return null;
        }
    }, []);

    // جلب الشركة
    const fetchUserCompany = useCallback(async (userId: string, metadataCompanyId?: string | null) => {
        try {
            // Check user_companies
            const { data: ucData } = await DatabaseService.select<any>('user_companies', {
                filter: { user_id: userId, is_active: true }
            });

            if (ucData && ucData.length > 0) {
                const link = ucData[0];
                setCompanyId(link.company_id);

                const { data: company } = await DatabaseService.selectOne<any>('companies', link.company_id);
                if (company) {
                    setCompanyState(company);
                }
                return link.company_id;
            } else if (metadataCompanyId) {
                // Fallback: Use metadata if no DB link found
                console.warn('⚠️ No active user_companies link found, falling back to metadata company_id');
                setCompanyId(metadataCompanyId);

                // Try to fetch company details to confirm it exists
                const { data: company } = await DatabaseService.selectOne<any>('companies', metadataCompanyId);
                if (company) {
                    setCompanyState(company);
                }
                return metadataCompanyId;
            }

            return null;
        } catch (err) {
            console.warn('⚠️ No company found for user');
            return null;
        }
    }, []);

    // Legacy: Fetch Companies
    const refreshCompanies = useCallback(async () => {
        // Validation stub
    }, []);

    // التحقق من المستخدم الحالي عند التحميل
    useEffect(() => {
        let mounted = true;
        let authSubscription: any = null;

        const initializeAuth = async () => {
            if (!mounted) return;

            console.log('🔍 Checking current user (UserContext)...');
            setIsLoading(true);

            try {
                // Create a timeout promise to prevent hanging
                const timeoutPromise = new Promise((_, reject) =>
                    setTimeout(() => reject(new Error('Auth check timed out')), 60000)
                );

                const sessionPromise = authService.getSession();

                // Race against timeout
                const session = await Promise.race([sessionPromise, timeoutPromise]) as Session | null;

                if (mounted) {
                    if (session?.user) {
                        console.log('✅ User found:', session.user.email);
                        const mappedUser = mapAuthUser(session.user);
                        setUserState(mappedUser);
                        setIsAuthenticated(true);
                        setUserRoleState(mappedUser?.role || 'user');

                        // Fetch company
                        await fetchUserCompany(session.user.id, mappedUser?.companyId);
                    } else {
                        console.log('ℹ️ No user logged in');
                        setUserState(null);
                        setIsAuthenticated(false);
                    }
                }
            } catch (error: any) {
                console.error('❌ Auth check error:', error.message);
                if (mounted) {
                    setUserState(null);
                    setIsAuthenticated(false);
                }
            } finally {
                if (mounted) {
                    setIsLoading(false);
                }
            }
        };

        initializeAuth();

        // الاستماع لتغييرات المصادقة
        // Use the new exposed setupAuthListener style if acceptable, or standard subscription
        // الاستماع لتغييرات المصادقة
        // Use the new exposed setupAuthListener style if acceptable, or standard subscription
        const setupListener = () => {
            console.log('🎧 Setting up auth listener in UserContext...');
            try {
                // setupAuthListener returns the subscription directly
                authSubscription = setupAuthListener(async (event, session, profile) => {
                    if (!mounted) return;
                    console.log(`🔄 Auth state changed (UserContext): ${event}`);

                    if (session?.user) {
                        const mappedUser = mapAuthUser(session.user);
                        // If profile is passed, use it to enhance the user object
                        if (profile) {
                            mappedUser!.name = profile.full_name || mappedUser!.name;
                            mappedUser!.role = profile.role || mappedUser!.role;
                            mappedUser!.companyId = profile.company_id || mappedUser!.companyId;
                        }

                        setUserState(mappedUser);
                        setIsAuthenticated(true);
                        setUserRoleState(mappedUser?.role || 'user');
                        if (mappedUser?.companyId) {
                            setCompanyId(mappedUser.companyId);
                            // Only fetch if we don't have company data or it changed
                            if (currentCompany?.id !== mappedUser.companyId) {
                                await fetchUserCompany(session.user.id, mappedUser.companyId);
                            }
                        } else {
                            await fetchUserCompany(session.user.id, undefined);
                        }
                    } else {
                        setUserState(null);
                        setIsAuthenticated(false);
                        setCompanyId(null);
                        setCompanyState(null);
                    }
                });
            } catch (err) {
                console.error('❌ Error setting up auth listener:', err);
            }
        };

        setupListener();

        return () => {
            mounted = false;
            if (authSubscription?.unsubscribe) {
                authSubscription.unsubscribe();
            }
        };
    }, [mapAuthUser, fetchUserCompany]);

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
        setCompanyId(id);
        const { data } = await DatabaseService.selectOne<any>('companies', id);
        if (data) setCompanyState(data);
        return true;
    }, []);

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

    const contextValue = React.useMemo<UserContextValue>(() => ({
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
        currentCompany,
        companies,
        switchCompany,
        refreshCompanies,
        roleName,
        availableRoles
    }), [
        user,
        isAuthenticated,
        isLoading,
        setUser,
        logout,
        language,
        setLanguageAndSave,
        t,
        userRole,
        setUserRole,
        isAdmin,
        isManager,
        companyId,
        currentCompany,
        companies,
        switchCompany,
        refreshCompanies,
        roleName
    ]);

    return (
        <UserContext.Provider value={contextValue}>
            {children}
        </UserContext.Provider>
    );
};
export const useUser = () => {
    const context = useContext(UserContext);
    if (!context) throw new Error('useUser must be used within UserProvider');
    return context;
};
