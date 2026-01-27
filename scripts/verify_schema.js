
import { createClient } from '@supabase/supabase-js';

const supabaseUrl = process.env.VITE_SUPABASE_URL;
const supabaseKey = process.env.VITE_SUPABASE_ANON_KEY;

if (!supabaseUrl || !supabaseKey) {
    console.error('❌ Missing Supabase credentials. Make sure to run with --env-file=.env.local');
    console.error('URL:', supabaseUrl);
    // Don't log key for security
    process.exit(1);
}

const supabase = createClient(supabaseUrl, supabaseKey);

async function checkTable(tableName) {
    console.log(`🔍 Checking table: ${tableName}...`);
    // Try to select 1 record
    const { error } = await supabase.from(tableName).select('id').limit(1);

    if (error) {
        if (error.code === '42P01') { // undefined_table
            console.error(`❌ Table '${tableName}' DOES NOT exist.`);
            return false;
        }
        // Permission denied (42501) means table likely exists but we can't read it (RLS)
        // usage (PGRST106) etc.
        if (error.code === '42501') {
            console.log(`✅ Table '${tableName}' exists (Access Restricted by RLS).`);
            return true;
        }
        console.warn(`⚠️ Error checking '${tableName}': ${error.message} (${error.code})`);
        // If error is NOT undefined_table, the table probably exists
        return true;
    }
    console.log(`✅ Table '${tableName}' exists.`);
    return true;
}

async function verify() {
    console.log('🚀 Starting Schema Verification...');
    console.log(`Target: ${supabaseUrl}`);

    const tables = ['partners', 'sales', 'purchases', 'vouchers', 'quotations', 'products'];
    let allExist = true;

    for (const table of tables) {
        const exists = await checkTable(table);
        if (!exists) allExist = false;
    }

    if (allExist) {
        console.log('\n✅✅ ALL REQUIRED TABLES EXIST ✅✅');
        console.log('You are ready to proceed with frontend integration.');
    } else {
        console.log('\n❌❌ SOME TABLES ARE MISSING ❌❌');
        console.log('Please execute "03_sales_purchases_schema.sql" in your Supabase SQL Editor.');
    }
}

verify();
