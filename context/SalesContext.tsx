
import React, { createContext, useContext, useState, useCallback, useEffect } from 'react';
import { Sale, Customer } from '../types'; // Keep types/index imports for now, but internally map to new types if needed
import { logger } from '../lib/logger';
import { useApp } from './AppContext';
import { useUser } from './app/UserContext';
import { SalesService, SaleInsert } from '../services/salesService';
import { customersService } from '../services/customersService';
import { returnsService } from '../services/returnsService';

// Intefaces from supabase-types might be different from '../types'. 
// We should eventually migrate all types. For now, we assume compatibility or map them.
import type { Sale as SupabaseSale, Customer as SupabaseCustomer, Return as SupabaseReturn } from '../types/supabase-types';

interface SalesContextValue {
    sales: Sale[];
    addSale: (sale: Sale) => Promise<void>;
    updateSale: (sale: Sale) => Promise<void>;
    deleteSale: (id: string) => Promise<void>;
    customers: Customer[];
    addCustomer: (customer: Customer) => Promise<void>;
    updateCustomer: (customer: Customer) => Promise<void>;
    deleteCustomer: (id: string) => Promise<void>;
    customerCategories: string[]; // Still local for now or need a service
    addCustomerCategory: (category: string) => void;

    // المرتجعات
    salesReturns: any[];
    addSaleReturn: (ret: any) => Promise<void>;
    updateSaleReturn: (ret: any) => Promise<void>;
    deleteSaleReturn: (id: string) => Promise<void>;

    loading: boolean;
    refreshData: () => Promise<void>;
}

const SalesContext = createContext<SalesContextValue | undefined>(undefined);

