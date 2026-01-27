/**
 * Auth Service - خدمة المصادقة
 * تستخدم supabaseClient لدعم الوضعين (الحقيقي والمحلي)
 */

import { supabase } from '../../lib/supabaseClient';
import { User } from '../../types';

// واجهة الجلسة
export interface Session {
    access_token: string;
    refresh_token: string;
    expires_in: number;
    expires_at?: number;
    token_type: string;
    user: User;
}

export const fetchUserProfile = async (userId: string): Promise<any | null> => {
    try {
        // محاولة جلب الملف الشخصي مع retry
        let retries = 3;
        let lastError: any;

        while (retries > 0) {
            try {
                const { data, error } = await supabase
                    .from('profiles')
                    .select('*')
                    .eq('id', userId)
                    .maybeSingle(); // استخدم maybeSingle بدلاً من single لتجنب الأخطاء

                if (error) {
                    console.warn(`Profile fetch attempt ${4 - retries} failed:`, error);
                    lastError = error;
                    retries--;
                    await new Promise(resolve => setTimeout(resolve, 1000)); // انتظار ثانية
                    continue;
                }

                // إذا لم يوجد ملف شخصي، أنشئ واحداً
                if (!data) {
                    console.log('Creating new profile for user:', userId);
                    const { data: userData } = await supabase.auth.getUser();

                    if (userData.user) {
                        const { data: newProfile, error: createError } = await supabase
                            .from('profiles')
                            .insert([{
                                id: userId,
                                email: userData.user.email,
                                full_name: userData.user.user_metadata?.full_name || '',
                                company_id: null
                            }])
                            .select()
                            .single();

                        if (createError) {
                            console.error('Error creating profile:', createError);
                            return null;
                        }
                        return newProfile;
                    }
                }

                return data;
            } catch (error) {
                lastError = error;
                retries--;
                await new Promise(resolve => setTimeout(resolve, 1000));
            }
        }

        console.error('All profile fetch attempts failed:', lastError);
        return null;
    } catch (error) {
        console.error('Unexpected error in fetchUserProfile:', error);
        return null;
    }
};

export interface AuthResult {
    success: boolean;
    user?: User | null;
    session?: Session | null;
    error?: string;
}

const TIMEOUT_MS = 15000;

const withTimeout = <T>(promise: Promise<T>, ms: number = TIMEOUT_MS): Promise<T> => {
    const timeout = new Promise<T>((_, reject) =>
        setTimeout(() => reject(new Error('Request timed out')), ms)
    );
    return Promise.race([promise, timeout]);
};

