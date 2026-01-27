
import React from 'react';
import StatsCard from '../UI/StatsCard';
import { CreditCard, Wallet, AlertCircle, PieChart } from 'lucide-react';

interface ExpenseStatsProps {
  stats: {
    totalThisMonth: number;
    pendingTotal: number;
    topCategory: string;
    expenseCount: number;
    totalYER?: number;
    totalOMR?: number;
  };
  activeFilter: string;
  onFilterChange: (filter: 'ALL' | 'SAR' | 'YER' | 'OMR' | 'PENDING') => void;
}

const ExpenseStats: React.FC<ExpenseStatsProps> = ({ stats, activeFilter, onFilterChange }) => {
  const getCardStyle = (filter: string) => `cursor-pointer transition-all duration-200 ${activeFilter === filter ? 'ring-2 ring-blue-500 scale-[1.02] shadow-md' : 'hover:scale-[1.01] hover:shadow-sm'}`;

  return (
    <div className="grid grid-cols-2 lg:grid-cols-3 xl:grid-cols-6 gap-4 animate-in fade-in duration-500">
      <div onClick={() => onFilterChange('SAR')} className={getCardStyle('SAR')}>
        <StatsCard
          label="إجمالي (SAR)"
          value={stats.totalThisMonth.toLocaleString()}
          icon={CreditCard}
          color="text-rose-600"
          bg="bg-rose-50 dark:bg-rose-900/20"
          currency="ر.س"
        />
      </div>
      <div onClick={() => onFilterChange('YER')} className={getCardStyle('YER')}>
        <StatsCard
          label="ريال يمني (YER)"
          value={(stats.totalYER || 0).toLocaleString()}
          icon={Wallet}
          color="text-emerald-600"
          bg="bg-emerald-50 dark:bg-emerald-900/20"
          currency="ر.ي"
        />
      </div>
      <div onClick={() => onFilterChange('OMR')} className={getCardStyle('OMR')}>
        <StatsCard
          label="ريال عماني (OMR)"
          value={(stats.totalOMR || 0).toLocaleString()}
          icon={Wallet}
          color="text-purple-600"
          bg="bg-purple-50 dark:bg-purple-900/20"
          currency="ر.ع"
        />
      </div>
      <div onClick={() => onFilterChange('PENDING')} className={getCardStyle('PENDING')}>
        <StatsCard
          label="مصاريف غير مسددة"
          value={stats.pendingTotal.toLocaleString()}
          icon={AlertCircle}
          color="text-amber-600"
          bg="bg-amber-50 dark:bg-amber-900/20"
          currency="ر.س"
        />
      </div>
      <div className="cursor-default">
        <StatsCard
          label="التصنيف الأكثر إنفاقاً"
          value={stats.topCategory}
          icon={PieChart}
          color="text-indigo-600"
          bg="bg-indigo-50 dark:bg-indigo-900/20"
          showCurrency={false}
        />
      </div>
      <div onClick={() => onFilterChange('ALL')} className={getCardStyle('ALL')}>
        <StatsCard
          label="عدد سندات الصرف"
          value={stats.expenseCount.toString()}
          icon={Wallet}
          color="text-blue-600"
          bg="bg-blue-50 dark:bg-blue-900/20"
          showCurrency={false}
        />
      </div>
    </div>
  );
};

export default ExpenseStats;
