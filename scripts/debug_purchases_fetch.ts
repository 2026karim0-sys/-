
import { createClient } from '@supabase/supabase-js';
import dotenv from 'dotenv';
import path from 'path';
import fs from 'fs';

// Load env
const loadEnv = (file: string) => {
    const p = path.resolve(process.cwd(), file);
    if (fs.existsSync(p)) {
        const config = dotenv.parse(fs.readFileSync(p));
        for (const k in config) process.env[k] = config[k];
    }
};
loadEnv('.env');
loadEnv('.env.local');

const supabaseUrl = process.env.VITE_SUPABASE_URL;
const supabaseKey = process.env.VITE_SUPABASE_ANON_KEY;
const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY; // Use service key to bypass RLS for comparison

if (!supabaseUrl || !supabaseKey) {
    console.error('Missing env vars');
    process.exit(1);
}

// 1. Client as User (Simulate Frontend)
const supabase = createClient(supabaseUrl, supabaseKey);

// 2. Client as Admin (Truth)
const supabaseAdmin = createClient(supabaseUrl, serviceKey || supabaseKey);

async function debug() {
    console.log('--- DEBUG PURCHASES FETCH ---');

    // Login (if generic user exists, or just list generic)
    // We'll trust Anon Key has access if RLS is public or we need to login
    // Since we don't have user creds easily, we'll try fetching whatever is visible public or verify Admin view.

    // Get Company ID (assuming a hardcoded one or pick first)
    // Actually, let's just list ALL purchases via Admin first to see if data exists.

    console.log('1. Admin Fetch (Source of Truth):');
    const { data: adminPurchases, error: adminError } = await supabaseAdmin
        .from('purchases')
        .select(`
            id, 
            bill_number, 
            grand_total,
            items:purchase_items (
                id, product_name, quantity, total, unit_price
            )
        `)
        .limit(5);

    if (adminError) {
        console.error('Admin Fetch Error:', adminError);
    } else {
        console.log(`Found ${adminPurchases?.length} purchases in DB.`);
        if (adminPurchases && adminPurchases.length > 0) {
            console.log('Sample Purchase (Admin):', JSON.stringify(adminPurchases[0], null, 2));
        }
    }

    console.log('\n2. Checking RLS Visibility (Anon Fetch):');
    const { data: anonPurchases, error: anonError } = await supabase
        .from('purchases')
        .select(`
             id, 
             bill_number,
             grand_total,
             items:purchase_items (
                 id, quantity, total
             )
         `)
        .limit(5);

    if (anonError) {
        console.error('Anon Fetch Error (RLS likely blocking):', anonError);
    } else {
        console.log(`Visible to Frontend: ${anonPurchases?.length} purchases.`);
        if (anonPurchases && anonPurchases.length > 0) {
            console.log('Sample Purchase (Frontend):', JSON.stringify(anonPurchases[0], null, 2));

            // Compare items
            const adminItems = adminPurchases?.[0]?.items || [];
            const anonItems = anonPurchases?.[0]?.items || [];
            console.log(`Items Check - Admin: ${adminItems.length}, Frontend: ${anonItems.length}`);

            if (adminItems.length > 0 && anonItems.length === 0) {
                console.error('🚨 CRITICAL: Items exist in DB but hidden from Frontend! RLS Issue on purchase_items.');
            } else if (adminItems.length === 0) {
                console.warn('⚠️ No items found in DB for this purchase. Insertion failed or empty.');
            } else {
                console.log('✅ Items visibility seems inconsistent or correct?');
            }
        }
    }
}

debug();
