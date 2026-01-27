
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

async function checkSchema() {
    console.log('Checking schema...');

    // 1. Probe 'purchases.description'
    console.log('Probe 1: purchases.description...');
    const { error: probe1 } = await supabase
        .from('purchases')
        .select('description')
        .limit(1);

    if (probe1) {
        console.log('Result 1 (purchases.description):', probe1.message);
    } else {
        console.log('Result 1 (purchases.description): exists');
    }

    // 2. Probe 'journal_entries.description'
    console.log('Probe 2: journal_entries.description...');
    const { error: probe2 } = await supabase
        .from('journal_entries')
        .select('description')
        .limit(1);

    if (probe2) {
        console.log('Result 2 (journal_entries.description):', probe2.message);
    } else {
        console.log('Result 2 (journal_entries.description): exists');
    }

    // 3. Probe 'journal_entry_lines.description'
    console.log('Probe 3: journal_entry_lines.description...');
    const { error: probe3 } = await supabase
        .from('journal_entry_lines')
        .select('description')
        .limit(1);

    if (probe3) {
        console.log('Result 3 (journal_entry_lines.description):', probe3.message);
    } else {
        console.log('Result 3 (journal_entry_lines.description): exists');
    }

    // 4. Probe 'purchase_items.description'
    console.log('Probe 4: purchase_items.description...');
    const { error: probe4 } = await supabase
        .from('purchase_items')
        .select('description')
        .limit(1);

    if (probe4) {
        console.log('Result 4 (purchase_items.description):', probe4.message);
    } else {
        console.log('Result 4 (purchase_items.description): exists');
    }

    // 5. Probe 'purchases.discount' (checking for typo vs discount_total)
    console.log('Probe 5: purchases.discount...');
    const { error: probe5 } = await supabase
        .from('purchases')
        .select('discount')
        .limit(1);

    if (probe5) {
        console.log('Result 5 (purchases.discount):', probe5.message);
    } else {
        console.log('Result 5 (purchases.discount): exists');
    }

    // 6. Probe 'purchase_items.discount' (checking for typo vs discount_amount)
    console.log('Probe 6: purchase_items.discount...');
    const { error: probe6 } = await supabase
        .from('purchase_items')
        .select('discount')
        .limit(1);

    if (probe6) {
        console.log('Result 6 (purchase_items.discount):', probe6.message);
    } else {
        console.log('Result 6 (purchase_items.discount): exists');
    }
}

checkSchema();
