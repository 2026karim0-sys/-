
import { createClient } from '@supabase/supabase-js';
import * as dotenv from 'dotenv';
import * as fs from 'fs';
import * as path from 'path';

// Load env
const envLocalPath = path.resolve(process.cwd(), '.env.local');
const envPath = path.resolve(process.cwd(), '.env');

if (fs.existsSync(envLocalPath)) {
    dotenv.config({ path: envLocalPath });
} else {
    dotenv.config({ path: envPath });
}

const supabaseUrl = process.env.VITE_SUPABASE_URL || process.env.NEXT_PUBLIC_SUPABASE_URL;
const supabaseKey = process.env.SUPABASE_SERVICE_ROLE_KEY || process.env.VITE_SUPABASE_SERVICE_ROLE_KEY || process.env.VITE_SUPABASE_ANON_KEY || process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;

if (!supabaseUrl || !supabaseKey) {
    console.error('Missing Supabase env vars');
    process.exit(1);
}

const supabase = createClient(supabaseUrl, supabaseKey);

async function checkColumns() {
    console.log('--- Checking Columns in PURCHASES table ---');

    // Attempt information schema (might fail)
    const { data, error } = await supabase
        .from('information_schema.columns')
        .select('column_name')
        .eq('table_name', 'purchases');

    if (error) {
        console.warn('Info schema failed:', error.message);
        // 2. Fallback Probe
        console.log('Probing for purchase_id column...');
        const { error: probeError } = await supabase
            .from('purchases')
            .select('purchase_id')
            .limit(1);

        if (probeError) {
            console.log('Probe Result: Column purchase_id likely DOES NOT exist (Error: ' + probeError.message + ')');
        } else {
            console.log('🚨 WARNING: Probe Result: Column purchase_id EXISTS in purchases table!');
        }
    } else {
        console.table(data);
        const hasBadCol = data.find(c => c.column_name === 'purchase_id');
        if (hasBadCol) {
            console.log('🚨 WARNING: Found "purchase_id" column in "purchases" table! This causes the ambiguity.');
        } else {
            console.log('✅ No "purchase_id" column found in "purchases".');
        }
    }
}

checkColumns();
