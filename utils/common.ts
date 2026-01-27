/**
 * Common Utilities - دوال مساعدة عامة
 */

/**
 * توليد معرف فريد UUID
 * يستخدم crypto API إذا كان متاحاً أو fallback
 */
export const generateUUID = (): string => {
    return crypto.randomUUID ? crypto.randomUUID() : `${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
};

/**
 * الحصول على الطابع الزمني الحالي بتنسيق ISO
 */
export const getCurrentTimestamp = (): string => {
    return new Date().toISOString();
};
