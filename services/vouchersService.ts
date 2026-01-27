/**
 * Vouchers Service - خدمة السندات
 * CRUD للسندات (قبض ودفع) مع Supabase
 */

import { supabase } from '../lib/supabaseClient';
import type { Voucher } from '../types/supabase-helpers';

const activeStatus = (s: string) => ['posted', 'completed', 'approved'].includes(s);

// Alias for clarity if needed, though 'type' is strict 'receipt' | 'payment'
export type VoucherType = 'receipt' | 'payment';

// Type helper for creation (exclude auto tokens)
type VoucherInsert = Omit<Voucher, 'id' | 'created_at' | 'updated_at'>;

export const vouchersService = {
    /**
     * جلب جميع السندات
     */
    async getAll(companyId: string, type?: VoucherType): Promise<any[]> {
        try {
            // Try view first, fallback to direct table query
            let query = (supabase as any)
                .from('view_vouchers_detailed')
                .select('*')
                .eq('company_id', companyId)
                .order('date', { ascending: false });

            if (type) query = query.eq('type', type);

            const { data, error } = await query;

            // If view doesn't exist, fallback to direct table with joins
            if (error && error.code === '42P01') { // relation does not exist
                console.warn('⚠️ view_vouchers_detailed not found, using direct query');
                return this.getAllDirect(companyId, type);
            }

            if (error) throw error;
            return data || [];
        } catch (err) {
            console.error('❌ خطأ في جلب السندات:', err);
            // Try direct query as last resort
            return this.getAllDirect(companyId, type);
        }
    },

    /**
     * جلب السندات مباشرة من الجدول (fallback)
     */
    async getAllDirect(companyId: string, type?: VoucherType): Promise<any[]> {
        try {
            let query = (supabase as any)
                .from('vouchers')
                .select(`
                    *,
                    partners:partner_id (id, name_ar, name_en, name)
                `)
                .eq('company_id', companyId)
                .is('deleted_at', null)
                .order('date', { ascending: false });

            if (type) query = query.eq('type', type);

            const { data, error } = await query;
            if (error) throw error;

            // Map to expected format
            return (data || []).map((v: any) => ({
                ...v,
                number: v.number,
                date: v.date,
                type: v.type,
                partner_name_ar: v.partners?.name_ar || v.partners?.name || '',
                partner_name_en: v.partners?.name_en || ''
            }));
        } catch (err) {
            console.error('❌ خطأ في جلب السندات (direct):', err);
            return [];
        }
    },

    /**
     * جلب سندات قبض
     */
    async getReceipts(companyId: string): Promise<Voucher[]> {
        return this.getAll(companyId, 'receipt');
    },

    /**
     * جلب سندات دفع
     */
    async getPayments(companyId: string): Promise<Voucher[]> {
        return this.getAll(companyId, 'payment');
    },

    /**
     * جلب سندات عميل (Partner)
     */
    async getByCustomer(companyId: string, partnerId: string): Promise<Voucher[]> {
        // Legacy name kept for compatibility, but uses partner_id
        return this.getByPartner(companyId, partnerId);
    },

    /**
     * جلب سندات مورد (Partner)
     */
    async getBySupplier(companyId: string, partnerId: string): Promise<Voucher[]> {
        return this.getByPartner(companyId, partnerId);
    },

    /**
     * جلب سندات شريك (جديد V6)
     */
    async getByPartner(companyId: string, partnerId: string): Promise<any[]> {
        try {
            const { data, error } = await (supabase as any)
                .from('view_vouchers_detailed')
                .select('*')
                .eq('company_id', companyId)
                .eq('partner_id', partnerId)
                .order('date', { ascending: false });

            if (error) throw error;
            return data || [];
        } catch (err) {
            console.error('❌ خطأ في جلب سندات الشريك:', err);
            return [];
        }
    },

    /**
     * ترحيل السند (إنشاء قيود محاسبية)
     */
    async postVoucher(voucherId: string): Promise<boolean> {
        try {
            const { data, error } = await (supabase as any)
                .rpc('post_voucher', { p_voucher_id: voucherId });

            if (error) throw error;
            console.log('✅ تم ترحيل السند:', voucherId);
            return data?.success || false;
        } catch (err) {
            console.error('❌ خطأ في ترحيل السند:', err);
            return false;
        }
    },

    /**
     * إنشاء سند جديد
     */
    async create(
        companyId: string,
        voucher: Omit<VoucherInsert, 'company_id' | 'voucher_number'>
    ): Promise<Voucher | null> {
        try {
            // Type is required in V6 InsertType, so usage must provide it.
            const voucherType = voucher.type;
            if (!voucherType) throw new Error('Voucher type is required');

            const voucherNumber = await this.generateNumber(companyId, voucherType);

            // Default to draft initially to allow RPC to handle posting
            const initialStatus = 'draft';
            const requestedStatus = voucher.status || 'draft';

            const payload: any = {
                ...voucher,
                company_id: companyId,
                number: voucherNumber,
                status: initialStatus
            };

            const { data, error } = await (supabase as any)
                .from('vouchers')
                .insert(payload)
                .select()
                .single();

            if (error) throw error;
            console.log('✅ تم إنشاء سند (مسودة):', data.id);

            // If user requested completed/posted, trigger the RPC
            if (activeStatus(requestedStatus)) {
                await this.postVoucher(data.id);
                // Return updated data
                return { ...data, status: 'posted' };
            }

            return data;
        } catch (err) {
            console.error('❌ خطأ في إنشاء السند:', err);
            return null;
        }
    },

    /**
     * تحديث سند
     */
    async update(id: string, updates: Partial<Voucher>): Promise<Voucher | null> {
        try {
            const { data, error } = await (supabase as any)
                .from('vouchers')
                .update({
                    ...updates,
                    updated_at: new Date().toISOString()
                })
                .eq('id', id)
                .select()
                .single();

            if (error) throw error;
            console.log('✅ تم تحديث السند:', id);
            return data;
        } catch (err) {
            console.error('❌ خطأ في تحديث السند:', err);
            return null;
        }
    },

    /**
     * حذف سند
     */
    async delete(id: string): Promise<boolean> {
        try {
            const { error } = await (supabase as any)
                .from('vouchers')
                .delete()
                .eq('id', id);

            if (error) throw error;
            console.log('✅ تم حذف السند:', id);
            return true;
        } catch (err) {
            console.error('❌ خطأ في حذف السند:', err);
            return false;
        }
    },

    /**
     * توليد رقم سند
     */
    async generateNumber(companyId: string, type: VoucherType): Promise<string> {
        const prefix = type === 'receipt' ? 'RV' : 'PV';
        const year = new Date().getFullYear();

        const { count } = await (supabase as any)
            .from('vouchers')
            .select('*', { count: 'exact', head: true })
            .eq('company_id', companyId)
            .eq('type', type);

        const number = ((count || 0) + 1).toString().padStart(5, '0');
        return `${prefix}-${year}-${number}`;
    },

    /**
     * إحصائيات السندات
     */
    async getStats(companyId: string): Promise<{
        totalReceipts: number;
        totalPayments: number;
        receiptsCount: number;
        paymentsCount: number;
    }> {
        try {
            const { data, error } = await (supabase as any)
                .from('vouchers')
                .select('amount, type')
                .eq('company_id', companyId);

            if (error) throw error;

            const stats = (data || []).reduce((acc: any, v: any) => {
                if (v.type === 'receipt') {
                    acc.totalReceipts += v.amount || 0;
                    acc.receiptsCount += 1;
                } else {
                    acc.totalPayments += v.amount || 0;
                    acc.paymentsCount += 1;
                }
                return acc;
            }, {
                totalReceipts: 0,
                totalPayments: 0,
                receiptsCount: 0,
                paymentsCount: 0
            });

            return stats;
        } catch (err) {
            console.error('❌ خطأ في الإحصائيات:', err);
            return { totalReceipts: 0, totalPayments: 0, receiptsCount: 0, paymentsCount: 0 };
        }
    }
};

export default vouchersService;
