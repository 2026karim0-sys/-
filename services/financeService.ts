
import { FinancialEntry, JournalLine, Expense, Sale, Purchase } from '../types';
import { AccountsSummary, LedgerEntry } from '../types/accounts';

/**
 * FinanceService: المركز الرئيسي للمنطق المالي والمحاسبي.
 */
export const FinanceService = {
  /**
   * حساب ميزان المراجعة.
   */
  calculateTrialBalance: (transactions: any[]) => {
    const balances: Record<string, { name: string; debit: number; credit: number }> = {};

    transactions.forEach(t => {
      const account = t.account || 'غير مصنف';
      if (!balances[account]) {
        balances[account] = { name: account, debit: 0, credit: 0 };
      }

      if (t.amount > 0) {
        balances[account].debit += t.amount;
      } else {
        balances[account].credit += Math.abs(t.amount);
      }
    });

    return Object.entries(balances).map(([name, data]) => ({
      code: '0000', // TODO: Implement proper coding
      name: name,
      debit: data.debit,
      credit: data.credit,
      balance: data.debit - data.credit
    }));
  },

  /**
   * التحقق من توازن القيد.
   */
  isEntryBalanced: (lines: { debit: number; credit: number }[]): boolean => {
    const totalDebit = lines.reduce((sum, line) => sum + (line.debit || 0), 0);
    const totalCredit = lines.reduce((sum, line) => sum + (line.credit || 0), 0);
    return Math.abs(totalDebit - totalCredit) < 0.01;
  },

  /**
   * تنسيق العملة.
   */
  formatCurrency: (amount: number, currency: string = 'SAR', lang: string = 'ar-SA'): string => {
    return new Intl.NumberFormat(lang, {
      style: 'currency',
      currency: currency
    }).format(amount);
  },

  /**
   * حساب ملخص الحسابات للبطاقات
   */
  calculateAccountsSummary: (
    transactions: any[],
    sales: any[],
    purchases: any[],
    expenses: any[]
  ) => {
    const totalRevenue = sales.reduce((sum: number, sale: any) => sum + (sale.grandTotal || 0), 0);
    const totalExpenses = expenses.reduce((sum: number, exp: any) => sum + (exp.total || 0), 0);
    const totalPurchases = purchases.reduce((sum: number, p: any) => sum + (p.grandTotal || 0), 0);

    const cashInflow = transactions.filter((t: any) => t.amount > 0).reduce((sum: number, t: any) => sum + t.amount, 0);
    const cashOutflow = transactions.filter((t: any) => t.amount < 0).reduce((sum: number, t: any) => sum + Math.abs(t.amount), 0);
    const totalAssets = cashInflow - cashOutflow + 50000; // + Initial Assets (Legacy approximation)

    const totalLiabilities = purchases
      .reduce((sum: number, p: any) => sum + (p.grandTotal || 0), 0);

    const netIncome = totalRevenue - totalExpenses - totalPurchases;

    return {
      totalRevenue,
      totalExpenses,
      totalPurchases,
      totalAssets,
      totalLiabilities,
      netIncome
    };
  },

  /**
   * استخراج دفتر الأستاذ العام
   */
  getGeneralLedger: (
    transactions: any[],
    sales: any[],
    purchases: any[],
    expenses: any[],
    accountFilter?: string
  ) => {
    const entries: any[] = [];
    let runningBalance = 0;

    const allEntries = [
      ...transactions.map((t: any) => ({
        date: t.date,
        description: t.description,
        accountId: t.account,
        accountCode: t.account === 'مبيعات' ? '4100' : t.account === 'مصاريف' ? '5200' : '1110',
        accountName: t.account || 'نقدية',
        debit: t.amount > 0 ? t.amount : 0,
        credit: t.amount < 0 ? Math.abs(t.amount) : 0,
        reference: t.id
      })),
      ...sales.map((s: any) => ({
        date: s.date,
        description: `مبيعات فاتورة #${s.invoiceNumber}`,
        accountId: 'sales',
        accountCode: '4100',
        accountName: 'إيراد مبيعات',
        debit: 0,
        credit: s.grandTotal,
        reference: s.id
      })),
      ...purchases.map((p: any) => ({
        date: p.date,
        description: `مشتريات #${p.invoiceNumber || p.id}`,
        accountId: 'cogs',
        accountCode: '5100',
        accountName: 'تكلفة البضاعة',
        debit: p.grandTotal,
        credit: 0,
        reference: p.id
      })),
      ...expenses.map((e: any) => ({
        date: e.date,
        description: `مصروف: ${e.description}`,
        accountId: 'expense',
        accountCode: '5200',
        accountName: 'مصروفات عامة',
        debit: e.total,
        credit: 0,
        reference: e.id
      }))
    ].sort((a: any, b: any) => new Date(a.date).getTime() - new Date(b.date).getTime());

    const filteredEntries = accountFilter && accountFilter !== 'all'
      ? allEntries.filter(e => e.accountCode === accountFilter)
      : allEntries;

    filteredEntries.forEach((entry, index) => {
      runningBalance += entry.debit - entry.credit;
      entries.push({
        id: `ledger-${index}`,
        ...entry,
        balance: runningBalance
      });
    });

    return entries;
  },

  /**
   * حساب حساب المتاجرة
   */
  calculateTradingAccount: (sales: any[], purchases: any[]) => {
    const totalSales = sales.reduce((sum: number, s: any) => sum + (s.grandTotal || 0), 0);
    const totalPurchases = purchases.reduce((sum: number, p: any) => sum + (p.grandTotal || 0), 0);
    const openingInventory = 25000; // افتراضي
    const closingInventory = 30000; // افتراضي
    const grossProfit = totalSales + closingInventory - totalPurchases - openingInventory;

    return {
      totalSales,
      totalPurchases,
      openingInventory,
      closingInventory,
      grossProfit
    };
  },

  /**
   * حساب حساب الأرباح والخسائر
   */
  calculateProfitAndLoss: (sales: any[], purchases: any[], expenses: any[]) => {
    const { grossProfit } = FinanceService.calculateTradingAccount(sales, purchases);
    const totalExpenses = expenses.reduce((sum: number, e: any) => sum + (e.total || 0), 0);
    const otherIncome = 5000; // افتراضي
    const netProfit = grossProfit + otherIncome - totalExpenses;

    return {
      grossProfit,
      totalExpenses,
      otherIncome,
      netProfit
    };
  }
};

