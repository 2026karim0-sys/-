
import React, { createContext, useContext, useState, useCallback, useEffect } from 'react';
import { InventoryItem, Warehouse, StockAudit, StockTransfer } from '../types';
import { useApp } from './AppContext';
import { useUser } from './app/UserContext';
import { productsService } from '../services/productsService'; // Corrected import
import { warehousesService } from '../services/warehousesService';
import { categoriesService, ProductCategory } from '../services/categoriesService';
import type { Product } from '../types/supabase-helpers';

interface InventoryContextValue {
    inventory: InventoryItem[];
    products: Product[];

    // المنتجات
    loadProducts: () => Promise<void>;
    addProduct: (product: any) => Promise<Product | null>;
    updateProduct: (id: string, updates: Partial<Product>) => Promise<Product | null>;
    deleteProduct: (id: string) => Promise<boolean>;

    // Legacy Support
    addInventoryItem?: (item: any) => void;
    updateInventoryItem?: (item: any) => void;
    deleteInventoryItem?: (id: string) => void;

    // المستودعات
    warehouses: Warehouse[]; // Map to Supabase Warehouse
    addWarehouse: (warehouse: any) => Promise<void>;
    updateWarehouse: (warehouse: any) => Promise<void>;
    deleteWarehouse: (id: string) => Promise<void>;

    // عمليات المخزون (نقل وجرد)
    transfers: StockTransfer[];
    addTransfer: (transfer: any) => Promise<void>;
    audits: StockAudit[];
    addAudit: (audit: any) => Promise<void>;

    categories: ProductCategory[];
    addCategory: (category: string) => Promise<ProductCategory | null>;

    loading: boolean;
    refreshData: () => Promise<void>;
}

const InventoryContext = createContext<InventoryContextValue | undefined>(undefined);

