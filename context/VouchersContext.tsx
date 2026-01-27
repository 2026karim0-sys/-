
import React, { createContext, useContext, useState, useCallback, useEffect, useMemo } from 'react';
import { ReceiptVoucher, PaymentVoucher } from '../types';
import { useApp } from './AppContext';
import { useUser } from './app/UserContext';

import { AutoJournalService } from '../services/autoJournalService';
import { useCompany } from './CompanyContext';
import { vouchersService } from '../services/vouchersService';

// Intefaces from supabase
import type { Voucher } from '../types/database';

interface VouchersContextValue {
    // سندات القبض
    receiptVouchers: any[]; // Using any for migration
    addReceiptVoucher: (voucher: any) => Promise<void>;
    updateReceiptVoucher: (voucher: any) => Promise<void>;
    deleteReceiptVoucher: (id: string) => Promise<void>;

    // سندات الدفع
    paymentVouchers: any[];
    addPaymentVoucher: (voucher: any) => Promise<void>;
    updatePaymentVoucher: (voucher: any) => Promise<void>;
    deletePaymentVoucher: (id: string) => Promise<void>;

    // إحصائيات
    getTotalReceipts: (currency?: string) => number;
    getTotalPayments: (currency?: string) => number;
    getCustomerReceipts: (customerId: string) => any[];
    getSupplierPayments: (supplierId: string) => any[];

    loading: boolean;
    refreshData: () => Promise<void>;
}

const VouchersContext = createContext<VouchersContextValue | undefined>(undefined);

