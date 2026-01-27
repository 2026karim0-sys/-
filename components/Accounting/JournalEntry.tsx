import React from 'react';
import VirtualDataGrid from '../Grid/VirtualDataGrid';
import { useAccountingSafe } from '../../context/AccountingContext';
import { useApp } from '../../context/AppContext';

const JournalEntry: React.FC = () => {
    const { t } = useApp();
    const { journalEntries, loading } = useAccountingSafe();

    // Map journal entries to grid format
    const gridData = journalEntries.map(entry => ({
        id: entry.id,
        date: entry.entry_date,
        entryNumber: entry.entry_number,
        description: entry.description || '',
        account: entry.lines?.[0]?.account?.name || entry.lines?.[0]?.account?.code || '—',
        debit: entry.total_debit || 0,
        credit: entry.total_credit || 0,
        currency: 'SAR',
        amount: entry.total_debit || entry.total_credit || 0,
        status: entry.status,
        isAuto: entry.is_auto
    }));

    const columns = [
        { key: 'entryNumber', label: 'رقم القيد', width: 120 },
        { key: 'date', label: t('date'), width: 120 },
        { key: 'description', label: t('description'), width: 300 },
        {
            key: 'debit',
            label: 'مدين',
            type: 'number' as const,
            width: 140,
            render: (row: any) => (
                <div className="font-mono font-bold tabular-nums text-emerald-600 dark:text-emerald-400">
                    {row.debit > 0 ? row.debit.toLocaleString() : '—'}
                </div>
            )
        },
        {
            key: 'credit',
            label: 'دائن',
            type: 'number' as const,
            width: 140,
            render: (row: any) => (
                <div className="font-mono font-bold tabular-nums text-rose-600 dark:text-rose-400">
                    {row.credit > 0 ? row.credit.toLocaleString() : '—'}
                </div>
            )
        },
        {
            key: 'status',
            label: 'الحالة',
            width: 120,
            render: (row: any) => (
                <span className={`px-2 py-1 rounded text-[10px] font-black pointer-events-none ${row.status === 'posted'
                        ? 'bg-emerald-50 text-emerald-700 dark:bg-emerald-900/20 dark:text-emerald-400'
                        : 'bg-orange-50 text-orange-700 dark:bg-orange-900/20 dark:text-orange-400'
                    }`}>
                    {row.status === 'posted' ? 'مرحل' : 'مسودة'}
                </span>
            )
        },
        {
            key: 'isAuto',
            label: 'نوع',
            width: 80,
            render: (row: any) => (
                <span className={`text-[9px] font-bold ${row.isAuto ? 'text-blue-500' : 'text-slate-400'}`}>
                    {row.isAuto ? 'آلي' : 'يدوي'}
                </span>
            )
        }
    ];

    if (loading) {
        return (
            <div className="h-[calc(100vh-300px)] min-h-[500px] flex items-center justify-center">
                <div className="animate-spin w-8 h-8 border-2 border-blue-500 border-t-transparent rounded-full"></div>
            </div>
        );
    }

    return (
        <div className="h-[calc(100vh-300px)] min-h-[500px]">
            <VirtualDataGrid
                title={`سجل القيود اليومية (${journalEntries.length} قيد)`}
                columns={columns}
                data={gridData}
            />
        </div>
    );
};

export default JournalEntry;

