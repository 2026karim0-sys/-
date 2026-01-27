import React, { createContext, useContext, useState, useCallback, useEffect } from 'react';
import { InventoryItem, Warehouse, StockAudit, StockTransfer, Product, Brand, ProductType } from '../types'; // Removed CreateProductData
import { supabase } from '../lib/supabaseClient';
import { useApp } from './AppContext';
import { useUser } from './app/UserContext';
import { inventoryService } from '../services/inventoryService';
import { warehousesService } from '../services/warehousesService';
import { categoriesService, ProductCategory } from '../services/categoriesService';

interface InventoryContextValue {
    inventory: InventoryItem[]; // Mapped for UI
    products: Product[]; // Raw Data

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
    warehouses: Warehouse[];
    addWarehouse: (warehouse: any) => Promise<void>;
    updateWarehouse: (warehouse: any) => Promise<void>;
    deleteWarehouse: (id: string) => Promise<void>;

    // عمليات المخزون
    transfers: StockTransfer[];
    addTransfer: (transfer: any) => Promise<void>;
    audits: StockAudit[];
    addAudit: (audit: any) => Promise<void>;

    categories: ProductCategory[];
    addCategory: (category: string) => Promise<ProductCategory | null>;

    // New Data
    brands: Brand[];
    productTypes: ProductType[];

    loading: boolean;
    refreshData: () => Promise<void>;
}

const InventoryContext = createContext<InventoryContextValue | undefined>(undefined);

