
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

async function diagnose() {
    console.log('--- Diagnosing Latest Purchase ---');

    // 1. Get Latest Purchase
    const { data: purchases, error } = await supabase
        .from('purchases')
        .select('*')
        .order('created_at', { ascending: false })
        .limit(1);

    if (error) {
        console.error('Error fetching purchase:', error.message);
        return;
    }

    if (!purchases || purchases.length === 0) {
        console.log('No purchases found in the database.');
        // Debug: Check if we are connected to the right project
        const { data: user } = await supabase.auth.getUser();
        console.log('Current User:', user.user?.id || 'Anonymous');
        console.log('Service Key Used:', !!process.env.SUPABASE_SERVICE_ROLE_KEY);
        return;
    }

    const purchase = purchases[0];

    console.log('Latest Purchase Header:');
    console.table([{
        id: purchase.id,
        bill_number: purchase.bill_number,
        status: purchase.status,
        grand_total: purchase.grand_total,
        created_at: purchase.created_at,
        created_by: purchase.created_by
    }]);

    // 2. Get Items
    const { data: items, error: itemsError } = await supabase
        .from('purchase_items')
        .select('*')
        .eq('purchase_id', purchase.id);

    if (itemsError) {
        console.error('Error fetching items:', itemsError.message);
    } else {
        console.log('\nPurchase Items:');
        console.table(items?.map(i => ({
            id: i.id,
            product_id: i.product_id,
            quantity: i.quantity,
            unit_price: i.unit_price,
            total: i.total
        })));

        if (!items || items.length === 0) {
            console.warn('⚠️ WARNING: No items found for this purchase!');
        } else {
            // Check Stock for first product
            const firstItem = items[0];
            if (firstItem.product_id) {
                console.log(`\nChecking Stock for Product ${firstItem.product_id}:`);
                const { data: stock } = await supabase
                    .from('product_stock')
                    .select('*')
                    .eq('product_id', firstItem.product_id);
                console.table(stock);
            }
        }
    }
}

diagnose();