export const VouchersProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
    const { showNotification } = useApp();
    const { user, companyId } = useUser();
    const { activeCompany: company } = useCompany();

    const [receiptVouchers, setReceiptVouchers] = useState<any[]>([]);
    const [paymentVouchers, setPaymentVouchers] = useState<any[]>([]);

    const [loading, setLoading] = useState(false);

    const refreshData = useCallback(async () => {
        if (!companyId) return;

        setLoading(true);
        try {
            const [fetchedReceipts, fetchedPayments] = await Promise.all([
                vouchersService.getReceipts(companyId),
                vouchersService.getPayments(companyId)
            ]);

            // Map DB format to Frontend format
            const mapVoucher = (v: any) => ({
                ...v,
                voucherNumber: v.number || v.voucherNumber,
                date: v.date,
                // Map partner_id to customerId or supplierId based on type
                customerId: v.voucher_type === 'receipt' ? (v.partner_id || v.customer_id) : undefined,
                supplierId: v.voucher_type === 'payment' ? (v.partner_id || v.supplier_id) : undefined,
                partnerId: v.partner_id, // Keep original too
                customerName: v.partners?.name || v.customers?.name || v.customerName || '---',
                supplierName: v.partners?.name || v.suppliers?.name || v.supplierName || '---',
                amount: v.amount,
                currency: v.currency || 'SAR',
                paymentMethod: v.payment_method || v.paymentMethod,
                referenceNumber: v.reference_number || v.referenceNumber,
                notes: v.description || v.notes
            });

            setReceiptVouchers(fetchedReceipts.map(mapVoucher));
            // Filter out generic expenses (where partner_id is null) from Vouchers page
            setPaymentVouchers(fetchedPayments.filter((p: any) => p.partner_id).map(mapVoucher));
        } catch (error) {
            console.error('Error fetching vouchers:', error);
            showNotification('فشل تحديث بيانات السندات', 'error');
        } finally {
            setLoading(false);
        }
    }, [companyId, showNotification]);

    useEffect(() => {
        if (companyId) {
            refreshData();
        }
    }, [companyId, refreshData]);

    const addReceiptVoucher = useCallback(async (voucher: any) => {
        if (!companyId || !user?.id) return;
        try {
            // Map frontend voucher to Supabase schema
            const dbVoucher: any = {
                type: 'receipt',
                amount: voucher.amount || parseFloat(voucher.amount),
                voucher_date: voucher.date || new Date().toISOString().split('T')[0],
                partner_id: voucher.customerId, // Use partner_id
                payment_method: voucher.paymentMethod || 'cash',
                description: voucher.notes,
                status: voucher.status || 'completed',
                created_by: user.id,
                currency: voucher.currency // Ensure currency is saved
            };

            const added = await vouchersService.create(companyId, dbVoucher);
            if (added) {
                // 🔗 إنشاء القيد المحاسبي تلقائياً
                try {
                    const journalSuccess = await AutoJournalService.createReceiptVoucherEntry(
                        {
                            id: added.id,
                            voucher_number: added.number,
                            voucher_date: (added as any).date,
                            amount: added.amount || 0,
                            partner_name: voucher.customerName || ''
                        },
                        companyId,
                        user.id
                    );
                    if (journalSuccess) {
                        console.log('✅ Journal entry created for receipt voucher:', added.number);
                    } else {
                        console.warn('⚠️ Failed to create journal entry for receipt voucher:', added.number);
                    }
                } catch (journalError) {
                    console.error('❌ Error creating journal entry:', journalError);
                }

                // Map back to frontend format for display
                const frontendVoucher = {
                    ...added,
                    voucherNumber: added.number,
                    customerName: voucher.customerName,
                    customerId: voucher.customerId,
                    currency: voucher.currency
                };
                setReceiptVouchers(prev => [frontendVoucher, ...prev]);
                showNotification('تم إضافة سند القبض بنجاح', 'success');
            }
        } catch (error) {
            console.error('Error adding receipt voucher:', error);
            showNotification('فشل إضافة سند القبض', 'error');
        }
    }, [companyId, user?.id, showNotification]);

    const updateReceiptVoucher = useCallback(async (voucher: any) => {
        // Implementation for update
    }, []);

    const deleteReceiptVoucher = useCallback(async (id: string) => {
        if (!companyId) return;
        try {
            const success = await vouchersService.delete(id);
            if (success) {
                setReceiptVouchers(prev => prev.filter(v => v.id !== id));
                showNotification('تم حذف السند بنجاح');
            }
        } catch (e) {
            console.error('Error deleting receipt voucher:', e);
            showNotification('فشل حذف السند', 'error');
        }
    }, [companyId, showNotification]);

    const addPaymentVoucher = useCallback(async (voucher: any) => {
        if (!user?.companyId || !user?.id) return;
        try {
            // Map frontend voucher to Supabase schema
            const dbVoucher: any = {
                type: 'payment',
                amount: voucher.amount || parseFloat(voucher.amount),
                voucher_date: voucher.date || new Date().toISOString().split('T')[0],
                partner_id: voucher.supplierId, // Use partner_id
                payment_method: voucher.paymentMethod || 'cash',
                description: voucher.notes,
                status: voucher.status || 'completed',
                created_by: user.id,
                currency: voucher.currency // Ensure currency is saved
            };

            const added = await vouchersService.create(user.companyId, dbVoucher);
            if (added) {
                // 🔗 إنشاء القيد المحاسبي تلقائياً
                try {
                    const journalSuccess = await AutoJournalService.createPaymentVoucherEntry(
                        {
                            id: added.id,
                            voucher_number: added.number,
                            voucher_date: (added as any).date,
                            amount: added.amount || 0,
                            partner_name: voucher.supplierName || ''
                        },
                        user.companyId,
                        user.id
                    );
                    if (journalSuccess) {
                        console.log('✅ Journal entry created for payment voucher:', added.number);
                    } else {
                        console.warn('⚠️ Failed to create journal entry for payment voucher:', added.number);
                    }
                } catch (journalError) {
                    console.error('❌ Error creating journal entry:', journalError);
                }

                // Map back to frontend format
                const frontendVoucher = {
                    ...added,
                    voucherNumber: added.number,
                    supplierName: voucher.supplierName,
                };
                setPaymentVouchers(prev => [frontendVoucher, ...prev]);
                showNotification('تم إضافة سند الدفع بنجاح', 'success');
            }
        } catch (error) {
            console.error('Error adding payment voucher:', error);
            showNotification('فشل إضافة سند الدفع', 'error');
        }
    }, [user?.companyId, user?.id, showNotification]);

    const updatePaymentVoucher = useCallback(async (voucher: any) => {
        // Implementation
    }, []);

    const deletePaymentVoucher = useCallback(async (id: string) => {
        if (!companyId) return;
        try {
            const success = await vouchersService.delete(id);
            if (success) {
                setPaymentVouchers(prev => prev.filter(v => v.id !== id));
                showNotification('تم حذف السند بنجاح');
            }
        } catch (e) {
            console.error('Error deleting payment voucher:', e);
            showNotification('فشل حذف السند', 'error');
        }
    }, [companyId, showNotification]);

    const getTotalReceipts = useCallback((currency = 'SAR') => {
        return receiptVouchers
            .filter(v => (v.currency || 'SAR').toUpperCase() === currency.toUpperCase())
            .reduce((sum, v) => sum + (v.amount || 0), 0);
    }, [receiptVouchers]);

    const getTotalPayments = useCallback((currency = 'SAR') => {
        return paymentVouchers
            .filter(v => (v.currency || 'SAR').toUpperCase() === currency.toUpperCase())
            .reduce((sum, v) => sum + (v.amount || 0), 0);
    }, [paymentVouchers]);

    const getCustomerReceipts = useCallback((customerId: string) => {
        return receiptVouchers.filter(v => v.customer_id === customerId);
    }, [receiptVouchers]);

    const getSupplierPayments = useCallback((supplierId: string) => {
        return paymentVouchers.filter(v => v.supplier_id === supplierId);
    }, [paymentVouchers]);

    const value = React.useMemo<VouchersContextValue>(() => ({
        receiptVouchers,
        addReceiptVoucher,
        updateReceiptVoucher,
        deleteReceiptVoucher,
        paymentVouchers,
        addPaymentVoucher,
        updatePaymentVoucher,
        deletePaymentVoucher,
        getTotalReceipts,
        getTotalPayments,
        getCustomerReceipts,
        getSupplierPayments,
        loading,
        refreshData
    }), [
        receiptVouchers,
        addReceiptVoucher,
        updateReceiptVoucher,
        deleteReceiptVoucher,
        paymentVouchers,
        addPaymentVoucher,
        updatePaymentVoucher,
        deletePaymentVoucher,
        getTotalReceipts,
        getTotalPayments,
        getCustomerReceipts,
        getSupplierPayments,
        loading,
        refreshData
    ]);

    return <VouchersContext.Provider value={value}>{children}</VouchersContext.Provider>;
};

export const useVouchers = () => {
    const context = useContext(VouchersContext);
    if (context === undefined) {
        throw new Error('useVouchers must be used within a VouchersProvider');
    }
    return context;
};