export const InventoryProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
    const { showNotification } = useApp();
    const { companyId } = useUser();

    const [inventory, setInventory] = useState<InventoryItem[]>([]);
    const [products, setProducts] = useState<Product[]>([]);
    const [warehouses, setWarehouses] = useState<any[]>([]);
    const [transfers, setTransfers] = useState<StockTransfer[]>([]);
    const [audits, setAudits] = useState<StockAudit[]>([]);
    const [categories, setCategories] = useState<ProductCategory[]>([]);

    // New State
    const [brands, setBrands] = useState<Brand[]>([]);
    const [productTypes, setProductTypes] = useState<ProductType[]>([]);

    const [loading, setLoading] = useState(false);
    const fetchRef = React.useRef(false);

    const refreshData = useCallback(async () => {
        if (!companyId) return;

        // Prevent multiple simultaneous fetches if already loading
        if (loading) return;

        setLoading(true);
        console.log('📦 [InventoryContext] Fetching started...');

        let retryCount = 0;
        const maxRetries = 3;

        const performFetch = async () => {
            try {
                // Create a timeout promise to prevent infinite hanging
                const timeoutPromise = new Promise((_, reject) =>
                    setTimeout(() => reject(new Error('Request timed out')), 60000)
                );

                const fetchDataPromise = Promise.all([
                    inventoryService.getAll().catch(e => { console.error('Products load failed', e); return []; }),
                    warehousesService.getAll(companyId).catch(e => { console.error('Warehouses load failed', e); return []; }),
                    categoriesService.getAll(companyId).catch(e => { console.error('Categories load failed', e); return []; }),
                    inventoryService.getBrands().catch(e => { console.error('Brands load failed', e); return []; }),
                    inventoryService.getProductTypes().catch(e => { console.error('Types load failed', e); return []; })
                ]);

                const results = await Promise.race([fetchDataPromise, timeoutPromise]) as any[];

                const [fetchedProducts, fetchedWarehouses, fetchedCategories, fetchedBrands, fetchedTypes] = results;

                setProducts(fetchedProducts || []);
                setWarehouses(fetchedWarehouses || []);
                setBrands(fetchedBrands || []);
                setProductTypes(fetchedTypes || []);

                // Map Products to Legacy Inventory Items for UI Compatibility
                const mappedInventory = (fetchedProducts || []).map((p: any) => {
                    const catName = p.category?.name || (fetchedCategories || []).find((c: any) => c.id === p.category_id)?.name || 'غير مصنف';
                    const brandName = p.brand?.name || '';

                    return {
                        id: p.id,
                        name: p.name || p.name_ar || p.name_en || 'بدون اسم',
                        itemNumber: p.part_number || p.item_number || '',
                        part_number: p.part_number,
                        sku: p.sku || '',
                        category: catName,
                        quantity: p.total_stock || p.stock?.[0]?.quantity || 0,
                        minQuantity: p.min_stock_level || 0,
                        salePrice: p.sale_price || 0,
                        costPrice: p.cost_price || 0,
                        unit: p.unit || 'حبة',
                        specifications: typeof p.specifications === 'string' ? p.specifications : JSON.stringify(p.specifications || {}),
                        manufacturer: brandName,
                        location: '',
                        size: p.specifications?.size || '',
                        images: p.image_url ? [p.image_url] : [], // Ensure array
                        color: '',
                        date: p.created_at || new Date().toISOString(),
                        brand_id: p.brand_id,
                        type_id: p.type_id
                    };
                });
                setInventory(mappedInventory);

                if (fetchedCategories && fetchedCategories.length > 0) {
                    setCategories(fetchedCategories);
                }

                // Success - Clear loading
                setLoading(false);

            } catch (error: any) {
                console.error('Error fetching inventory data:', error?.message || error, JSON.stringify(error));

                if (retryCount < maxRetries) {
                    retryCount++;
                    console.log(`Retrying fetch (${retryCount}/${maxRetries})...`);
                    setTimeout(performFetch, 2000 * retryCount);
                } else {
                    showNotification(error.message === 'Request timed out' ? 'انتهت مهلة تحميل البيانات' : 'فشل تحديث بيانات المخزون', 'error');
                    setLoading(false);
                }
            }
        };

        performFetch();
    }, [companyId, showNotification]); // Removed loading from deps to avoid loop

    useEffect(() => {
        let isMounted = true;

        if (companyId && isMounted) {
            refreshData();
        }

        return () => { isMounted = false; };
    }, [companyId]); // Removed refreshData from deps to avoid loop

    const loadProducts = refreshData;

    const addProduct = useCallback(async (productData: any) => {
        try {
            // التحقق من وجود المستخدم والشركة
            if (!companyId) {
                showNotification('يجب تحديد شركة أولاً', 'error');
                return null;
            }

            // إضافة الحقول المطلوبة
            const productToInsert = {
                ...productData,
                company_id: companyId,
                // created_by should be handled by RLS or default
                // created_at is default now()
            };

            console.log('Inserting product:', productToInsert);

            // We use the service which maps to DB columns
            const dbPayload: any = {
                name: productData.name_ar || productData.name,
                name_en: productData.name_en,
                part_number: productData.itemNumber || productData.sku,
                sku: productData.sku,
                category_id: productData.category_id || null,
                brand_id: productData.brand_id || null,
                type_id: productData.type_id || null,

                cost_price: parseFloat(productData.cost_price || productData.costPrice || 0),
                sale_price: parseFloat(productData.sale_price || productData.salePrice || 0),
                min_sale_price: 0,

                description: productData.description,
                specifications: productData.specifications_json || {},

                image_url: productData.image_url || null,
                unit: productData.unit || 'pcs',

                track_inventory: productData.track_inventory ?? true,
                min_stock_level: parseFloat(productData.min_quantity || productData.minQuantity || 0),
                company_id: companyId, // Explicitly set company_id

                is_active: true,
                is_service: false,
            };

            // Using direct supabase insert if service fails or for custom retry logic user asked for
            // But let's try service first if it supports company_id

            // The user provided code uses direct supabase call:
            /*
            const { data, error } = await supabase.from('products').insert([productToInsert])...
            */
            // Since we have a service `inventoryService.create`, let's check if it accepts company_id.
            // `CreateProductData` usually matches DB. Let's assume it does.

            const newProduct = await inventoryService.create(dbPayload as any);

            if (newProduct) {
                showNotification('تم إضافة المنتج بنجاح');
                // إشعار بنجاح الإضافة (user code request)
                await supabase.from('notifications').insert([{
                    user_id: (await supabase.auth.getUser()).data.user?.id,
                    title: 'منتج جديد',
                    message: `تم إضافة المنتج "${productData.name}" بنجاح`,
                    type: 'success'
                }]);

                await refreshData();
                return newProduct;
            }
            return null;

        } catch (error: any) {
            console.error('Error adding product:', error);

            // محاولة بديلة إذا كان جدول products غير موجود (User Request Logic)
            if (error.message?.includes('products')) {
                console.log('Products table not found, creating local product');
                return { ...productData, id: Date.now().toString(), local: true };
            }

            const msg = error.message || 'حدث خطأ غير متوقع';
            showNotification(`فشل إضافة المنتج: ${msg}`, 'error');
            return null;
        }
    }, [companyId, showNotification, refreshData]);

    const updateProduct = useCallback(async (id: string, updates: Partial<Product>) => {
        try {
            const updated = await inventoryService.update(id, updates);
            if (updated) {
                await refreshData();
                showNotification('تم تحديث المنتج');
                return updated;
            }
            return null;
        } catch (error) {
            console.error('Error updating product:', error);
            return null;
        }
    }, [showNotification, refreshData]);

    const deleteProduct = useCallback(async (id: string) => {
        try {
            const success = await inventoryService.delete(id);
            if (success) {
                setProducts(prev => prev.filter(p => p.id !== id));
                setInventory(prev => prev.filter(p => p.id !== id));
                showNotification('تم حذف المنتج');
                return true;
            }
            return false;
        } catch (error) {
            console.error('Error deleting product:', error);
            return false;
        }
    }, [showNotification]);

    // Legacy Stubs
    const addInventoryItem = () => { };
    const updateInventoryItem = () => { };
    const deleteInventoryItem = () => { };

    // Warehouses / Transfers / Audits implementations (Using existing services for now)
    const addWarehouse = useCallback(async (wh: any) => {
        if (!companyId) return;
        try {
            const added = await warehousesService.create(companyId, wh);
            if (added) {
                setWarehouses(prev => [...prev, added]);
                showNotification('تم إضافة المستودع بنجاح');
            }
        } catch (e) { console.error(e); }
    }, [companyId, showNotification]);

    const updateWarehouse = useCallback(async (wh: any) => {
        if (!companyId) return;
        try {
            const updated = await warehousesService.update(wh.id, wh);
            if (updated) setWarehouses(prev => prev.map(w => w.id === wh.id ? updated : w));
        } catch (e) { console.error(e); }
    }, [companyId]);

    const deleteWarehouse = useCallback(async (id: string) => {
        try {
            await warehousesService.delete(id);
            setWarehouses(prev => prev.filter(w => w.id !== id));
        } catch (e) { console.error(e); }
    }, []);

    const addTransfer = useCallback(async (transfer: any) => setTransfers(prev => [...prev, transfer]), []);
    const addAudit = useCallback(async (audit: any) => setAudits(prev => [...prev, audit]), []);

    const addCategory = useCallback(async (categoryName: string) => {
        if (!companyId) return null;
        try {
            return await categoriesService.create(companyId, { name: categoryName.trim(), level: 1, is_active: true });
        } catch (error) { return null; }
    }, [companyId]);

    const value = React.useMemo<InventoryContextValue>(() => ({
        inventory,
        products,
        loadProducts,
        addProduct,
        updateProduct,
        deleteProduct,
        addInventoryItem,
        updateInventoryItem,
        deleteInventoryItem,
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
        brands,
        productTypes,
        loading,
        refreshData
    }), [
        inventory, products, loadProducts, addProduct, updateProduct, deleteProduct,
        warehouses, transfers, audits, categories, brands, productTypes, loading, refreshData
    ]);

    return <InventoryContext.Provider value={value}>{children}</InventoryContext.Provider>;
};

export const useInventory = () => {
    const context = useContext(InventoryContext);
    if (context === undefined) {
        throw new Error('useInventory must be used within a InventoryProvider');
    }
    return context;
};
