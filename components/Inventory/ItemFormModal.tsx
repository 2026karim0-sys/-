/**
 * ItemFormModal - نموذج إضافة/تعديل صنف
 * 
 * الميزات:
 * - رفع صورة المنتج
 * - حقول بحث مع اقتراحات من القيم السابقة
 * - فئات قابلة للبحث مع إمكانية الإضافة السريعة
 * - التحقق من عدم تكرار اسم المنتج
 * - التنقل بين الحقول بأزرار الاتجاهات
 */

// v1.1 - Added MultiImageUpload support

import React, { useState, useEffect, useRef, useCallback, useMemo } from 'react';
import Modal from '../Common/Modal';
import Button from '../UI/Button';
import { Save, Plus } from 'lucide-react';
import { useInventory } from '../../context/InventoryContext';
import { InventoryItem } from '../../types';

// Sub-components
import {
    MultiImageUpload,
    SearchableCategory,
    SearchableInput,
    PricingFields,
    FormTextarea
} from './ItemForm';

// =============================================================================
// Types
// =============================================================================

interface ItemFormModalProps {
    isOpen: boolean;
    onClose: () => void;
    onSave: (item: InventoryItem) => Promise<void>;
    initialData?: InventoryItem | null;
}

interface FormData {
    name: string;
    itemNumber: string;
    sku: string;
    item_number: string;
    manufacturer: string;
    category_id: string;
    quantity: string;
    minQuantity: string;
    costPrice: string;
    salePrice: string;
    specifications: string;
    size: string;
    images: string[];  // Changed to array for multiple images
    track_stock: boolean;
}

// =============================================================================
// Constants
// =============================================================================

const DEFAULT_FORM: FormData = {
    name: '',
    itemNumber: '',
    sku: '',
    item_number: '',
    manufacturer: '',
    category_id: '',
    quantity: '',
    minQuantity: '',
    costPrice: '',
    salePrice: '',
    specifications: '',
    size: '',
    images: [],  // Array for multiple images
    track_stock: true,
};

// =============================================================================
// Component
// =============================================================================

