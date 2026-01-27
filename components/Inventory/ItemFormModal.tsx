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
    const { categories, addCategory, inventory, brands, productTypes } = useInventory();

    // State
    const [formData, setFormData] = useState<FormData & { brand_id: string; type_id: string }>({
        ...DEFAULT_FORM,
        brand_id: '',
        type_id: ''
    });
    const [nameError, setNameError] = useState('');
    const [showAddCategory, setShowAddCategory] = useState(false);
    const [newCategoryName, setNewCategoryName] = useState('');

    // Refs for keyboard navigation
    const inputRefs = useRef<(HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement | null)[]>([]);
    let fieldIndex = 0;

    // =========================================================================
    // Computed Values
    // =========================================================================

    const suggestions = useMemo(() => {
        const items = inventory || [];
        return {
            names: [...new Set(items.map(i => i.name).filter(Boolean))],
            itemNumbers: [...new Set(items.map(i => (i as any).itemNumber).filter(Boolean))], // Updated to itemNumber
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

    const updateField = (field: string, value: string | boolean) => {
        setFormData(prev => ({ ...prev, [field]: value }));

        if (field === 'name') {
            setNameError('');
        }
    };

    const validateName = (name: string): boolean => {
        if (!name.trim()) return true;

        const existingNames = (inventory || []).map(i => (i.name || '').toLowerCase());
        const isDuplicate = existingNames.includes(name.toLowerCase().trim());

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
    // Effects
    // =========================================================================

    useEffect(() => {
        if (!isOpen) return;

        setNameError('');

        if (initialData) {
            setFormData({
                name: initialData.name || '',
                itemNumber: initialData.part_number || initialData.itemNumber || '', // Prefer part_number
                sku: initialData.sku || '',
                item_number: '', // Deprecated in UI in favor of itemNumber (Part Number)
                manufacturer: initialData.manufacturer || '',
                category_id: (initialData as any).category_id || '', // Need to map back from category name if possible, or use ID if available
                brand_id: initialData.brand_id || '',
                type_id: initialData.type_id || '',
                quantity: initialData.quantity?.toString() || '',
                minQuantity: initialData.minQuantity?.toString() || '',
                costPrice: initialData.costPrice?.toString() || '',
                salePrice: initialData.salePrice?.toString() || '',
                specifications: initialData.specifications || '',
                size: initialData.size || '',
                images: initialData.images || [],
                track_stock: true,
            });
        } else {
            const autoSKU = generateNextSKU();
            setFormData({
                ...DEFAULT_FORM,
                sku: autoSKU,
                itemNumber: '', // Empty for new part number
                brand_id: '',
                type_id: ''
            });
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

    const handleKeyDown = (e: React.KeyboardEvent, index: number) => {
        if (e.key === 'Enter') {
            e.preventDefault();
            const nextInput = inputRefs.current[index + 1];
            if (nextInput) {
                nextInput.focus();
            }
        }
    };

    const handleSubmit = async () => {
        if (!validateName(formData.name)) return;

        // Auto-generate Part Number if empty
        const finalPartNumber = formData.itemNumber || formData.sku;

        const productData = {
            name: formData.name,
            name_ar: formData.name,
            sku: formData.sku,
            itemNumber: finalPartNumber, // Sent as part_number
            part_number: finalPartNumber,

            category_id: formData.category_id,
            brand_id: formData.brand_id,
            type_id: formData.type_id,

            cost_price: parseFloat(formData.costPrice) || 0,
            sale_price: parseFloat(formData.salePrice) || 0,

            specifications_json: {
                size: formData.size,
                description: formData.specifications
                // Can add more dynamic specs here later
            },
            description: formData.specifications, // Legacy fallback

            image_url: formData.images[0] || '',
            track_inventory: formData.track_stock,
            min_quantity: parseFloat(formData.minQuantity) || 0,
        };

        await onSave(productData as any);
    };

    // =========================================================================
    // Render
    // =========================================================================

    return (
        <Modal
            isOpen={isOpen}
            onClose={onClose}
            title={initialData ? "تعديل بيانات الصنف" : "إضافة صنف جديد (قطع غيار)"}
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
                                إضافة فئة جديدة
                            </button>
                        )}
                    </div>
                </div>

                {/* ===== الحقول الأساسية ===== */}
                <div className="grid grid-cols-1 md:grid-cols-2 gap-4">

                    {/* رقم القطعة (Part Number) - أهم حقل */}
                    <div className="col-span-2">
                        <SearchableInput
                            label="رقم القطعة (Part Number)"
                            value={formData.itemNumber}
                            suggestions={suggestions.itemNumbers} // Now suggests Part Numbers
                            onChange={v => updateField('itemNumber', v)}
                            inputRef={el => { inputRefs.current[fieldIndex] = el; }}
                            onKeyDown={e => handleKeyDown(e, fieldIndex++)}
                            placeholder="رقم القطعة المصنعي (مثال: 123-456-789)"
                            autoFocus
                        />
                    </div>

                    {/* اسم الصنف */}
                    <SearchableInput
                        label="اسم القطعة / الوصف المختصر"
                        value={formData.name}
                        suggestions={suggestions.names as string[]}
                        onChange={v => {
                            updateField('name', v);
                            validateName(v);
                        }}
                        inputRef={el => { inputRefs.current[fieldIndex] = el; }}
                        onKeyDown={e => handleKeyDown(e, fieldIndex++)}
                        error={nameError}
                    />

                    {/* رقم الصنف SKU (Auto) */}
                    <SearchableInput
                        label="الكود الداخلي (SKU)"
                        value={formData.sku}
                        suggestions={[]}
                        onChange={v => updateField('sku', v)}
                        inputRef={el => { inputRefs.current[fieldIndex] = el; }}
                        onKeyDown={e => handleKeyDown(e, fieldIndex++)}
                        placeholder="تلقائي"
                        isAutoGenerated
                    />

                    {/* الشركة الصانعة (Brand) - تحويل إلى Select */}
                    <div>
                        <label className="text-[9px] font-black text-gray-400 uppercase mb-1 block">الشركة الصانعة (Brand)</label>
                        <select
                            className="w-full p-3 rounded-xl border border-gray-100 dark:border-gray-800 dark:bg-gray-800 dark:text-white font-bold text-xs focus:ring-2 focus:ring-primary/50 outline-none"
                            value={formData.brand_id}
                            onChange={(e) => updateField('brand_id', e.target.value)}
                        >
                            <option value="">اختر الشركة الصانعة</option>
                            {brands.map(b => (
                                <option key={b.id} value={b.id}>{b.name}</option>
                            ))}
                        </select>
                        {/* Fallback for adding new brand later if needed */}
                    </div>

                    {/* نوع المنتج (Product Type) */}
                    <div>
                        <label className="text-[9px] font-black text-gray-400 uppercase mb-1 block">نوع المنتج</label>
                        <select
                            className="w-full p-3 rounded-xl border border-gray-100 dark:border-gray-800 dark:bg-gray-800 dark:text-white font-bold text-xs focus:ring-2 focus:ring-primary/50 outline-none"
                            value={formData.type_id}
                            onChange={(e) => updateField('type_id', e.target.value)}
                        >
                            <option value="">اختر النوع (بطارية، زيت...)</option>
                            {productTypes.map(t => (
                                <option key={t.id} value={t.id}>{t.name}</option>
                            ))}
                        </select>
                    </div>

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
                        label="المقاس / الحجم"
                        value={formData.size}
                        suggestions={suggestions.sizes}
                        onChange={v => updateField('size', v)}
                        inputRef={el => { inputRefs.current[fieldIndex] = el; }}
                        onKeyDown={e => handleKeyDown(e, fieldIndex++)}
                        placeholder="مثال: 60Ah, 5W-30"
                    />
                </div>

                {/* ===== المواصفات ===== */}
                <FormTextarea
                    label="المواصفات الفنية / ملاحظات"
                    value={formData.specifications}
                    onChange={v => updateField('specifications', v)}
                    inputRef={el => { inputRefs.current[fieldIndex] = el; }}
                    onKeyDown={e => {
                        // Simple bypass for legacy handler signature mismatch in strict mode
                        if (e.ctrlKey) handleKeyDown(e, fieldIndex);
                        fieldIndex++;
                    }}
                    placeholder="الفولت، الأمبير، المادة، أي تفاصيل فنية أخرى..."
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
                    onKeyDown={e => handleKeyDown(e, 0)} // Reset cycle or pass dummy index
                />

                {/* ===== زر الحفظ ===== */}
                <Button
                    fullWidth
                    variant="primary"
                    icon={<Save size={18} />}
                    onClick={handleSubmit}
                    disabled={!formData.name || !!nameError}
                >
                    حفظ المنتج
                </Button>
            </div>
        </Modal>
    );
};

export default ItemFormModal;
