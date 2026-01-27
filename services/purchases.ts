import { supabase } from '../supabaseClient';
import { Purchase, Payment } from '../types/purchases';

/**
 * Purchases Service
 * Encapsulates all backend RPC calls for the Purchases Module.
 */
export const PurchasesService = {

    /**
     * Post a purchase invoice (Stock + Accounting)
     */
    async postPurchase(purchaseId: string) {
        const { data, error } = await supabase
            .rpc('rpc_post_purchase', { purchase_id: purchaseId });

        if (error) throw error;
        return data;
    },

    /**
     * Unpost a purchase invoice (Reverse Stock + Accounting)
     */
    async unpostPurchase(purchaseId: string) {
        const { data, error } = await supabase
            .rpc('rpc_unpost_purchase', { purchase_id: purchaseId });

        if (error) throw error;
        return data;
    },

    /**
     * Add a payment to a posted purchase
     */
    async addPayment(purchaseId: string, amount: number, method: string) {
        const { data, error } = await supabase
            .rpc('rpc_add_payment', {
                purchase_id: purchaseId,
                amount: amount,
                method: method
            });

        if (error) throw error;
        return data;
    },

    /**
     * Fetch a single purchase with its items and payments
     * (If you decide to use the RPC for fetching details too)
     */
    async getPurchaseDetails(purchaseId: string) {
        // Option 1: Direct Table Query (Standard)
        const { data: purchase, error: pError } = await supabase
            .from('purchases')
            .select(`
            *,
            supplier:partners(id, name),
            warehouse:warehouses(id, name),
            items:purchase_items(*),
            payments(*)
        `)
            .eq('id', purchaseId)
            .single();

        if (pError) throw pError;
        return purchase;
    }
};
