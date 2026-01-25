import React from 'react';

interface PricingFieldsProps {
    quantity: string;
    costPrice: string;
    salePrice: string;
    minQuantity: string;
    inputRefs: React.MutableRefObject<(HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement | null)[]>;
    startIndex: number;
    onChange: (field: string, value: string) => void;
    onKeyDown: (e: React.KeyboardEvent, index: number) => void;
}

const PricingFields: React.FC<PricingFieldsProps> = ({
    quantity,
    costPrice,
    salePrice,
    minQuantity,
    inputRefs,
    startIndex,
    onChange,
    onKeyDown
}) => {
    let idx = startIndex;

    return (
        <div className="p-4 bg-slate-50 dark:bg-slate-900 border border-slate-100 dark:border-slate-800 rounded-xl grid grid-cols-2 md:grid-cols-4 gap-4">
            {/* الكمية الافتتاحية */}
            <div className="space-y-1.5">
                <label className="text-[9px] font-black text-slate-400 uppercase">الكمية الافتتاحية</label>
                <input
                    ref={el => { inputRefs.current[idx] = el; }}
                    type="number"
                    className="w-full p-2 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-lg text-center font-black focus:ring-2 focus:ring-primary/50 outline-none transition-all"
                    value={quantity}
                    onChange={e => onChange('quantity', e.target.value)}
                    onKeyDown={e => onKeyDown(e, idx++)}
                    placeholder=""
                />
            </div>

            {/* سعر التكلفة */}
            <div className="space-y-1.5">
                <label className="text-[9px] font-black text-slate-400 uppercase">سعر التكلفة</label>
                <input
                    ref={el => { inputRefs.current[idx] = el; }}
                    type="number"
                    className="w-full p-2 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-lg text-center font-black text-rose-600 focus:ring-2 focus:ring-primary/50 outline-none transition-all"
                    value={costPrice}
                    onChange={e => onChange('costPrice', e.target.value)}
                    onKeyDown={e => onKeyDown(e, idx++)}
                    placeholder=""
                />
            </div>

            {/* سعر البيع */}
            <div className="space-y-1.5">
                <label className="text-[9px] font-black text-slate-400 uppercase">سعر البيع</label>
                <input
                    ref={el => { inputRefs.current[idx] = el; }}
                    type="number"
                    className="w-full p-2 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-lg text-center font-black text-emerald-600 focus:ring-2 focus:ring-primary/50 outline-none transition-all"
                    value={salePrice}
                    onChange={e => onChange('salePrice', e.target.value)}
                    onKeyDown={e => onKeyDown(e, idx++)}
                    placeholder=""
                />
            </div>

            {/* حد الطلب الآمن */}
            <div className="space-y-1.5">
                <label className="text-[9px] font-black text-slate-400 uppercase">حد الطلب الآمن</label>
                <input
                    ref={el => { inputRefs.current[idx] = el; }}
                    type="number"
                    className="w-full p-2 bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-lg text-center font-black focus:ring-2 focus:ring-primary/50 outline-none transition-all"
                    value={minQuantity}
                    onChange={e => onChange('minQuantity', e.target.value)}
                    onKeyDown={e => onKeyDown(e, idx++)}
                    placeholder=""
                />
            </div>
        </div>
    );
};

export default PricingFields;
