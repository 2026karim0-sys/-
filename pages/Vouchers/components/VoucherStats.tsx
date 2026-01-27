/**
 * إحصائيات السندات - VoucherStats Component
 */

import React from 'react';
import { ArrowDownCircle, ArrowUpCircle, Receipt } from 'lucide-react';

interface VoucherStatsProps {
    theme: string;
    isHidden: boolean;
    getTotalReceipts: (currency: string) => number;
    getTotalPayments: (currency: string) => number;
    receiptCount: number;
    paymentCount: number;
    activeFilter: 'ALL' | 'SAR' | 'YER' | 'OMR';
    onFilterChange: (filter: 'ALL' | 'SAR' | 'YER' | 'OMR') => void;
}

const VoucherStats: React.FC<VoucherStatsProps> = ({
    theme,
    isHidden,
    getTotalReceipts,
    getTotalPayments,
    receiptCount,
    paymentCount,
    activeFilter,
    onFilterChange
}) => {
    const getCardStyle = (filter: string) => `p-5 rounded-2xl border cursor-pointer transition-all duration-200 ${activeFilter === filter
            ? 'ring-2 ring-blue-500 scale-[1.02] shadow-md'
            : 'hover:scale-[1.01] hover:shadow-sm'
        }`;

    // Common Colors
    const sarColor = theme === 'light' ? 'bg-white border-emerald-200' : 'bg-emerald-900/20 border-emerald-800/30';
    const yerColor = theme === 'light' ? 'bg-white border-blue-200' : 'bg-blue-900/20 border-blue-800/30';
    const omrColor = theme === 'light' ? 'bg-white border-purple-200' : 'bg-purple-900/20 border-purple-800/30';

    return (
        <div className="grid grid-cols-2 lg:grid-cols-4 xl:grid-cols-6 gap-3 sm:gap-4">
            {/* 1. Receipts SAR */}
            <div onClick={() => onFilterChange('SAR')} className={`${getCardStyle('SAR')} ${sarColor}`}>
                <div className="flex items-center gap-3 mb-2">
                    <ArrowDownCircle className="text-emerald-500" size={20} />
                    <span className={`text-xs font-bold ${theme === 'light' ? 'text-emerald-600' : 'text-emerald-400'}`}>مقبوضات (SAR)</span>
                </div>
                <p className={`text-xl font-black ${theme === 'light' ? 'text-emerald-900' : 'text-emerald-100'} ${isHidden ? 'blur-sm select-none' : ''}`}>
                    {isHidden ? '••••••' : getTotalReceipts('SAR').toLocaleString()}
                </p>
            </div>

            {/* 2. Payments SAR */}
            <div onClick={() => onFilterChange('SAR')} className={`${getCardStyle('SAR')} ${theme === 'light' ? 'bg-white border-rose-200' : 'bg-rose-900/20 border-rose-800/30'}`}>
                <div className="flex items-center gap-3 mb-2">
                    <ArrowUpCircle className="text-rose-500" size={20} />
                    <span className={`text-xs font-bold ${theme === 'light' ? 'text-rose-600' : 'text-rose-400'}`}>مدفوعات (SAR)</span>
                </div>
                <p className={`text-xl font-black ${theme === 'light' ? 'text-rose-900' : 'text-rose-100'} ${isHidden ? 'blur-sm select-none' : ''}`}>
                    {isHidden ? '••••••' : getTotalPayments('SAR').toLocaleString()}
                </p>
            </div>

            {/* 3. Receipts YER */}
            <div onClick={() => onFilterChange('YER')} className={`${getCardStyle('YER')} ${yerColor}`}>
                <div className="flex items-center gap-3 mb-2">
                    <ArrowDownCircle className="text-blue-500" size={20} />
                    <span className={`text-xs font-bold ${theme === 'light' ? 'text-blue-600' : 'text-blue-400'}`}>مقبوضات (YER)</span>
                </div>
                <p className={`text-xl font-black ${theme === 'light' ? 'text-blue-900' : 'text-blue-100'} ${isHidden ? 'blur-sm select-none' : ''}`}>
                    {isHidden ? '••••••' : getTotalReceipts('YER').toLocaleString()}
                </p>
            </div>

            {/* 4. Payments YER */}
            <div onClick={() => onFilterChange('YER')} className={`${getCardStyle('YER')} ${theme === 'light' ? 'bg-white border-cyan-200' : 'bg-cyan-900/20 border-cyan-800/30'}`}>
                <div className="flex items-center gap-3 mb-2">
                    <ArrowUpCircle className="text-cyan-500" size={20} />
                    <span className={`text-xs font-bold ${theme === 'light' ? 'text-cyan-600' : 'text-cyan-400'}`}>مدفوعات (YER)</span>
                </div>
                <p className={`text-xl font-black ${theme === 'light' ? 'text-cyan-900' : 'text-cyan-100'} ${isHidden ? 'blur-sm select-none' : ''}`}>
                    {isHidden ? '••••••' : getTotalPayments('YER').toLocaleString()}
                </p>
            </div>

            {/* 5. Payments OMR (Added) */}
            <div onClick={() => onFilterChange('OMR')} className={`${getCardStyle('OMR')} ${omrColor}`}>
                <div className="flex items-center gap-3 mb-2">
                    <Receipt className="text-purple-500" size={20} />
                    <span className={`text-xs font-bold ${theme === 'light' ? 'text-purple-600' : 'text-purple-400'}`}>إجمالي (OMR)</span>
                </div>
                <div className="flex flex-col">
                    <span className="text-[10px] opacity-70">م: {getTotalPayments('OMR').toLocaleString()} | ق: {getTotalReceipts('OMR').toLocaleString()}</span>
                </div>
            </div>

            {/* 6. Count */}
            <div onClick={() => onFilterChange('ALL')} className={`${getCardStyle('ALL')} ${theme === 'light' ? 'bg-white border-amber-200' : 'bg-amber-900/20 border-amber-800/30'}`}>
                <div className="flex items-center gap-3 mb-2">
                    <Receipt className="text-amber-500" size={20} />
                    <span className={`text-xs font-bold ${theme === 'light' ? 'text-amber-600' : 'text-amber-400'}`}>العدد الكلي</span>
                </div>
                <p className={`text-2xl font-black ${theme === 'light' ? 'text-amber-900' : 'text-amber-100'}`}>
                    {receiptCount + paymentCount}
                </p>
            </div>
        </div>
    );
};

export default VoucherStats;
