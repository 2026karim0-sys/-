
import { createClient } from '@supabase/supabase-js';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// Helper to parse .env file manually since we don't have dotenv installed
function parseEnv(filePath) {
    if (!fs.existsSync(filePath)) return {};
    const content = fs.readFileSync(filePath, 'utf-8');
    const env = {};
    content.split('\n').forEach(line => {
        const match = line.match(/^([^=]+)=(.*)$/);
        if (match) {
            const key = match[1].trim();
            let value = match[2].trim();
            // Remove quotes if present
            if ((value.startsWith('"') && value.endsWith('"')) || (value.startsWith("'") && value.endsWith("'"))) {
                value = value.slice(1, -1);
            }
            env[key] = value;
        }
    });
    return env;
}

const envPath = path.resolve(__dirname, '../.env.local');
const envConfig = parseEnv(envPath);

const supabaseUrl = envConfig.VITE_SUPABASE_URL;
const supabaseKey = envConfig.VITE_SUPABASE_ANON_KEY;

console.log('----------------------------------------');
console.log('🔍 وتشخيص اتصال Supabase');
console.log('----------------------------------------');
console.log(`📡 URL: ${supabaseUrl}`);
console.log(`🔑 Key Present: ${!!supabaseKey}`);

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
            const controller = new AbortController();
            const timeoutId = setTimeout(() => controller.abort(), 5000); // 5s timeout

            const res = await fetch(`${supabaseUrl}/auth/v1/health`, {
                method: 'GET',
                signal: controller.signal
            });
            clearTimeout(timeoutId);
            console.log(`   ✅ Fetch Status: ${res.status} ${res.statusText}`);
        } catch (fetchErr) {
            console.error('   ❌ فشل اختبار Fetch المباشر:');
            console.error('      ' + fetchErr.message);
            if (fetchErr.cause) console.error('      السبب:', fetchErr.cause);
        }

        // 2. Check Supabase Client query
        console.log('   2. اختبار عميل Supabase...');

        // We accept error code 'PGRST301' (JWT expired/invalid) or similar as success of CONNECTION
        // Connection failure usually throws a fetch error
        const { data, error } = await supabase.from('profiles').select('count').limit(1);

        const endTime = Date.now();
        console.log(`⏱️ الزمن المستغرق: ${endTime - startTime}ms`);

        if (error) {
            console.log('   ⚠️ استجابة العميل (قد يكون خطأ صلاحيات وهو طبيعي):');
            console.log(`      Code: ${error.code}`);
            console.log(`      Message: ${error.message}`);

            if (error.message && (error.message.includes('fetch') || error.message.includes('network') || error.message.includes('AboutController'))) {
                console.error('   ❌ النتيجة: يبدو أن هناك مشكلة في الشبكة.');
            } else {
                console.log('   ✅ النتيجة: الاتصال بالخادم نجح (وصل رد من Supabase)!');
            }
        } else {
            console.log('   ✅ النتيجة: الاتصال نجح وتم جلب البيانات!');
        }

    } catch (err) {
        console.error('❌ خطأ غير متوقع:', err);
    }
    console.log('----------------------------------------');
}

testConnection();