export const InventoryProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
    const { showNotification } = useApp();
    const { user, companyId } = useUser(); // Destructure companyId directly

    const [inventory, setInventory] = useState<InventoryItem[]>([]);
    const [products, setProducts] = useState<Product[]>([]);
    const [warehouses, setWarehouses] = useState<any[]>([]);
    const [transfers, setTransfers] = useState<StockTransfer[]>([]);
    const [audits, setAudits] = useState<StockAudit[]>([]);
    const [categories, setCategories] = useState<ProductCategory[]>([]);

    const [loading, setLoading] = useState(false);
    const fetchRef = React.useRef(false); // Guard against double-fetch

    const refreshData = useCallback(async () => {
        if (!companyId) return;
        if (fetchRef.current) return; // Skip if already loading

        fetchRef.current = true;
        setLoading(true);
        try {
            console.log('📦 [InventoryContext] Fetching started...');
            const [fetchedProducts, fetchedWarehouses, fetchedCategories] = await Promise.all([
                productsService.getAll(),
                warehousesService.getAll(companyId), // Use companyId
                categoriesService.getAll(companyId)  // Use companyId
            ]);

            console.log('📦 [InventoryContext] Fetched Categories:', fetchedCategories.length, 'for company:', companyId);
            if (fetchedCategories.length === 0) {
                console.warn('⚠️ No categories fetched! Checking RLS or Company mismatch.');
            }

            setProducts(fetchedProducts);
            setWarehouses(fetchedWarehouses);

            // Map Products (from View) to Legacy Inventory Items
            const mappedInventory = fetchedProducts.map((p: any) => {
                const catName = p.category_name || fetchedCategories.find((c: any) => c.id === p.category_id)?.name || 'غير مصنف';
                return {
                    ...p,
                    id: p.id,
                    name: p.name,
                    itemNumber: p.item_number || p.sku || '',
                    sku: p.sku || '',
                    category: catName,
                    quantity: p.total_quantity || 0,
                    minQuantity: p.min_quantity || 0,
                    salePrice: p.sale_price || 0,
                    costPrice: p.cost_price || 0,
                    unit: 'حبة',
                    specifications: p.specifications || p.description || '',
                    manufacturer: p.manufacturer || '',
                    location: '',
                    size: p.size || '',
                    images: p.images || [],
                    color: '',
                    date: p.created_at || new Date().toISOString()
                };
            });
            setInventory(mappedInventory);

            if (fetchedCategories.length > 0) {
                setCategories(fetchedCategories);
            } else {
                setCategories([]);
            }

        } catch (error) {
            console.error('Error fetching inventory data:', error);
            showNotification('فشل تحديث بيانات المخزون', 'error');
        } finally {
            setLoading(false);
            fetchRef.current = false;
        }
    }, [companyId, showNotification]); // Depend on companyId

    useEffect(() => {
        if (companyId) {
            refreshData();
        }
    }, [companyId, refreshData]);

    // المنتجات
    const loadProducts = refreshData;

    const addProduct = useCallback(async (productData: any) => {
        if (!companyId) { // Use companyId
            showNotification('لا يوجد جلسة شركة نشطة', 'error');
            return null;
        }
        try {
            // 'unit' is UI field, not in Supabase schema.
            const { unit, ...rest } = productData;
            const dbPayload = { ...rest };

            // Fix UUID error: Convert empty string category_id to null or undefined
            if (dbPayload.category_id === '') {
                dbPayload.category_id = null;
            }

            const newProduct = await productsService.create(dbPayload as any); // Send full payload
            if (newProduct) {
                // Resolve Category Name
                const catName = categories.find(c => c.id === newProduct.category_id)?.name || 'غير مصنف';

                // Construct the UI-compatible product object
                const uiProduct = {
                    ...newProduct,
                    category: catName,
                    quantity: 0,
                    minQuantity: newProduct.min_quantity || 0,
                    salePrice: newProduct.sale_price || 0,
                    costPrice: newProduct.cost_price || 0,
                    unit: 'حبة'
                };

                setProducts(prev => [...prev, uiProduct as any]);
                // Also update inventory!
                setInventory(prev => [...prev, {
                    ...uiProduct,
                    id: newProduct.id,
                    name: newProduct.name,
                    itemNumber: (newProduct as any).item_number || newProduct.sku || '',
                    sku: newProduct.sku || '',
                    specifications: (newProduct as any).specifications || newProduct.description || '',
                    manufacturer: (newProduct as any).manufacturer || '',
                    location: '',
                    size: (newProduct as any).size || '',
                    images: (newProduct as any).images || [],
                    color: '',
                    date: newProduct.created_at || new Date().toISOString()
                }]);

                showNotification('تم إضافة المنتج بنجاح');
                return newProduct;
            }
            return null;
        } catch (error: any) {
            console.error('Error adding product:', error);
            const msg = error.message || 'حدث خطأ غير متوقع';
            showNotification(`فشل إضافة المنتج: ${msg}`, 'error');
            return null;
        }
    }, [companyId, showNotification, categories]);

    const updateProduct = useCallback(async (id: string, updates: Partial<Product>) => {
        try {
            const updated = await productsService.update(id, updates);
            if (updated) {
                setProducts(prev => prev.map(p => p.id === id ? updated : p));
                showNotification('تم تحديث المنتج');
                return updated;
            }
            return null;
        } catch (error) {
            console.error('Error updating product:', error);
            return null;
        }
    }, [showNotification]);

    const deleteProduct = useCallback(async (id: string) => {
        try {
            const success = await productsService.delete(id);
            if (success) {
                setProducts(prev => prev.filter(p => p.id !== id));
                showNotification('تم حذف المنتج');
                return true;
            }
            return false;
        } catch (error) {
            console.error('Error deleting product:', error);
            return false;
        }
    }, [showNotification]);

    const addInventoryItem = useCallback((item: InventoryItem) => {
        // Legacy handling
        setInventory(prev => [...prev, item]);
    }, []);

    // المستودعات
    const addWarehouse = useCallback(async (wh: any) => {
        if (!companyId) { // Fixed: Use companyId from context
            console.error('❌ addWarehouse: No companyId available');
            showNotification('خطأ: لا يوجد شركة نشطة', 'error');
            return;
        }
        try {
            const added = await warehousesService.create(companyId, wh);
            if (added) {
                setWarehouses(prev => [...prev, added]);
                showNotification('تم إضافة المستودع بنجاح');
            } else {
                showNotification('فشلت عملية الإضافة', 'error');
            }
        } catch (e) {
            console.error(e);
            showNotification('حدث خطأ أثناء الإضافة', 'error');
        }
    }, [companyId, showNotification]);

    const updateWarehouse = useCallback(async (wh: any) => {
        if (!companyId) return; // Fixed: Use companyId from context
        try {
            const updated = await warehousesService.update(wh.id, wh);
            if (updated) {
                setWarehouses(prev => prev.map(w => w.id === wh.id ? updated : w));
                showNotification('تم تحديث المستودع');
            }
        } catch (e) { console.error(e); }
    }, [companyId, showNotification]);

    const deleteWarehouse = useCallback(async (id: string) => {
        try {
            const success = await warehousesService.delete(id);
            if (success) {
                setWarehouses(prev => prev.filter(w => w.id !== id));
                showNotification('تم حذف المستودع');
            }
        } catch (e) {
            console.error('Error deleting warehouse:', e);
        }
    }, [showNotification]);

    // Transfers & Audits (Placeholder for now)
    const addTransfer = useCallback(async (transfer: any) => {
        setTransfers(prev => [...prev, transfer]);
        // await warehousesService.recordMovement(...)
    }, []);

    const addAudit = useCallback(async (audit: any) => {
        setAudits(prev => [...prev, audit]);
    }, []);

    const addCategory = useCallback(async (categoryName: string) => {
        if (!companyId || !categoryName.trim()) return null;

        try {
            const created = await categoriesService.create(companyId, {
                name: categoryName.trim(),
                level: 1,
                is_active: true
            });

            if (created) {
                setCategories(prev => [...prev, created]);
                showNotification('تم إضافة الفئة بنجاح');
                return created;
            }
            return null;
        } catch (error) {
            console.error('Error adding category:', error);
            return null;
        }
    }, [companyId, showNotification]);

    // Stub methods for legacy support
    const updateInventoryItem = () => { };
    const deleteInventoryItem = () => { };

    const value: InventoryContextValue = {
        inventory,
        products,
        loadProducts,
        addProduct,
        updateProduct,
        deleteProduct,
        addInventoryItem, // Legacy
        updateInventoryItem, // Legacy
        deleteInventoryItem, // Legacy
        warehouses,
        addWarehouse,
        updateWarehouse,
        deleteWarehouse,
        transfers,
        addTransfer,
        audits,
        addAudit,
        categories,
        addCategory,
        loading,
        refreshData
    };

    return <InventoryContext.Provider value={value}>{children}</InventoryContext.Provider>;
};

export const useInventory = () => {
    const context = useContext(InventoryContext);
    if (context === undefined) {
        throw new Error('useInventory must be used within a InventoryProvider');
    }
    return context;
};
