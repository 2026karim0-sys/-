
import { createClient } from '@supabase/supabase-js';
import * as dotenv from 'dotenv';
import * as fs from 'fs';
import * as path from 'path';

// Load env
const envLocalPath = path.resolve(process.cwd(), '.env.local');
const envPath = path.resolve(process.cwd(), '.env');

if (fs.existsSync(envLocalPath)) {
    console.log('Loading .env.local');
    dotenv.config({ path: envLocalPath });
} else {
    console.log('Loading .env');
    dotenv.config({ path: envPath });
}

const supabaseUrl = process.env.VITE_SUPABASE_URL || process.env.NEXT_PUBLIC_SUPABASE_URL;
const supabaseKey = process.env.SUPABASE_SERVICE_ROLE_KEY || process.env.VITE_SUPABASE_SERVICE_ROLE_KEY || process.env.VITE_SUPABASE_ANON_KEY || process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;

if (!supabaseUrl || !supabaseKey) {
    console.error('Missing Supabase env vars');
    process.exit(1);
}

const supabase = createClient(supabaseUrl, supabaseKey);

async function checkPartners() {
    console.log('--- Checking Partners Table ---');

    // 1. Count All Partners
    const { count, error: countError } = await supabase
        .from('partners')
        .select('*', { count: 'exact', head: true });

    if (countError) console.error('Error counting partners:', countError.message);
    else console.log(`Total Partners in DB: ${count}`);

    // 2. List First 10 Partners
    const { data: partners, error } = await supabase
        .from('partners')
        .select('id, name, type, is_active')
        .limit(10);

    if (error) {
        console.error('Error fetching partners:', error.message);
    } else {
        console.log('First 10 Partners:');
        console.table(partners);

        const suppliers = partners?.filter(p => p.type === 'supplier' || p.type === 'both');
        console.log(`\nFound ${suppliers?.length} suppliers in sample.`);
    }

    console.log('\n--- Checking Companies Table ---');
    const { count: companyCount, error: companyError } = await supabase
        .from('companies')
        .select('*', { count: 'exact', head: true });

    if (companyError) console.error('Error counting companies:', companyError.message);
    else console.log(`Total Companies in DB: ${companyCount}`);

    const { data: companies } = await supabase.from('companies').select('id, name').limit(5);
    console.table(companies);
}

checkPartners();
