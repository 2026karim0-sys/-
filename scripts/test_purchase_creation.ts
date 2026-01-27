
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

const supabaseUrl = process.env.VITE_SUPABASE_URL!;
const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY!;
const admin = createClient(supabaseUrl, serviceKey);

async function test() {
    console.log('--- TEST PURCHASE CREATION ---');

    // 1. Get a Company ID
    const { data: companies } = await admin.from('companies').select('id').limit(1);
    const companyId = companies?.[0]?.id;
    if (!companyId) {
        console.error('❌ No companies found. Cannot test.');
        return;
    }
    console.log('Target Company:', companyId);

    // 2. Insert Test Product
    const productId = 'aaa-test-product-' + Date.now();
    // Check if products table exists/structure
    // We'll just try to fetch one first
    const { data: products } = await admin.from('products').select('id').limit(1);
    let targetProductId = products?.[0]?.id;

    if (!targetProductId) {
        // Try insert
        const { data: newProd, error: prodError } = await admin.from('products').insert({
            company_id: companyId,
            name: 'Test Product',
            cost_price: 10,
            sales_price: 20
        }).select().single();

        if (prodError || !newProd) {
            console.error('❌ Failed to get/create product:', prodError);
            return;
        }
        targetProductId = newProd.id;
    }
    console.log('Target Product:', targetProductId);

    // 3. Attempt Header Insert
    console.log('Attempting Header Insert...');
    const billNum = `TEST-${Date.now()}`;
    const { data: purchase, error: pError } = await admin.from('purchases').insert({
        company_id: companyId,
        bill_number: billNum,
        date: new Date().toISOString(),
        status: 'draft',
        grand_total: 100
    }).select().single();

    if (pError) {
        console.error('❌ Header Insert Failed:', JSON.stringify(pError, null, 2));
        return;
    }
    console.log('✅ Header Inserted:', purchase.id);

    // 4. Attempt Item Insert
    console.log('Attempting Item Insert...');
    const { data: item, error: iError } = await admin.from('purchase_items').insert({
        company_id: companyId,
        purchase_id: purchase.id,
        product_id: targetProductId,
        quantity: 5,
        unit_price: 20,
        total: 100
    }).select().single();

    if (iError) {
        console.error('❌ Item Insert Failed:', JSON.stringify(iError, null, 2));
        // Cleanup
        await admin.from('purchases').delete().eq('id', purchase.id);
        console.log('🧹 Cleaned up header.');
    } else {
        console.log('✅ Item Inserted:', item.id);

        // 5. Verify Totals Trigger
        // Re-fetch header to see if grand_total is maintained or updated (trigger check)
        const { data: refreshed } = await admin.from('purchases').select('grand_total').eq('id', purchase.id).single();
        console.log('Refreshed Grand Total:', refreshed?.grand_total);
        if (refreshed?.grand_total === 0 || refreshed?.grand_total === null) {
            console.error('❌ Trigger reset total to 0! Function logic is flawed.');
        } else if (refreshed?.grand_total === 100) {
            console.log('✅ Trigger verified (or did not overwrite).');
        }

        // Cleanup test data
        await admin.from('purchase_items').delete().eq('id', item.id);
        await admin.from('purchases').delete().eq('id', purchase.id);
        console.log('🧹 Test Cleaned up.');
    }
}

test();
