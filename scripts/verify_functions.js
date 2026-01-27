
import { createClient } from '@supabase/supabase-js';

const supabaseUrl = process.env.VITE_SUPABASE_URL;
const supabaseKey = process.env.VITE_SUPABASE_ANON_KEY;

if (!supabaseUrl || !supabaseKey) {
    console.error('❌ Missing Supabase credentials.');
    process.exit(1);
}

const supabase = createClient(supabaseUrl, supabaseKey);

async function checkRpc(rpcName) {
    console.log(`🔍 Checking RPC: ${rpcName}...`);
    // Try to call the RPC with invalid args just to see if it exists (error code will differ)
    // 42883 = undefined_function
    const { error } = await supabase.rpc(rpcName, {});

    if (error && error.code === '42883') {
        console.error(`❌ Function '${rpcName}' DOES NOT exist.`);
        return false;
    }
    console.log(`✅ Function '${rpcName}' likely exists (or different error: ${error?.message}).`);
    return true;
}

async function checkView(viewName) {
    console.log(`🔍 Checking View: ${viewName}...`);
    const { error } = await supabase.from(viewName).select('*').limit(1);

    if (error && error.code === '42P01') {
        console.error(`❌ View '${viewName}' DOES NOT exist.`);
        return false;
    }
    console.log(`✅ View '${viewName}' exists.`);
    return true;
}

async function verify() {
    console.log('🚀 Starting Logic Verification...');

    await checkView('inventory_view');
    await checkRpc('create_sale_transaction');
}

verify();
