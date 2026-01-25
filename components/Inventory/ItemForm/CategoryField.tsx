import React from 'react';
import { Plus, Tag } from 'lucide-react';

interface CategoryFieldProps {
    categoryId: string;
    categories: { id: string; name: string }[];
    showNewCategory: boolean;
    newCategoryName: string;
    inputRef: React.Ref<HTMLSelectElement>;
    onCategoryChange: (categoryId: string) => void;
    onToggleNewCategory: () => void;
    onNewCategoryNameChange: (name: string) => void;
    onSaveNewCategory: () => Promise<void>;
    onCancelNewCategory: () => void;
    onKeyDown: (e: React.KeyboardEvent) => void;
}

const CategoryField: React.FC<CategoryFieldProps> = ({
    categoryId,
    categories,
    showNewCategory,
    newCategoryName,
    inputRef,
    onCategoryChange,
    onToggleNewCategory,
    onNewCategoryNameChange,
    onSaveNewCategory,
    onCancelNewCategory,
    onKeyDown
}) => {
    return (
        <div className="space-y-1.5">
            <div className="flex items-center justify-between">
                <label className="text-[9px] font-black text-gray-400 uppercase">نوع الصنف</label>
                <button
                    type="button"
                    onClick={onToggleNewCategory}
                    className="flex items-center gap-1 text-[9px] font-bold text-primary hover:text-primary/80 transition-colors"
                >
                    <Plus size={12} />
                    إضافة نوع جديد
                </button>
            </div>

            {showNewCategory ? (
                <div className="flex gap-2">
                    <div className="relative flex-1">
                        <Tag className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-400" size={14} />
                        <input
                            type="text"
                            placeholder="اسم النوع الجديد"
                            className="w-full p-3 pl-9 rounded-xl border border-primary/30 bg-primary/5 dark:bg-primary/10 dark:text-white font-bold text-xs focus:border-primary outline-none"
                            value={newCategoryName}
                            onChange={e => onNewCategoryNameChange(e.target.value)}
                            autoFocus
                        />
                    </div>
                    <button
                        type="button"
                        onClick={onSaveNewCategory}
                        disabled={!newCategoryName.trim()}
                        className="px-4 py-3 bg-primary text-white rounded-xl font-bold text-xs hover:bg-primary/90 disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
                    >
                        حفظ
                    </button>
                    <button
                        type="button"
                        onClick={onCancelNewCategory}
                        className="px-3 py-3 bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-300 rounded-xl font-bold text-xs hover:bg-gray-200 dark:hover:bg-gray-600 transition-colors"
                    >
                        ✕
                    </button>
                </div>
            ) : (
                <select
                    ref={inputRef}
                    className="w-full p-3 rounded-xl border border-gray-100 dark:border-gray-800 dark:bg-gray-800 dark:text-white font-bold text-xs focus:ring-2 focus:ring-primary/50 outline-none transition-all"
                    value={categoryId}
                    onChange={e => onCategoryChange(e.target.value)}
                    onKeyDown={onKeyDown}
                >
                    <option value="">-- اختر الفئة --</option>
                    {categories.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
                </select>
            )}
        </div>
    );
};

export default CategoryField;