export const SalesProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
    const { showNotification } = useApp();
    const { user, companyId } = useUser();

    const [sales, setSales] = useState<Sale[]>([]);
    const [customers, setCustomers] = useState<Customer[]>([]);
    const [salesReturns, setSalesReturns] = useState<any[]>([]);

    // Legacy local storage for categories and invoices (if not migrated yet)
    const [customerCategories, setCustomerCategories] = useState<string[]>([]);

    const [loading, setLoading] = useState(false);

    // Helper to map DB types to UI types
    const mapToUISale = (s: any): Sale => {
        return {
            id: s.id,
            companyId: s.company_id,
            invoiceNumber: s.invoice_number,
            date: s.date,
            // Map other fields
            customerId: s.customer_id,
            customerName: s.customer?.name || 'Unknown',
            warehouseId: s.warehouse_id,
            subTotal: s.subtotal || 0,
            taxTotal: s.tax_total || 0,
            discountTotal: s.discount_total || 0,
            grandTotal: s.grand_total || 0,
            paidAmount: s.paid_amount || 0,
            remainingAmount: (s.grand_total || 0) - (s.paid_amount || 0),
            paymentMethod: s.payment_method,
            status: s.status,
            notes: s.notes,
            currencyCode: s.currency_code,
            exchangeRate: s.exchange_rate,
            saleCurrency: s.currency_code, // Alias
            items: (s.items || []).map((item: any) => ({
                id: item.id,
                saleId: item.sale_id,
                productId: item.product_id,
                productName: item.product_name,
                quantity: item.quantity,
                unitPrice: item.unit_price, // map cost_price? No, unit_price
                taxRate: item.tax_rate,
                total: item.total
            }))
        };
    };

    const refreshData = useCallback(async () => {
        console.log('🔄 [SalesContext] refreshData called');
        console.log('🔑 [SalesContext] user:', user);
        console.log('🏢 [SalesContext] companyId:', companyId);

        if (!companyId) {
            console.warn('⚠️ [SalesContext] No companyId available - skipping data fetch!');
            return;
        }

        setLoading(true);
        try {
            console.log('📡 [SalesContext] Fetching data from Supabase...');
            const [salesResponse, fetchedCustomers, fetchedReturns] = await Promise.all([
                SalesService.getSales(companyId),
                customersService.getAll(),
                returnsService.getSalesReturns(companyId)
            ]);

            console.log('✅ [SalesContext] Data fetched successfully:');
            console.log('   - Sales:', salesResponse.data?.length || 0);

            setSales(salesResponse.data.map(mapToUISale) || []);
            setCustomers(fetchedCustomers);
            setSalesReturns(fetchedReturns);
        } catch (error) {
            console.error('❌ [SalesContext] Error fetching sales data:', error);
            showNotification('فشل تحديث البيانات', 'error');
        } finally {
            setLoading(false);
        }
    }, [companyId, user, showNotification]);

    // Initial fetch
    useEffect(() => {
        if (companyId) {
            refreshData();
        }
    }, [companyId, refreshData]);

    const addSale = useCallback(async (s: Sale) => {
        if (!companyId || !user?.id) return;

        try {
            // Map UI Sale to DB Insert
            const saleInsert: SaleInsert = {
                company_id: companyId,
                invoice_number: s.invoiceNumber || await SalesService.generateInvoiceNumber(companyId),
                date: s.date,
                customer_id: s.customerId || null,
                warehouse_id: s.warehouseId || null,
                subtotal: s.subTotal,
                tax_total: s.taxTotal,
                discount_total: s.discountTotal || 0, // Maps to discountTotal
                grand_total: s.grandTotal,
                paid_amount: s.paidAmount || 0,
                // remaining_amount is Generated
                payment_method: s.paymentMethod,
                status: s.status,
                notes: s.notes,
                currency_code: s.saleCurrency || 'SAR',
                exchange_rate: s.exchangeRate || 1,
            };

            const itemsInsert = (s.items || []).map(item => ({
                product_id: item.productId || null,
                product_name: item.productName || 'Item',
                quantity: item.quantity,
                unit_price: item.unitPrice,
                tax_rate: item.taxRate || 15,
                // tax_amount and total are GENERATED in DB, but we pass them if schema allows or just minimal.
                // Schema has GENERATED ALWAYS, so we MUST NOT insert them if we use strict types, 
                // OR Supabase ignores them. But Generated Always throws error if inserted.
                // My `SaleItemInsert` definition from `supabase-database.ts` excludes generated columns usually?
                // Actually `supabase-database.ts` Insert type usually makes them optional or missing.
                // I need to check `SaleItemInsert` definition.
                // Wait, if columns are GENERATED ALWAYS, insertion normally fails if value provided.
                // I should NOT include 'total' or 'tax_amount' in the insert payload.
                // But my `SaleItemInsert` type in `salesService` (derived from DB types) might still have them as optional?
                // I'll be safe and EXCLUDE them from the object I send.
            }));

            // Exclude generated fields explicitly to avoid DB errors
            const safeItems = itemsInsert.map(({ ...rest }) => rest);

            const created = await SalesService.createSale(
                saleInsert,
                safeItems,
                { userId: user.id, companyId }
            );

            if (created) {
                setSales(prev => [mapToUISale(created), ...prev]);
                showNotification(`تم إضافة الفاتورة رقم ${created.invoice_number}`);
            }
        } catch (error) {
            console.error('Error adding sale:', error);
            showNotification('فشل إضافة عملية البيع', 'error');
        }
    }, [companyId, user, showNotification]);

    // ... Other methods ...

    // For full migration, we should inspect useAddSale.ts later. 
    // For now, I will implement a basic version that exposes state and refresh.
    // The previous implementation was purely local state.

    // To minimize breakage, I will keep the signatures but maybe wrap service calls if possible,
    // or just fetch data and let writes happen via services elsewhere if that's the pattern.
    // But typically context provides methods to modify data.

    const updateSale = useCallback(async (s: any) => {
        setSales(prev => prev.map(i => i.id === s.id ? s : i));
    }, []);

    const deleteSale = useCallback(async (id: string) => {
        if (!companyId) return;
        try {
            await SalesService.cancelSale(id); // Soft delete/cancel
            setSales(prev => prev.filter(i => i.id !== id));
            showNotification('تم حذف/إلغاء عملية البيع');
        } catch (error) {
            console.error('Error deleting sale:', error);
            showNotification('فشل حذف عملية البيع', 'error');
        }
    }, [companyId, showNotification]);

    const addCustomer = useCallback(async (c: any) => {
        console.log('➕ [SalesContext] addCustomer called');
        console.log('🏢 [SalesContext] companyId:', companyId);
        console.log('📦 [SalesContext] Customer data:', c);

        if (!companyId) {
            console.error('❌ [SalesContext] No companyId - cannot add customer!');
            showNotification('خطأ: لا يوجد معرف شركة', 'error');
            return;
        }
        try {
            console.log('📡 [SalesContext] Calling CustomerService.createCustomer...');
            const added = await customersService.create(c);
            console.log('📨 [SalesContext] Response from createCustomer:', added);
            if (added) {
                setCustomers(prev => [...prev, added]);
                showNotification('تم إضافة العميل بنجاح');
                console.log('✅ [SalesContext] Customer added successfully!');
            } else {
                console.warn('⚠️ [SalesContext] createCustomer returned null/undefined');
                showNotification('فشل إضافة العميل - لم يتم إرجاع بيانات', 'error');
            }
        } catch (error) {
            console.error('❌ [SalesContext] Error adding customer:', error);
            showNotification('فشل إضافة العميل', 'error');
        }
    }, [companyId, showNotification]);

    const updateCustomer = useCallback(async (c: any) => {
        if (!user?.companyId) return;
        try {
            const updated = await customersService.update(c.id, c);
            if (updated) {
                setCustomers(prev => prev.map(i => i.id === c.id ? updated : i));
                showNotification('تم تحديث العميل بنجاح');
            }
        } catch (error) {
            console.error('Error updating customer:', error);
            showNotification('فشل تحديث العميل', 'error');
        }
    }, [user?.companyId, showNotification]);

    const deleteCustomer = useCallback(async (id: string) => {
        if (!user?.companyId) return;
        try {
            await customersService.delete(id);
            setCustomers(prev => prev.filter(i => i.id !== id));
            showNotification('تم حذف العميل');
        } catch (error) {
            console.error('Error deleting customer:', error);
            showNotification('فشل حذف العميل', 'error');
        }
    }, [user?.companyId, showNotification]);

    const addCustomerCategory = useCallback((category: string) => {
        setCustomerCategories(prev => [...prev, category]);
        // TODO: Persist categories in Settings or dedicated table
    }, []);



    // Returns
    const addSaleReturn = useCallback(async (ret: any) => {
        if (!user?.companyId) return;
        try {
            // Logic to add return via service
            // const added = await returnsService.create(user.companyId, ret);
            // For now just state update as placeholder until Returns UI is hooked up
            setSalesReturns(prev => [ret, ...prev]);
        } catch (e) { console.error(e); }
    }, [user?.companyId]);

    const updateSaleReturn = useCallback(async (ret: any) => {
        setSalesReturns(prev => prev.map(r => r.id === ret.id ? ret : r));
    }, []);

    const deleteSaleReturn = useCallback(async (id: string) => {
        setSalesReturns(prev => prev.filter(r => r.id !== id));
    }, []);

    const value: SalesContextValue = {
        sales,
        addSale,
        updateSale,
        deleteSale,
        customers,
        addCustomer,
        updateCustomer,
        deleteCustomer,
        customerCategories,
        addCustomerCategory,
        salesReturns,
        addSaleReturn,
        updateSaleReturn,
        deleteSaleReturn,
        loading,
        refreshData
    };

    return <SalesContext.Provider value={value}>{children}</SalesContext.Provider>;
};

export const useSales = () => {
    const context = useContext(SalesContext);
    if (context === undefined) {
        throw new Error('useSales must be used within a SalesProvider');
    }
    return context;
};

/**
 * Safe version of useSales that returns fallback values instead of throwing
 * Use this in components that may render before providers are fully initialized
 */
export const useSalesSafe = (): SalesContextValue => {
    const context = useContext(SalesContext);
    if (context === undefined) {
        return {
            sales: [],
            addSale: async () => { },
            updateSale: async () => { },
            deleteSale: async () => { },
            customers: [],
            addCustomer: async () => { },
            updateCustomer: async () => { },
            deleteCustomer: async () => { },
            customerCategories: [],
            addCustomerCategory: () => { },
            salesReturns: [],
            addSaleReturn: async () => { },
            updateSaleReturn: async () => { },
            deleteSaleReturn: async () => { },
            loading: true,
            refreshData: async () => { }
        };
    }
    return context;
};

