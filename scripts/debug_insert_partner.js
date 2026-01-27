
import { createClient } from '@supabase/supabase-js';

const supabaseUrl = process.env.VITE_SUPABASE_URL;
const supabaseKey = process.env.VITE_SUPABASE_ANON_KEY;

if (!supabaseUrl || !supabaseKey) {
    console.error('❌ Missing credentials');
    process.exit(1);
}

const supabase = createClient(supabaseUrl, supabaseKey);

async function debugPartnerInsert() {
    console.log('🔍 Debugging Partner Insert...');

    // 1. Get Current User (Simulated if running locally, might need manual token if RLS blocks anon)
    // IMPORTANT: Scripts running with ANON key act as "Anonymous" unless we sign in.
    // RLS usually blocks Anonymous. 
    // We will try to read profiles to see if we can "see" anyone or if we are blocked.

    // Attempt to sign in with a test user if possible, or check if we have a session.
    // Since we can't easily sign in via script without password, we will try to INSERT as ANON 
    // and see if we get a specific RLS error or 401. 
    // Many RLS policies are: "auth.uid() = ..." -> fails for anon.

    // BUT the user says "Success" in UI. The UI is signed in.
    // So this script might fail where the UI succeeds if we don't have a token.
    // However, if the UI gets "Success", it means the backend accepted it.

    // Let's try to just read public.partners to see if ANY exist.
    const { data: allPartners, error: readError } = await supabase
        .from('partners')
        .select('id, name, company_id')
        .limit(5);

    if (readError) {
        console.error('❌ Read Error (Likely RLS blocking Anon):', readError);
        console.log('ℹ️ NOTE: This script is running as Anonymous. If RLS is on, this error is expected.');
    } else {
        console.log('✅ Read Success (Rows):', allPartners.length);
        if (allPartners.length > 0) {
            console.log('Sample:', allPartners[0]);
        }
    }

    // 2. Check if table constraints are blocking us (e.g. valid company_id)
    // We can't insert without a valid company_id if FK exists.

    console.log('\n--- Checking Table Integrity ---');
    // Try to get one company ID to use
    const { data: companies } = await supabase.from('companies').select('id').limit(1);
    if (!companies || companies.length === 0) {
        console.log('❌ No companies found (or blocked by RLS). Cannot proceed with test insert.');
        return;
    }

    const testCompanyId = companies[0].id;
    console.log('🏢 Using Test Company ID:', testCompanyId);

    const testPartner = {
        company_id: testCompanyId,
        name: 'Debug Partner Script ' + Date.now(),
        type: 'customer',
        is_active: true
    };

    console.log('🚀 Attempting Insert...');
    const { data: inserted, error: insertError } = await supabase
        .from('partners')
        .insert(testPartner)
        .select()
        .single();

    if (insertError) {
        console.error('❌ Insert Error:', insertError);
        if (insertError.code === '42501') console.log('   -> Permission Denied (RLS)');
        if (insertError.code === '23503') console.log('   -> Foreign Key Violation (Bad Company ID?)');
    } else {
        console.log('✅ Insert Successful:', inserted.id, inserted.name);

        // 3. Immediate Readback check
        console.log('🔍 Verifying visibility...');
        const { data: readBack } = await supabase
            .from('partners')
            .select('*')
            .eq('id', inserted.id)
            .single();

        if (readBack) {
            console.log('✅ Verified Visible:', readBack.name);
        } else {
            console.error('❌ Inserted but NOT Visible (Ghost Write / RLS Issue)');
        }
    }
}

debugPartnerInsert();
