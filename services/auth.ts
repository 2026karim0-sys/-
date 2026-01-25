/**
 * Auth Service - خدمة المصادقة
 * بسيطة ومباشرة - Supabase فقط
 */

import { supabase } from '../lib/supabase';
import type { User, Session } from '@supabase/supabase-js';

export interface AuthResult {
    success: boolean;
    user?: User | null;
    session?: Session | null;
    error?: string;
}

export const authService = {
    /**
     * تسجيل مستخدم جديد
     */
    signUp: async (email: string, password: string, metadata?: { full_name?: string }): Promise<AuthResult> => {
        try {
            const { data, error } = await supabase.auth.signUp({
                email,
                password,
                options: {
                    data: metadata
                }
            });

            if (error) {
                console.error('❌ SignUp error:', error.message);
                return { success: false, error: error.message };
            }

            console.log('✅ SignUp successful:', data.user?.email);
            return { success: true, user: data.user, session: data.session };
        } catch (err: any) {
            console.error('❌ SignUp exception:', err);
            return { success: false, error: err.message };
        }
    },

    /**
     * تسجيل الدخول
     */
    signIn: async (email: string, password: string): Promise<AuthResult> => {
        try {
            const { data, error } = await supabase.auth.signInWithPassword({
                email,
                password
            });

            if (error) {
                console.error('❌ SignIn error:', error.message);
                return { success: false, error: error.message };
            }

            console.log('✅ SignIn successful:', data.user?.email);
            return { success: true, user: data.user, session: data.session };
        } catch (err: any) {
            console.error('❌ SignIn exception:', err);
            return { success: false, error: err.message };
        }
    },

    /**
     * تسجيل الخروج
     */
    signOut: async (): Promise<{ success: boolean; error?: string }> => {
        try {
            const { error } = await supabase.auth.signOut();

            if (error) {
                console.error('❌ SignOut error:', error.message);
                return { success: false, error: error.message };
            }

            console.log('✅ SignOut successful');
            return { success: true };
        } catch (err: any) {
            console.error('❌ SignOut exception:', err);
            return { success: false, error: err.message };
        }
    },

    /**
     * الحصول على الجلسة الحالية
     */
    getSession: async (): Promise<Session | null> => {
        const { data: { session } } = await supabase.auth.getSession();
        return session;
    },

    /**
     * الحصول على المستخدم الحالي
     */
    getUser: async (): Promise<User | null> => {
        const { data: { user } } = await supabase.auth.getUser();
        return user;
    },

    /**
     * الاستماع لتغييرات حالة المصادقة
     */
    onAuthStateChange: (callback: (event: string, session: Session | null) => void) => {
        return supabase.auth.onAuthStateChange((event, session) => {
            console.log('🔄 Auth state changed:', event);
            callback(event, session);
        });
    },

    /**
     * إعادة تعيين كلمة المرور
     */
    resetPassword: async (email: string): Promise<{ success: boolean; error?: string }> => {
        try {
            const { error } = await supabase.auth.resetPasswordForEmail(email);

            if (error) {
                return { success: false, error: error.message };
            }

            return { success: true };
        } catch (err: any) {
            return { success: false, error: err.message };
        }
    },

    /**
     * تحديث كلمة المرور
     */
    updatePassword: async (newPassword: string): Promise<{ success: boolean; error?: string }> => {
        try {
            const { error } = await supabase.auth.updateUser({ password: newPassword });

            if (error) {
                return { success: false, error: error.message };
            }

            return { success: true };
        } catch (err: any) {
            return { success: false, error: err.message };
        }
    }
};

export default authService;
