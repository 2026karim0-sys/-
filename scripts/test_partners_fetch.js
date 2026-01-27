
import { createClient } from '@supabase/supabase-js';

const supabaseUrl = process.env.VITE_SUPABASE_URL;
const supabaseKey = process.env.VITE_SUPABASE_ANON_KEY;

if (!supabaseUrl || !supabaseKey) {
    console.error('❌ Missing credentials');
    process.exit(1);
}

const supabase = createClient(supabaseUrl, supabaseKey);

async function testPartnersFetch() {
    console.log('Testing Partners Fetch...');

    // We need to sign in first to pass RLS, or we can just try to fetch and see if we get 400 (Bad Request) or 200 (OK but empty)
    // If we are Anon, RLS should return empty array (if Using policy is not met) OR error if no policy allows anon.
    // The policy checks auth.uid(), so anon should return empty array (or 401 if table restricted).

    const { data, error, status, statusText } = await supabase
        .from('partners')
        .select('*')
        .limit(5);

    console.log(`Status: ${status} ${statusText}`);

    if (error) {
        console.error('❌ Error fetching partners:', error);
    } else {
        console.log('✅ Fetch successful (Data length):', data.length);
    }
}

testPartnersFetch();
