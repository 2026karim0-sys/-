import React, { useState, useRef, useEffect } from 'react';
import { Search, Plus, Tag, X, Factory } from 'lucide-react';
import { Brand } from '../../../types';

interface SearchableBrandProps {
    brandId: string;
    brands: Brand[];
    onBrandChange: (brandId: string) => void;
    onAddBrand?: (name: string) => Promise<Brand | null>; // Optional logic for adding
    inputRef?: React.Ref<HTMLInputElement>;
    onKeyDown?: (e: React.KeyboardEvent) => void;
}

const SearchableBrand: React.FC<SearchableBrandProps> = ({
    brandId,
    brands,
    onBrandChange,
    onAddBrand,
    inputRef,
    onKeyDown
}) => {
    const [searchQuery, setSearchQuery] = useState('');
    const [showDropdown, setShowDropdown] = useState(false);
    const [isAddingNew, setIsAddingNew] = useState(false);
    const [newBrandName, setNewBrandName] = useState('');
    const wrapperRef = useRef<HTMLDivElement>(null);

    const selectedBrand = brands.find(b => b.id === brandId);

    const filteredBrands = searchQuery
        ? brands.filter(b => b.name.toLowerCase().includes(searchQuery.toLowerCase()))
        : brands;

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

    const handleSelectBrand = (brand: Brand) => {
        onBrandChange(brand.id);
        setSearchQuery('');
        setShowDropdown(false);
    };

    const handleSaveNewBrand = async () => {
        if (!newBrandName.trim() || !onAddBrand) return;
        const newBrand = await onAddBrand(newBrandName.trim());
        if (newBrand) {
            onBrandChange(newBrand.id);
            setNewBrandName('');
            setIsAddingNew(false);
            setShowDropdown(false);
        }
    };

    return (
        <div className="space-y-1.5 relative" ref={wrapperRef}>
            <label className="text-[9px] font-black text-gray-400 uppercase">الشركة الصانعة (Brand)</label>

            {isAddingNew ? (
                <div className="flex gap-2">
                    <div className="relative flex-1">
                        <Factory className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-400" size={14} />
                        <input
                            type="text"
                            placeholder="اسم الشركة الجديدة"
                            className="w-full p-3 pl-9 rounded-xl border border-primary/30 bg-primary/5 dark:bg-primary/10 dark:text-white font-bold text-xs focus:border-primary outline-none"
                            value={newBrandName}
                            onChange={e => setNewBrandName(e.target.value)}
                            autoFocus
                            onKeyDown={e => {
                                if (e.key === 'Enter') {
                                    e.preventDefault();
                                    handleSaveNewBrand();
                                } else if (e.key === 'Escape') {
                                    setIsAddingNew(false);
                                }
                            }}
                        />
                    </div>
                    <button
                        type="button"
                        onClick={handleSaveNewBrand}
                        disabled={!newBrandName.trim()}
                        className="px-4 py-3 bg-primary text-white rounded-xl font-bold text-xs hover:bg-primary/90 disabled:opacity-50 transition-colors"
                    >
                        حفظ
                    </button>
                    <button
                        type="button"
                        onClick={() => { setIsAddingNew(false); setNewBrandName(''); }}
                        className="px-3 py-3 bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-300 rounded-xl font-bold text-xs"
                    >
                        ✕
                    </button>
                </div>
            ) : (
                <div className="relative">
                    <Search className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-400" size={14} />
                    <input
                        ref={inputRef as any}
                        type="text"
                        className="w-full p-3 pl-9 pr-10 rounded-xl border border-gray-100 dark:border-gray-800 dark:bg-gray-800 dark:text-white font-bold text-xs focus:ring-2 focus:ring-primary/50 outline-none transition-all"
                        value={showDropdown ? searchQuery : (selectedBrand?.name || '')}
                        onChange={e => {
                            setSearchQuery(e.target.value);
                            setShowDropdown(true);
                        }}
                        onFocus={() => setShowDropdown(true)}
                        onKeyDown={onKeyDown}
                        placeholder="ابحث عن شركة..."
                    />
                    {selectedBrand && !showDropdown && (
                        <button
                            type="button"
                            onClick={() => {
                                onBrandChange('');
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
                    {onAddBrand && (
                        <button
                            type="button"
                            onClick={() => {
                                setIsAddingNew(true);
                                setNewBrandName(searchQuery);
                            }}
                            className="w-full px-3 py-2 text-right text-xs font-bold text-primary hover:bg-primary/10 flex items-center gap-2 border-b border-gray-100 dark:border-gray-700"
                        >
                            <Plus size={14} />
                            إضافة شركة جديدة {searchQuery && `"${searchQuery}"`}
                        </button>
                    )}

                    {filteredBrands.length > 0 ? (
                        filteredBrands.map(brand => (
                            <button
                                key={brand.id}
                                type="button"
                                className={`w-full px-3 py-2 text-right text-xs font-bold hover:bg-primary/10 dark:hover:bg-primary/20 transition-colors ${brand.id === brandId ? 'bg-primary/20 text-primary' : ''}`}
                                onClick={() => handleSelectBrand(brand)}
                            >
                                {brand.name}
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

export default SearchableBrand;
