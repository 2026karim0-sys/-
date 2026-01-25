/**
 * Supabase Client (Backward Compatibility)
 * 
 * هذا الملف موجود للتوافق مع الكود القديم.
 * الملف الرئيسي هو: lib/supabase.ts
 */

// Re-export everything from the new clean client
export { supabase, getCurrentUserId, isAuthenticated } from './supabase';

// For backward compatibility with old code that checks this
export const isSupabaseConfigured = true;

// Helper constants for compatibility
export const currentStorageMode = 'supabase';

// Helper functions for compatibility (used by many services)
export const generateUUID = (): string => {
    return crypto.randomUUID ? crypto.randomUUID() : `${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
};

export const getCurrentTimestamp = (): string => {
    return new Date().toISOString();
};
