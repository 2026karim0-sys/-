
import { createClient } from '@supabase/supabase-js';
import * as dotenv from 'dotenv';
dotenv.config();

const supabaseUrl = process.env.VITE_SUPABASE_URL || process.env.NEXT_PUBLIC_SUPABASE_URL;
const supabaseKey = process.env.VITE_SUPABASE_ANON_KEY || process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;

if (!supabaseUrl || !supabaseKey) {
    console.error('❌ Missing Supabase URL or Key. Please check your .env file or environment variables.');
    process.exit(1);
}

const supabase = createClient(supabaseUrl, supabaseKey);

async function verifyPartners() {
    console.log('🔍 Verifying partners table schema and RLS...');

    // 1. Try to fetch one partner
    console.log('👉 Attempting to fetch a supplier...');
    const { data: fetchOne, error: fetchError } = await supabase
        .from('partners')
        .select('*')
        .limit(1);

    if (fetchError) {
        console.error('❌ Error fetching partners:', fetchError);
        console.error('   Hint: This usually indicates an RLS policy violation or missing column.');
    } else {
        console.log('✅ Fetch successful. Rows found:', fetchOne.length);
    }

    // 2. Try to insert a dummy partner (if login is simulated, which is hard here without user credentials)
    // We will skip insert for now unless we have a service_role key, because Anon cannot insert usually without auth.

    // 3. Check for specific columns if possible (by selecting them)
    console.log('👉 Checking for new columns (name_ar, tax_number, country, payment_terms)...');
    const { error: colError } = await supabase
        .from('partners')
        .select('name_ar, tax_number, country, payment_terms')
        .limit(1);

    if (colError) {
        console.error('❌ Error selecting specific columns:', colError);
        console.error('   Hint: Use the Provided SQL script to add these columns.');
    } else {
        console.log('✅ Columns exist and are accessible.');
    }
}

verifyPartners();
