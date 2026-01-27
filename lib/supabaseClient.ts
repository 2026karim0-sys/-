/**
 * Supabase Client Configuration
 * 
 * يدعم التبديل الذكي بين:
 * 1. Real Supabase (عند توفر المفاتيح)
 * 2. Mock Client (للتطوير المحلي بدون اتصال)
 */

import { createClient } from '@supabase/supabase-js';
import { DatabaseService } from '../services/databaseService';
import { Database } from '../types/supabase-database';

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL || process.env.NEXT_PUBLIC_SUPABASE_URL || 'https://luizghestiyyfqdznawn.supabase.co';
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY || process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY || 'your-anon-key';

// التحقق من المتغيرات البيئية
if (!supabaseUrl || !supabaseAnonKey || supabaseAnonKey === 'your-anon-key') {
    console.warn('⚠️ Supabase environment variables might be missing or default!');
}

// Helper to generate UUIDs
export const generateUUID = () => crypto.randomUUID();

export const getCurrentTimestamp = () => new Date().toISOString();

// Legacy export required by databaseService.ts
// We default to 'supabase' as the user wants to enforce backend usage
export const currentStorageMode = 'supabase';

export const supabase = createClient<Database>(supabaseUrl, supabaseAnonKey, {
    auth: {
        autoRefreshToken: true,
        persistSession: true,
        detectSessionInUrl: false, // User requested change to false
        storage: typeof window !== 'undefined' ? localStorage : undefined,
        flowType: 'pkce',
        debug: process.env.NODE_ENV === 'development',
    },
    global: {
        headers: {
            'x-application-name': 'erp-system',
            'x-client-info': 'react/nextjs',
        },
    },
    db: {
        schema: 'public',
    },
    realtime: {
        params: {
            eventsPerSecond: 2, // User requested throttling
        },
    },
});

// End of file