const ItemFormModal: React.FC<ItemFormModalProps> = ({
    isOpen,
    onClose,
    onSave,
    initialData
}) => {
    // Context
    const { categories, addCategory, inventory } = useInventory();

    // State
    const [formData, setFormData] = useState<FormData>(DEFAULT_FORM);
    const [nameError, setNameError] = useState('');
    const [showAddCategory, setShowAddCategory] = useState(false);
    const [newCategoryName, setNewCategoryName] = useState('');

    // Refs for keyboard navigation
    const inputRefs = useRef<(HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement | null)[]>([]);
    let fieldIndex = 0;

    // =========================================================================
    // Computed Values - الاقتراحات من المنتجات السابقة
    // =========================================================================

    const suggestions = useMemo(() => {
        const items = inventory || [];
        return {
            names: [...new Set(items.map(i => i.name).filter(Boolean))],
            itemNumbers: [...new Set(items.map(i => (i as any).item_number).filter(Boolean))],
            manufacturers: [...new Set(items.map(i => (i as any).manufacturer).filter(Boolean))],
            sizes: [...new Set(items.map(i => (i as any).size).filter(Boolean))],
        };
    }, [inventory]);

    // =========================================================================
    // Helpers
    // =========================================================================

    const generateNextSKU = useCallback(() => {
        const nextNumber = (inventory?.length || 0) + 1;
        return `SKU-${String(nextNumber).padStart(3, '0')}`;
    }, [inventory]);

    const updateField = (field: keyof FormData, value: string | boolean) => {
        setFormData(prev => ({ ...prev, [field]: value }));

        // Clear name error when typing
        if (field === 'name') {
            setNameError('');
        }
    };

    const validateName = (name: string): boolean => {
        if (!name.trim()) return true; // Empty is handled by submit button

        const existingNames = (inventory || []).map(i => (i.name || '').toLowerCase());
        const isDuplicate = existingNames.includes(name.toLowerCase().trim());

        // Allow same name if editing the same product
        if (initialData && (initialData.name || '').toLowerCase() === name.toLowerCase().trim()) {
            return true;
        }

        if (isDuplicate) {
            setNameError('هذا الاسم موجود مسبقاً');
            return false;
        }

        return true;
    };

    // =========================================================================
    // Keyboard Navigation
    // =========================================================================

    const handleKeyDown = (e: React.KeyboardEvent, currentIndex: number) => {
        if (e.key === 'ArrowDown' || e.key === 'Enter') {
            e.preventDefault();
            const nextIndex = currentIndex + 1;
            inputRefs.current[nextIndex]?.focus();
        } else if (e.key === 'ArrowUp') {
            e.preventDefault();
            const prevIndex = currentIndex - 1;
            if (prevIndex >= 0) {
                inputRefs.current[prevIndex]?.focus();
            }
        }
    };

    // =========================================================================
    // Effects
    // =========================================================================

    useEffect(() => {
        if (!isOpen) return;

        setNameError('');

        if (initialData) {
            setFormData({
                name: initialData.name || '',
                itemNumber: initialData.sku || '',
                sku: initialData.sku || '',
                item_number: (initialData as any).item_number || '',
                manufacturer: (initialData as any).manufacturer || '',
                category_id: initialData.category_id || '',
                quantity: initialData.quantity?.toString() || '',
                minQuantity: initialData.min_quantity?.toString() || '',
                costPrice: initialData.cost_price?.toString() || '',
                salePrice: initialData.sale_price?.toString() || '',
                specifications: initialData.description || '',
                size: (initialData as any).size || '',
                images: initialData.image_url ? [initialData.image_url] : ((initialData as any).images || []),
                track_stock: initialData.track_inventory ?? true,
            });
        } else {
            const autoSKU = generateNextSKU();
            setFormData({ ...DEFAULT_FORM, sku: autoSKU, itemNumber: autoSKU });
        }
    }, [initialData, isOpen, generateNextSKU]);

    // =========================================================================
    // Handlers
    // =========================================================================

    const handleImagesChange = (newImages: string[]) => {
        setFormData(prev => ({ ...prev, images: newImages }));
    };

    const handleAddCategory = async (name: string) => {
        return await addCategory(name);
    };

    const handleQuickAddCategory = async () => {
        if (!newCategoryName.trim()) return;
        const newCat = await addCategory(newCategoryName.trim());
        if (newCat) {
            updateField('category_id', newCat.id);
            setNewCategoryName('');
            setShowAddCategory(false);
        }
    };

    const handleSubmit = async () => {
        // Validate name
        if (!validateName(formData.name)) {
            return;
        }

        const descriptionParts = [
            formData.specifications,
            formData.manufacturer ? `Manufacturer: ${formData.manufacturer}` : '',
            formData.size ? `Size: ${formData.size}` : '',
            formData.item_number ? `Item No: ${formData.item_number}` : ''
        ].filter(Boolean).join('\n');

        const productData = {
            name_ar: formData.name,
            name_en: formData.name, // Optional, but good to have
            sku: formData.itemNumber || formData.sku,
            // item_number, manufacturer, size replaced by description
            category_id: formData.category_id,
            cost_price: parseFloat(formData.costPrice) || 0,
            sale_price: parseFloat(formData.salePrice) || 0,
            description: descriptionParts,
            image_url: formData.images[0] || '',
            // images: removed
            track_inventory: formData.track_stock,
            is_active: true,
            min_quantity: parseFloat(formData.minQuantity) || 0,
        };

        // Pass to parent and wait (parent handles closing)
        await onSave(productData as any);
        // We don't close here anymore, parent does it on success
    };

    // =========================================================================
    // Render
    // =========================================================================

    return (
        <Modal
            isOpen={isOpen}
            onClose={onClose}
            title={initialData ? "تعديل بيانات الصنف" : "إضافة صنف جديد"}
            size="lg"
        >
            <div className="space-y-6">

                {/* ===== Header: صور المنتج + زر إضافة نوع ===== */}
                <div className="flex items-start justify-between gap-4">
                    <MultiImageUpload
                        images={formData.images}
                        onImagesChange={handleImagesChange}
                    />

                    {/* زر إضافة نوع جديد */}
                    <div className="flex-1">
                        {showAddCategory ? (
                            <div className="flex gap-2">
                                <input
                                    type="text"
                                    placeholder="اسم النوع الجديد"
                                    className="flex-1 p-3 rounded-xl border border-primary/30 bg-primary/5 dark:bg-primary/10 dark:text-white font-bold text-xs focus:border-primary outline-none"
                                    value={newCategoryName}
                                    onChange={e => setNewCategoryName(e.target.value)}
                                    autoFocus
                                    onKeyDown={e => {
                                        if (e.key === 'Enter') handleQuickAddCategory();
                                        if (e.key === 'Escape') setShowAddCategory(false);
                                    }}
                                />
                                <button
                                    type="button"
                                    onClick={handleQuickAddCategory}
                                    disabled={!newCategoryName.trim()}
                                    className="px-4 py-3 bg-primary text-white rounded-xl font-bold text-xs hover:bg-primary/90 disabled:opacity-50 transition-colors"
                                >
                                    حفظ
                                </button>
                                <button
                                    type="button"
                                    onClick={() => setShowAddCategory(false)}
                                    className="px-3 py-3 bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-300 rounded-xl font-bold text-xs"
                                >
                                    ✕
                                </button>
                            </div>
                        ) : (
                            <button
                                type="button"
                                onClick={() => setShowAddCategory(true)}
                                className="flex items-center gap-2 px-4 py-3 bg-primary/10 hover:bg-primary/20 text-primary rounded-xl font-bold text-xs transition-colors"
                            >
                                <Plus size={16} />
                                إضافة نوع جديد
                            </button>
                        )}
                    </div>
                </div>

                {/* ===== الحقول الأساسية ===== */}
                <div className="grid grid-cols-1 md:grid-cols-2 gap-4">

                    {/* اسم الصنف - مع التحقق من التكرار */}
                    <SearchableInput
                        label="اسم الصنف"
                        value={formData.name}
                        suggestions={suggestions.names as string[]}
                        onChange={v => {
                            updateField('name', v);
                            validateName(v);
                        }}
                        inputRef={el => { inputRefs.current[fieldIndex] = el; }}
                        onKeyDown={e => handleKeyDown(e, fieldIndex++)}
                        autoFocus
                        error={nameError}
                    />

                    {/* رقم الصنف SKU */}
                    <SearchableInput
                        label="رقم الصنف (SKU)"
                        value={formData.itemNumber}
                        suggestions={[]}
                        onChange={v => { updateField('itemNumber', v); updateField('sku', v); }}
                        inputRef={el => { inputRefs.current[fieldIndex] = el; }}
                        onKeyDown={e => handleKeyDown(e, fieldIndex++)}
                        placeholder="سيتم التوليد تلقائياً"
                        isAutoGenerated
                    />

                    {/* رقم الصنف Item No */}
                    <SearchableInput
                        label="رقم الصنف (Item No)"
                        value={formData.item_number}
                        suggestions={suggestions.itemNumbers}
                        onChange={v => updateField('item_number', v)}
                        inputRef={el => { inputRefs.current[fieldIndex] = el; }}
                        onKeyDown={e => handleKeyDown(e, fieldIndex++)}
                        placeholder="مثال: 100-200"
                    />

                    {/* الماركة */}
                    <SearchableInput
                        label="الشركة الصانعة / الماركة"
                        value={formData.manufacturer}
                        suggestions={suggestions.manufacturers}
                        onChange={v => updateField('manufacturer', v)}
                        inputRef={el => { inputRefs.current[fieldIndex] = el; }}
                        onKeyDown={e => handleKeyDown(e, fieldIndex++)}
                        placeholder="مثال: Toyota, Samsung"
                    />

                    {/* الفئة - قابلة للبحث */}
                    <SearchableCategory
                        categoryId={formData.category_id}
                        categories={categories as any}
                        onCategoryChange={v => updateField('category_id', v)}
                        onAddCategory={handleAddCategory}
                        inputRef={el => { inputRefs.current[fieldIndex] = el; }}
                        onKeyDown={e => handleKeyDown(e, fieldIndex++)}
                    />

                    {/* المقاس */}
                    <SearchableInput
                        label="المقاس"
                        value={formData.size}
                        suggestions={suggestions.sizes}
                        onChange={v => updateField('size', v)}
                        inputRef={el => { inputRefs.current[fieldIndex] = el; }}
                        onKeyDown={e => handleKeyDown(e, fieldIndex++)}
                        placeholder="مثال: XL, 42, 250ml"
                    />
                </div>

                {/* ===== المواصفات ===== */}
                <FormTextarea
                    label="المواصفات"
                    value={formData.specifications}
                    onChange={v => updateField('specifications', v)}
                    inputRef={el => { inputRefs.current[fieldIndex] = el; }}
                    onKeyDown={e => {
                        if (e.ctrlKey && (e.key === 'ArrowDown' || e.key === 'ArrowUp')) {
                            handleKeyDown(e, fieldIndex);
                        }
                        fieldIndex++;
                    }}
                    placeholder="أدخل مواصفات المنتج التفصيلية..."
                />

                {/* ===== الأسعار والكميات ===== */}
                <PricingFields
                    quantity={formData.quantity}
                    costPrice={formData.costPrice}
                    salePrice={formData.salePrice}
                    minQuantity={formData.minQuantity}
                    inputRefs={inputRefs}
                    startIndex={fieldIndex}
                    onChange={(field, value) => updateField(field as keyof FormData, value)}
                    onKeyDown={handleKeyDown}
                />

                {/* ===== زر الحفظ ===== */}
                <Button
                    fullWidth
                    variant="primary"
                    icon={<Save size={18} />}
                    onClick={handleSubmit}
                    disabled={!formData.name || !!nameError}
                >
                    حفظ بيانات الصنف
                </Button>
            </div>
        </Modal>
    );
};

export default ItemFormModal;
