/**
 * SearchableCategory - حقل اختيار الفئة مع البحث
 * يمكن البحث في الفئات الموجودة أو إضافة فئة جديدة
 */

import React, { useState, useRef, useEffect } from 'react';
import { Search, Plus, Tag, X } from 'lucide-react';

interface Category {
    id: string;
    name: string;
}

interface SearchableCategoryProps {
    categoryId: string;
    categories: Category[];
    onCategoryChange: (categoryId: string) => void;
    onAddCategory: (name: string) => Promise<Category | null>;
    inputRef?: React.Ref<HTMLInputElement>;
    onKeyDown?: (e: React.KeyboardEvent) => void;
}

const SearchableCategory: React.FC<SearchableCategoryProps> = ({
    categoryId,
    categories,
    onCategoryChange,
    onAddCategory,
    inputRef,
    onKeyDown
}) => {
    const [searchQuery, setSearchQuery] = useState('');
    const [showDropdown, setShowDropdown] = useState(false);
    const [isAddingNew, setIsAddingNew] = useState(false);
    const [newCategoryName, setNewCategoryName] = useState('');
    const wrapperRef = useRef<HTMLDivElement>(null);

    // Get selected category name
    const selectedCategory = categories.find(c => c.id === categoryId);

    // Filter categories based on search
    const filteredCategories = searchQuery
        ? categories.filter(c => c.name.toLowerCase().includes(searchQuery.toLowerCase()))
        : categories;

    // Close dropdown when clicking outside
    useEffect(() => {
        const handleClickOutside = (event: MouseEvent) => {
            if (wrapperRef.current && !wrapperRef.current.contains(event.target as Node)) {
                setShowDropdown(false);
                setIsAddingNew(false);
            }
        };
        document.addEventListener('mousedown', handleClickOutside);
        return () => document.removeEventListener('mousedown', handleClickOutside);
    }, []);

    const handleSelectCategory = (cat: Category) => {
        onCategoryChange(cat.id);
        setSearchQuery('');
        setShowDropdown(false);
    };

    const handleSaveNewCategory = async () => {
        if (!newCategoryName.trim()) return;
        const newCat = await onAddCategory(newCategoryName.trim());
        if (newCat) {
            onCategoryChange(newCat.id);
            setNewCategoryName('');
            setIsAddingNew(false);
            setShowDropdown(false);
        }
    };

    return (
        <div className="space-y-1.5 relative" ref={wrapperRef}>
            <label className="text-[9px] font-black text-gray-400 uppercase">نوع الصنف</label>

            {isAddingNew ? (
                // Add new category form
                <div className="flex gap-2">
                    <div className="relative flex-1">
                        <Tag className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-400" size={14} />
                        <input
                            type="text"
                            placeholder="اسم النوع الجديد"
                            className="w-full p-3 pl-9 rounded-xl border border-primary/30 bg-primary/5 dark:bg-primary/10 dark:text-white font-bold text-xs focus:border-primary outline-none"
                            value={newCategoryName}
                            onChange={e => setNewCategoryName(e.target.value)}
                            autoFocus
                            onKeyDown={e => {
                                if (e.key === 'Enter') {
                                    e.preventDefault();
                                    handleSaveNewCategory();
                                } else if (e.key === 'Escape') {
                                    setIsAddingNew(false);
                                }
                            }}
                        />
                    </div>
                    <button
                        type="button"
                        onClick={handleSaveNewCategory}
                        disabled={!newCategoryName.trim()}
                        className="px-4 py-3 bg-primary text-white rounded-xl font-bold text-xs hover:bg-primary/90 disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
                    >
                        حفظ
                    </button>
                    <button
                        type="button"
                        onClick={() => { setIsAddingNew(false); setNewCategoryName(''); }}
                        className="px-3 py-3 bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-300 rounded-xl font-bold text-xs hover:bg-gray-200 dark:hover:bg-gray-600 transition-colors"
                    >
                        ✕
                    </button>
                </div>
            ) : (
                // Search input
                <div className="relative">
                    <Search className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-400" size={14} />
                    <input
                        ref={inputRef as any}
                        type="text"
                        className="w-full p-3 pl-9 pr-10 rounded-xl border border-gray-100 dark:border-gray-800 dark:bg-gray-800 dark:text-white font-bold text-xs focus:ring-2 focus:ring-primary/50 outline-none transition-all"
                        value={showDropdown ? searchQuery : (selectedCategory?.name || '')}
                        onChange={e => {
                            setSearchQuery(e.target.value);
                            setShowDropdown(true);
                        }}
                        onFocus={() => setShowDropdown(true)}
                        onKeyDown={onKeyDown}
                        placeholder="ابحث عن نوع..."
                    />
                    {selectedCategory && !showDropdown && (
                        <button
                            type="button"
                            onClick={() => {
                                onCategoryChange('');
                                setSearchQuery('');
                            }}
                            className="absolute right-3 top-1/2 -translate-y-1/2 text-gray-400 hover:text-rose-500 transition-colors"
                        >
                            <X size={14} />
                        </button>
                    )}
                </div>
            )}

            {/* Dropdown */}
            {showDropdown && !isAddingNew && (
                <div className="absolute z-50 w-full mt-1 bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-xl shadow-lg max-h-48 overflow-y-auto">
                    {/* Add new button */}
                    <button
                        type="button"
                        onClick={() => {
                            setIsAddingNew(true);
                            setNewCategoryName(searchQuery);
                        }}
                        className="w-full px-3 py-2 text-right text-xs font-bold text-primary hover:bg-primary/10 flex items-center gap-2 border-b border-gray-100 dark:border-gray-700"
                    >
                        <Plus size={14} />
                        إضافة نوع جديد {searchQuery && `"${searchQuery}"`}
                    </button>

                    {/* Categories list */}
                    {filteredCategories.length > 0 ? (
                        filteredCategories.map(cat => (
                            <button
                                key={cat.id}
                                type="button"
                                className={`w-full px-3 py-2 text-right text-xs font-bold hover:bg-primary/10 dark:hover:bg-primary/20 transition-colors ${cat.id === categoryId ? 'bg-primary/20 text-primary' : ''
                                    }`}
                                onClick={() => handleSelectCategory(cat)}
                            >
                                {cat.name}
                            </button>
                        ))
                    ) : (
                        <div className="px-3 py-2 text-center text-xs text-gray-400">
                            لا توجد نتائج
                        </div>
                    )}
                </div>
            )}
        </div>
    );
};

export default SearchableCategory;
