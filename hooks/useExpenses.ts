
import { useMemo, useState } from 'react';
import { useApp } from '../context/AppContext';
import { useFinance } from '../context/FinanceContext';
import { Expense } from '../types';

export const useExpenses = () => {
  const { showNotification, exportData } = useApp();
  const { expenses, deleteExpense, addExpense } = useFinance();
  const [searchQuery, setSearchQuery] = useState('');
  const [activeFilter, setActiveFilter] = useState<'ALL' | 'SAR' | 'YER' | 'OMR' | 'PENDING'>('ALL');

  const stats = useMemo(() => {
    // Filter for SAR specifically (or default)
    const sarExpenses = expenses.filter(e => !e.currency || e.currency === 'SAR' || e.currency === 'ر.س');

    const totalThisMonth = sarExpenses.reduce((sum, e) => sum + e.total, 0);
    const pendingTotal = sarExpenses.filter(e => e.status === 'pending').reduce((sum, e) => sum + e.total, 0);

    const catTotals = expenses.reduce((acc, e) => {
      acc[e.category] = (acc[e.category] || 0) + e.total;
      return acc;
    }, {} as Record<string, number>);

    const topCategory = Object.entries(catTotals).sort((a, b) => (b[1] as number) - (a[1] as number))[0]?.[0] || 'لا يوجد';

    const totalYER = expenses
      .filter(e => e.currency === 'YER' || e.currency === 'ر.ي')
      .reduce((sum, e) => sum + e.total, 0);

    const totalOMR = expenses
      .filter(e => e.currency === 'OMR' || e.currency === 'ر.ع')
      .reduce((sum, e) => sum + e.total, 0);

    return {
      totalThisMonth,
      pendingTotal,
      topCategory,
      expenseCount: expenses.length,
      totalYER,
      totalOMR
    };
  }, [expenses]);

  const filteredExpenses = useMemo(() => {
    let result = expenses;

    // 1. Apply active filter (from cards)
    if (activeFilter === 'SAR') {
      result = result.filter(e => !e.currency || e.currency === 'SAR' || e.currency === 'ر.س');
    } else if (activeFilter === 'YER') {
      result = result.filter(e => e.currency === 'YER' || e.currency === 'ر.ي');
    } else if (activeFilter === 'OMR') {
      result = result.filter(e => e.currency === 'OMR' || e.currency === 'ر.ع');
    } else if (activeFilter === 'PENDING') {
      result = result.filter(e => e.status === 'pending');
    }

    // 2. Apply search query
    const q = searchQuery.toLowerCase();
    return result.filter(e =>
      e.description.toLowerCase().includes(q) ||
      e.expenseNumber.toLowerCase().includes(q) ||
      e.category.toLowerCase().includes(q)
    );
  }, [expenses, searchQuery, activeFilter]);

  const handleDelete = (id: string) => {
    if (window.confirm('هل أنت متأكد من حذف هذا السجل المالي؟')) {
      deleteExpense(id);
      showNotification('تم حذف سجل المصروف بنجاح', 'info');
    }
  };

  return {
    stats,
    filteredExpenses,
    searchQuery,
    setSearchQuery,
    handleDelete,
    addExpense,
    exportData,
    showNotification,
    activeFilter,
    setActiveFilter
  };
};
