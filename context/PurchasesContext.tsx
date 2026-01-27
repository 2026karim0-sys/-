import React, { createContext, useContext, useState, useCallback, useEffect } from 'react';
import { Purchase, PurchaseItem, SupplierPayment, PurchaseReturn, PurchaseUI } from '../types/purchases';
import { logger } from '../lib/logger';
import { useApp } from './AppContext';
import { useUser } from './app/UserContext';
import { useSettings } from './SettingsContext';
import { PurchasesService, PurchaseInsert, PurchaseItemInsert, Purchase as DBPurchase } from '../services/purchasesService';
import { suppliersService } from '../services/suppliersService';
import { returnsService } from '../services/returnsService';
import { AutoJournalService } from '../services/autoJournalService';

interface PurchasesContextValue {
    purchases: PurchaseUI[];
    addPurchase: (purchase: Partial<PurchaseUI>) => Promise<void>;
    updatePurchase: (purchase: Partial<PurchaseUI>) => Promise<void>;
    deletePurchase: (id: string) => Promise<void>;

    suppliers: any[];
    addSupplier: (supplier: any) => Promise<void>;
    updateSupplier: (supplier: any) => Promise<void>;
    deleteSupplier: (id: string) => Promise<void>;

    supplierPayments: SupplierPayment[];
    addSupplierPayment: (payment: SupplierPayment) => Promise<void>;

    purchaseReturns: PurchaseReturn[];
    addPurchaseReturn: (ret: any) => Promise<void>;
    updatePurchaseReturn: (ret: any) => Promise<void>;
    deletePurchaseReturn: (id: string) => Promise<void>;

    loading: boolean;
    refreshData: () => Promise<void>;
}

const PurchasesContext = createContext<PurchasesContextValue | undefined>(undefined);

