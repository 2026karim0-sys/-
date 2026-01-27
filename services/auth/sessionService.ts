/**
 * Session Service - خدمة الجلسة
 * واجهة للتوافق مع الكود القديم الذي يعتمد على sessionService
 * يعتمد الآن على authService المركزي
 */

import { authService, Session } from './authService';
import { User } from '../../types';

/**
 * الحصول على المستخدم الحالي
 */
export const getCurrentUser = async (): Promise<User | null> => {
    return authService.getUser();
};

/**
 * الحصول على الجلسة الحالية
 */
export const getSession = async (): Promise<Session | null> => {
    return authService.getSession();
};

export const sessionService = {
    getCurrentUser,
    getSession
};