export const authService = {
    /**
     * تسجيل مستخدم جديد
     */
    signUp: async (email: string, password: string, metadata?: { full_name?: string }): Promise<AuthResult> => {
        try {
            const { data, error } = await withTimeout(supabase.auth.signUp({
                email,
                password,
                options: {
                    data: metadata
                }
            })) as any;

            if (error) throw error;

            if (data.user) {
                // إنشاء كائن المستخدم للتطبيق
                const appUser: User = {
                    id: data.user.id,
                    email: data.user.email!,
                    name: metadata?.full_name || data.user.email!.split('@')[0],
                    role: 'owner', // الافتراضي للمالك الجديد
                    isActive: true,
                    created_at: data.user.created_at
                };

                let session: Session | null = null;
                if (data.session) {
                    session = {
                        access_token: data.session.access_token,
                        refresh_token: data.session.refresh_token,
                        expires_in: data.session.expires_in,
                        token_type: data.session.token_type,
                        user: appUser
                    };
                }

                return { success: true, user: appUser, session };
            }
            return { success: false, error: 'User creation failed' };
        } catch (err: any) {
            console.error('❌ SignUp exception:', err);
            return { success: false, error: err.message || 'SignUp timed out or failed' };
        }
    },

    /**
     * تسجيل الدخول
     */
    signIn: async (email: string, password: string): Promise<AuthResult> => {
        try {
            const { data, error } = await withTimeout(supabase.auth.signInWithPassword({
                email,
                password
            })) as any;

            if (error) throw error;

            if (data.user && data.session) {
                // جلب بيانات الملف الشخصي
                const { data: profile } = await withTimeout(supabase
                    .from('profiles')
                    .select('*')
                    .eq('id', data.user.id)
                    .maybeSingle()) as any;

                const appUser: User = {
                    id: data.user.id,
                    email: data.user.email!,
                    name: profile?.full_name || data.user.user_metadata?.full_name || '',
                    role: profile?.role || 'user',
                    isActive: true,
                    created_at: data.user.created_at
                };

                const session: Session = {
                    access_token: data.session.access_token,
                    refresh_token: data.session.refresh_token,
                    expires_in: data.session.expires_in,
                    token_type: data.session.token_type,
                    user: appUser
                };

                // إشعار التطبيق
                window.dispatchEvent(new CustomEvent('auth-state-change', { detail: { event: 'SIGNED_IN', session } }));

                return { success: true, user: appUser, session };
            }

            return { success: false, error: 'Login failed' };
        } catch (err: any) {
            console.error('❌ SignIn exception:', err);
            return { success: false, error: err.message || 'SignIn timed out or failed' };
        }
    },

    /**
     * تسجيل الخروج
     */
    signOut: async (): Promise<{ success: boolean; error?: string }> => {
        try {
            const { error } = await withTimeout(supabase.auth.signOut()) as any;
            if (error) return { success: false, error: error.message };

            window.dispatchEvent(new CustomEvent('auth-state-change', { detail: { event: 'SIGNED_OUT', session: null } }));
            return { success: true };
        } catch (err: any) {
            return { success: false, error: err.message || 'SignOut timed out' };
        }
    },

    /**
     * الحصول على الجلسة الحالية
     */
    getSession: async (): Promise<Session | null> => {
        try {
            const { data } = await withTimeout(supabase.auth.getSession()) as any;
            if (!data.session?.user) return null;

            const { data: profile } = await withTimeout(supabase
                .from('profiles')
                .select('*')
                .eq('id', data.session.user.id)
                .maybeSingle()) as any;

            const appUser: User = {
                id: data.session.user.id,
                email: data.session.user.email!,
                name: profile?.full_name || data.session.user.user_metadata?.full_name || '',
                role: profile?.role || 'user',
                isActive: true,
                created_at: data.session.user.created_at
            };

            return {
                access_token: data.session.access_token,
                refresh_token: data.session.refresh_token,
                expires_in: data.session.expires_in,
                token_type: data.session.token_type,
                user: appUser
            };
        } catch (err) {
            console.error('❌ getSession exception:', err);
            return null;
        }
    },

    /**
     * الحصول على المستخدم الحالي
     */
    getUser: async (): Promise<User | null> => {
        const session = await authService.getSession();
        return session ? session.user : null;
    },

    /**
     * الاستماع لتغييرات حالة المصادقة
     */
    onAuthStateChange: (callback: (event: string, session: Session | null) => void) => {
        const { data } = supabase.auth.onAuthStateChange(async (event: string, session: any) => {
            if (session?.user) {
                try {
                    // يمكننا تحسين هذا بجلب البروفايل مرة واحدة وحفظه في الحالة
                    const { data: profile } = await withTimeout(supabase
                        .from('profiles')
                        .select('*')
                        .eq('id', session.user.id)
                        .maybeSingle()) as any;

                    const appUser: User = {
                        id: session.user.id,
                        email: session.user.email!,
                        name: profile?.full_name || session.user.user_metadata?.full_name || '',
                        role: profile?.role || 'user',
                        isActive: true,
                        created_at: session.user.created_at
                    };

                    const appSession: Session = {
                        access_token: session.access_token,
                        refresh_token: session.refresh_token,
                        expires_in: session.expires_in,
                        token_type: session.token_type,
                        user: appUser
                    };
                    callback(event, appSession);
                } catch (e) {
                    console.error('Error in onAuthStateChange profile fetch', e);
                    // Fallback to basic user data if profile fetch fails
                    const appUser: User = {
                        id: session.user.id,
                        email: session.user.email!,
                        name: session.user.user_metadata?.full_name || '',
                        role: 'user',
                        isActive: true,
                        created_at: session.user.created_at
                    };
                    const appSession: Session = {
                        access_token: session.access_token,
                        refresh_token: session.refresh_token,
                        expires_in: session.expires_in,
                        token_type: session.token_type,
                        user: appUser
                    };
                    callback(event, appSession);
                }
            } else {
                callback(event, null);
            }
        });

        return {
            data: {
                subscription: {
                    unsubscribe: () => data.subscription.unsubscribe()
                }
            }
        };
    },

    /**
     * تحديث كلمة المرور
     */
    updatePassword: async (newPassword: string): Promise<{ success: boolean; error?: string }> => {
        try {
            const { error } = await withTimeout(supabase.auth.updateUser({ password: newPassword })) as any;
            if (error) return { success: false, error: error.message };
            return { success: true };
        } catch (err: any) {
            return { success: false, error: err.message || 'Update password timed out' };
        }
    },

    /**
     * إعادة تعيين كلمة المرور
     */
    resetPassword: async (email: string): Promise<{ success: boolean; error?: string }> => {
        try {
            const { error } = await withTimeout(supabase.auth.resetPasswordForEmail(email)) as any;
            if (error) return { success: false, error: error.message };
            return { success: true };
        } catch (err: any) {
            return { success: false, error: err.message || 'Reset password timed out' };
        }
    }
};

// Export individual functions for direct usage (User Request Compatibility)
export const getSession = authService.getSession;
export const signIn = authService.signIn;
export const updatePassword = authService.updatePassword;
export const resetPassword = authService.resetPassword;

export const setupAuthListener = (callback: (event: string, session: Session | null, profile: any | null) => void) => {
    console.log('👂 Setting up auth listener...');

    const { data: { subscription } } = supabase.auth.onAuthStateChange(
        async (event, session) => {
            console.log(`🔄 Auth state changed: ${event}`);

            try {
                if (session?.user) {
                    // fetch profile with timeout
                    const timeoutPromise = new Promise((_, reject) =>
                        setTimeout(() => reject(new Error('Profile fetch timed out')), 10000)
                    );

                    const profilePromise = supabase
                        .from('profiles')
                        .select('*')
                        .eq('id', session.user.id)
                        .maybeSingle();

                    const { data: profile, error: profileError } =
                        await Promise.race([profilePromise, timeoutPromise]) as any;

                    if (profileError && profileError.code !== 'PGRST116') {
                        console.error('Error fetching profile:', profileError);
                    }

                    callback(event, session as any, profile || null);
                } else {
                    callback(event, session as any, null);
                }
            } catch (error) {
                console.error('Error in onAuthStateChange:', error);
                // Continue without profile instead of crashing
                callback(event, session as any, null);
            }
        }
    );

    return subscription;
};

// Also attach to default object for backward compatibility
authService.onAuthStateChange = setupAuthListener as any;

export default authService;
