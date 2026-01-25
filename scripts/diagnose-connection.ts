
import { createClient } from '@supabase/supabase-js';
import * as dotenv from 'dotenv';
import * as fs from 'fs';
import * as path from 'path';

// Load env from .env.local
const envPath = path.resolve(__dirname, '../.env.local');
const envConfig = dotenv.parse(fs.readFileSync(envPath));

const supabaseUrl = envConfig.VITE_SUPABASE_URL;
const supabaseKey = envConfig.VITE_SUPABASE_ANON_KEY;

console.log('----------------------------------------');
console.log('🔍 وتشخيص اتصال Supabase');
console.log('----------------------------------------');
console.log(`📡 URL: ${supabaseUrl}`);
console.log(`🔑 Key Length: ${supabaseKey?.length || 0}`);

if (!supabaseUrl || !supabaseKey) {
    console.error('❌ خطأ: بيانات الاتصال غير موجودة في .env.local');
    process.exit(1);
}

const supabase = createClient(supabaseUrl, supabaseKey, {
    auth: {
        persistSession: false,
        autoRefreshToken: false,
        detectSessionInUrl: false
    }
});

async function testConnection() {
    console.log('⏳ جاري اختبار الاتصال...');
    const startTime = Date.now();

    try {
        // 1. Check basic health/connectivity via a simple fetch (native fetch)
        console.log('   1. اختبار الوصول المباشر (Fetch)...');
        try {
            const res = await fetch(`${supabaseUrl}/auth/v1/health`, { method: 'GET' });
            console.log(`   ✅ Fetch Status: ${res.status} ${res.statusText}`);
        } catch (fetchErr) {
            console.error('   ❌ فشل اختبار Fetch المباشر:', fetchErr.message);
            if (fetchErr.cause) console.error('      السبب:', fetchErr.cause);
        }

        // 2. Check Supabase Client query
        console.log('   2. اختبار عميل Supabase (Selecting from auth.users)...');
        // We can't select from auth.users easily without service role, but we can call a public RPC or just check health
        // Trying a public table select (assuming no RLS blocks reading empty or we handle error)
        // Or simpler: check session (should be null)

        const { data, error } = await supabase.from('profiles').select('count').limit(1);

        const endTime = Date.now();
        console.log(`⏱️ الزمن المستغرق: ${endTime - startTime}ms`);

        if (error) {
            console.log('   ⚠️ استجابة العميل (متوقع خطأ صلاحيات للحساب المجهول):');
            console.log(`      Code: ${error.code}`);
            console.log(`      Message: ${error.message}`);

            // Connection is successful if we get a Supabase error (like permission denied), 
            // failure is if we get a Network Error.
            if (error.message && (error.message.includes('fetch') || error.message.includes('network'))) {
                console.error('   ❌ يبدو أن هناك مشكلة في الشبكة نفسها.');
            } else {
                console.log('   ✅ الاتصال بالخادم نجح (وصلنا رد من Supabase)!');
            }
        } else {
            console.log('   ✅ الاتصال نجح وتم جلب البيانات!');
        }

    } catch (err) {
        console.error('❌ خطأ غير متوقع:', err);
    }
    console.log('----------------------------------------');
}

testConnection();