export const PurchasesProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
    const { showNotification } = useApp();
    const { user, companyId } = useUser();
    const { branches } = useSettings();

    const [purchases, setPurchases] = useState<PurchaseUI[]>([]);
    const [suppliers, setSuppliers] = useState<any[]>([]);
    const [supplierPayments, setSupplierPayments] = useState<SupplierPayment[]>([]);
    const [purchaseReturns, setPurchaseReturns] = useState<PurchaseReturn[]>([]);

    const [loading, setLoading] = useState(false);

    // Helpers to map DB types to UI types
    const mapToUIPurchase = (p: DBPurchase): PurchaseUI => {
        return {
            id: p.id,
            companyId: p.company_id,
            company_id: p.company_id,

            billNumber: p.bill_number || '',
            bill_number: p.bill_number || '',
            invoiceNumber: p.bill_number || '', // Alias for shared components

            issueDate: p.date,
            date: p.date,

            dueDate: p.due_date,
            due_date: p.due_date,

            supplierId: p.supplier_id,
            supplier_id: p.supplier_id,

            warehouseId: p.warehouse_id,
            warehouse_id: p.warehouse_id,

            currencyCode: p.currency_code,
            currency_code: p.currency_code,

            exchangeRate: p.exchange_rate,
            exchange_rate: p.exchange_rate,

            subtotal: p.subtotal || 0,
            taxTotal: p.tax_total || 0,
            tax_total: p.tax_total,

            discountTotal: p.discount_total || 0,
            discount_total: p.discount_total,

            shippingCost: p.shipping_cost || 0,
            shipping_cost: p.shipping_cost,

            grandTotal: p.grand_total || 0,
            grand_total: p.grand_total,

            paidAmount: p.paid_amount || 0,
            paid_amount: p.paid_amount,

            remainingAmount: (p.grand_total || 0) - (p.paid_amount || 0),
            remaining_amount: (p.grand_total || 0) - (p.paid_amount || 0),

            paymentMethod: p.payment_method,
            payment_method: p.payment_method,

            supplierInvoiceRef: p.supplier_invoice_ref,
            supplier_invoice_ref: p.supplier_invoice_ref,

            notes: p.notes,

            createdBy: p.created_by,
            created_by: p.created_by,

            updatedBy: p.updated_by,
            updated_by: p.updated_by,

            createdAt: p.created_at,
            created_at: p.created_at,
            updatedAt: p.updated_at,
            updated_at: p.updated_at,

            supplier: p.supplier,
            supplierName: p.supplier?.name || 'Unknown',
            warehouseName: p.warehouse?.name,

            items: (p.items || []).map(item => ({
                id: item.id,
                purchaseId: item.purchase_id,
                purchase_id: item.purchase_id,
                productId: item.product_id,
                product_id: item.product_id,
                productName: item.product_name,
                product_name: item.product_name,
                name: item.product_name, // Alias for UI
                productSku: '', // Removed from DB
                product_sku: '', // Removed from DB
                quantity: item.quantity,
                unitId: '', // Removed from DB
                unit_id: '', // Removed from DB
                costPrice: item.unit_price || 0, // Mapped from unit_price
                cost_price: item.unit_price || 0, // Mapped from unit_price
                taxRate: item.tax_rate || 0,
                tax_rate: item.tax_rate,
                taxAmount: item.tax_amount || 0,
                tax_amount: item.tax_amount,
                tax: item.tax_amount || 0, // Alias for UI
                total: item.total || 0,
            })),
        };
    };

    const refreshData = useCallback(async () => {
        if (!companyId) return;

        setLoading(true);
        try {
            const [fetchedPurchasesData, fetchedSuppliers, fetchedReturns] = await Promise.all([
                PurchasesService.getPurchases(companyId),
                suppliersService.getAll(companyId),
                returnsService.getPurchaseReturns(companyId)
            ]);

            setPurchases(fetchedPurchasesData.data.map(mapToUIPurchase));
            setSuppliers(fetchedSuppliers);
            // setPurchaseReturns(fetchedReturns); // Need mapping for returns too if changed
            setPurchaseReturns(fetchedReturns as unknown as PurchaseReturn[]); // Temporary cast

        } catch (error) {
            console.error('❌ [PurchasesContext] Error fetching data:', error);
            showNotification('فشل تحديث بيانات المشتريات', 'error');
        } finally {
            setLoading(false);
        }
    }, [companyId, showNotification]);

    useEffect(() => {
        if (companyId) {
            refreshData();
        }
    }, [companyId, refreshData]);

    const addPurchase = useCallback(async (p: Partial<PurchaseUI>) => {
        if (!companyId || !user?.id) return;
        try {
            // Map UI object to DB Insert Types
            const purchaseData: any = { // Using any for partial match with PurchaseInsert
                bill_number: p.billNumber || p.invoiceNumber || undefined,
                supplier_id: p.supplierId || p.supplier_id || null,
                branch_id: p.branchId || p.branch_id || branches[0]?.id || null,
                date: p.issueDate || p.date || new Date().toISOString().split('T')[0],
                due_date: p.dueDate || p.due_date || null,
                warehouse_id: p.warehouseId || p.warehouse_id || null,
                currency_code: p.currencyCode || p.currency_code || 'SAR',
                exchange_rate: p.exchangeRate || p.exchange_rate || 1,

                payment_method: p.paymentMethod || p.payment_method || 'cash',
                supplier_invoice_ref: p.supplierInvoiceRef || p.supplier_invoice_ref || null,
                notes: p.notes || null,

                // Financials
                subtotal: p.subtotal || p.subTotal || 0,
                tax_total: p.taxTotal || p.tax_total || 0,
                discount_total: p.discountTotal || p.discount_total || 0,
                shipping_cost: p.shippingCost || p.shipping_cost || 0,
                grand_total: p.grandTotal || p.grand_total || 0,
                paid_amount: p.paidAmount || p.paid_amount || 0
            };

            const itemsData: any[] = (p.items || []).map(item => ({
                product_id: item.productId || item.product_id,
                product_name: item.productName || item.product_name,
                // product_sku: item.productSku || item.product_sku, // Removing as per schema
                quantity: item.quantity,
                // unit_id: item.unitId || item.unit_id, // Removing as per schema
                unit_price: item.costPrice || item.cost_price || 0, // UI uses costPrice, DB uses unit_price
                tax_rate: item.taxRate || item.tax_rate,
                tax_amount: item.taxAmount || item.tax_amount || 0,
                // discount_amount: item.discount_amount || 0, // Removing as per schema
                total: item.total || 0
            }));

            console.log('📝 Submitting Purchase Payload:', purchaseData);
            console.log('📦 Items Data:', itemsData);

            // ALERT DEBUGGING
            // alert(`Submitting Purchase: ${itemsData.length} items.`); // Commented out to avoid annoyance if unnecessary

            if (itemsData.length === 0) {
                console.warn('⚠️ Warning: No items to save!');
                alert('تنبيه هام: لا توجد عناصر في الفاتورة! لن يتم حفظ أي منتجات.');
            }

            if (itemsData.length === 0) {
                console.warn('⚠️ Warning: No items to save!');
                alert('تنبيه: لا توجد عناصر في الفاتورة ليتم حفظها');
            }

            const created = await PurchasesService.createPurchase(
                purchaseData as PurchaseInsert,
                itemsData,
                { userId: user.id, companyId }
            );

            if (created) {
                // 🔗 إنشاء القيد المحاسبي تلقائياً
                try {
                    const journalSuccess = await AutoJournalService.createPurchaseEntry(
                        {
                            id: created.id,
                            bill_number: created.bill_number,
                            date: created.date,
                            grand_total: created.grand_total || 0,
                            payment_method: created.payment_method || undefined
                        },
                        companyId,
                        user.id
                    );
                    if (journalSuccess) {
                        console.log('✅ Journal entry created for purchase:', created.bill_number);
                    } else {
                        console.warn('⚠️ Failed to create journal entry for purchase:', created.bill_number);
                    }
                } catch (journalError) {
                    console.error('❌ Error creating journal entry:', journalError);
                    // Don't fail the purchase, just log the warning
                }

                await refreshData();
                logger.info('Purchase added', { purchaseId: created.id });
                showNotification('تم إضافة فاتورة المشتريات بنجاح', 'success');
            } else {
                throw new Error('فشل حفظ الفاتورة');
            }
        } catch (error: any) {
            console.error('Failed to add purchase', error);
            const message = error?.message || error?.details || 'حدث خطأ أثناء حفظ الفاتورة';
            const details = error?.details ? ` - ${error.details}` : '';
            showNotification(`${message}${details}`, 'error');
        }
    }, [companyId, user?.id, showNotification, refreshData]);

    const updatePurchase = useCallback(async (p: Partial<PurchaseUI>) => {
        if (!companyId || !p.id) return;
        try {
            // TODO: Implement full update logic
            const updates: any = {
                bill_number: p.billNumber || p.bill_number,
                date: p.issueDate || p.date,
                notes: p.notes,
            };

            showNotification('تحديث المشتريات غير مفعل بالكامل بعد', 'info');
            await refreshData();
        } catch (error) {
            console.error('Failed to update purchase', error);
            showNotification('فشل تحديث عملية الشراء', 'error');
        }
    }, [companyId, refreshData, showNotification]);

    // ... Other methods ...

    const deletePurchase = useCallback(async (id: string) => {
        if (!companyId) return;
        try {
            const success = await PurchasesService.deletePurchase(id);
            if (success) {
                setPurchases(prev => prev.filter(i => i.id !== id));
                showNotification('تم حذف عملية الشراء');
            } else {
                throw new Error('Delete failed');
            }
        } catch (error) {
            console.error('Error deleting purchase:', error);
            showNotification('فشل حذف عملية الشراء', 'error');
        }
    }, [companyId, showNotification]);

    // Supplier & Return methods (keep largely as is but clean up)
    const addSupplier = useCallback(async (s: any) => {
        if (!companyId) return;
        try {
            const added = await suppliersService.createSupplier(companyId, s);
            if (added) {
                setSuppliers(prev => [...prev, added]);
                showNotification('تم إضافة المورد بنجاح');
            }
        } catch (e) {
            console.error(e);
            showNotification('فشل إضافة المورد', 'error');
        }
    }, [companyId, showNotification]);

    const updateSupplier = useCallback(async (s: any) => {
        // ... implementation using suppliersService
        try {
            const updated = await suppliersService.updateSupplier(s.id, s);
            if (updated) setSuppliers(prev => prev.map(i => i.id === s.id ? updated : i));
        } catch (e) { console.error(e); }
    }, []);

    const deleteSupplier = useCallback(async (id: string) => {
        try {
            await suppliersService.deleteSupplier(id);
            setSuppliers(prev => prev.filter(i => i.id !== id));
        } catch (e) { console.error(e); }
    }, []);

    const addSupplierPayment = useCallback(async (payment: SupplierPayment) => {
        setSupplierPayments(prev => [...prev, payment]);
    }, []);

    // Returns - minimal implementation for now
    const addPurchaseReturn = useCallback(async (ret: any) => {
        setPurchaseReturns(prev => [ret, ...prev]);
    }, []);
    const updatePurchaseReturn = useCallback(async (ret: any) => {
        setPurchaseReturns(prev => prev.map(r => r.id === ret.id ? ret : r));
    }, []);
    const deletePurchaseReturn = useCallback(async (id: string) => {
        setPurchaseReturns(prev => prev.filter(r => r.id !== id));
    }, []);

    const value = React.useMemo<PurchasesContextValue>(() => ({
        purchases,
        addPurchase,
        updatePurchase,
        deletePurchase,
        suppliers,
        addSupplier,
        updateSupplier,
        deleteSupplier,
        supplierPayments,
        addSupplierPayment,
        purchaseReturns,
        addPurchaseReturn,
        updatePurchaseReturn,
        deletePurchaseReturn,
        loading,
        refreshData
    }), [
        purchases,
        addPurchase,
        updatePurchase,
        deletePurchase,
        suppliers,
        addSupplier,
        updateSupplier,
        deleteSupplier,
        supplierPayments,
        addSupplierPayment,
        purchaseReturns,
        addPurchaseReturn,
        updatePurchaseReturn,
        deletePurchaseReturn,
        loading,
        refreshData
    ]);

    return <PurchasesContext.Provider value={value}>{children}</PurchasesContext.Provider>;
};

export const usePurchases = () => {
    const context = useContext(PurchasesContext);
    if (context === undefined) {
        throw new Error('usePurchases must be used within a PurchasesProvider');
    }
    return context;
};

/**
 * Safe version of usePurchases that returns fallback values instead of throwing
 * Use this in components that may render before providers are fully initialized
 */
export const usePurchasesSafe = (): PurchasesContextValue => {
    const context = useContext(PurchasesContext);
    if (context === undefined) {
        return {
            purchases: [],
            addPurchase: async () => { },
            updatePurchase: async () => { },
            deletePurchase: async () => { },
            suppliers: [],
            addSupplier: async () => { },
            updateSupplier: async () => { },
            deleteSupplier: async () => { },
            supplierPayments: [],
            addSupplierPayment: async () => { },
            purchaseReturns: [],
            addPurchaseReturn: async () => { },
            updatePurchaseReturn: async () => { },
            deletePurchaseReturn: async () => { },
            loading: true,
            refreshData: async () => { }
        };
    }
    return context;
};

