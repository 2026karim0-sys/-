/**
 * Journal Builder - Stub Implementation
 * بناء القيود المحاسبية الآلية
 */

import { AccountId } from '../../types/domain/money';

// Account Codes Constants
export const ACCOUNT_CODES = {
    CASH: '111',
    BANK: '112',
    RECEIVABLES: '113',
    INVENTORY: '114',
    PAYABLES: '211',
    SALES_REVENUE: '41',
    COGS: '51',
    EXPENSES: '52',
    FX_GAIN: '421',
    FX_LOSS: '521'
};

// Input Types
export interface SaleInput {
    invoiceNumber: string;
    subtotal: number;
    discountAmount: number;
    taxAmount: number;
    totalAmount: number;
    paymentMethod: 'cash' | 'credit';
}

export interface SaleItemInput {
    productName: string;
    quantity: number;
    costPrice: number;
}

export interface PurchaseInput {
    invoiceNumber: string;
    subtotal: number;
    discountAmount: number;
    taxAmount: number;
    totalAmount: number;
    paymentMethod: 'cash' | 'credit';
}

export interface ExpenseInput {
    expenseNumber: string;
    description: string;
    amount: number;
    expenseAccountId: AccountId;
}

export interface VoucherInput {
    voucherNumber: string;
    voucherType: 'receipt' | 'payment';
    amount: number;
    partyName: string;
    partyAccountId: AccountId;
    currency: string;
    exchangeRate: number;
    invoiceExchangeRate: number;
}

// Output Types
export interface JournalLine {
    accountId: AccountId;
    debit: number;
    credit: number;
    description: string;
}

export interface JournalResult {
    description: string;
    lines: JournalLine[];
}

// Builder Functions

/**
 * بناء قيد المبيعات
 */
export function buildSaleJournalLines(
    sale: SaleInput,
    debitAccountId: AccountId,
    salesAccountId: AccountId
): JournalResult {
    const lines: JournalLine[] = [];

    // مدين: النقدية أو العملاء
    lines.push({
        accountId: debitAccountId,
        debit: sale.totalAmount,
        credit: 0,
        description: `مبيعات فاتورة ${sale.invoiceNumber}`
    });

    // دائن: إيرادات المبيعات
    lines.push({
        accountId: salesAccountId,
        debit: 0,
        credit: sale.totalAmount,
        description: `مبيعات فاتورة ${sale.invoiceNumber}`
    });

    return {
        description: `قيد مبيعات - فاتورة رقم ${sale.invoiceNumber}`,
        lines
    };
}

/**
 * بناء قيد تكلفة البضاعة المباعة
 */
export function buildCOGSJournalLines(
    invoiceNumber: string,
    items: SaleItemInput[],
    cogsAccountId: AccountId,
    inventoryAccountId: AccountId
): JournalResult {
    const totalCost = items.reduce((sum, item) => sum + (item.quantity * item.costPrice), 0);

    if (totalCost === 0) {
        return { description: '', lines: [] };
    }

    const lines: JournalLine[] = [
        {
            accountId: cogsAccountId,
            debit: totalCost,
            credit: 0,
            description: `تكلفة بضاعة مباعة - فاتورة ${invoiceNumber}`
        },
        {
            accountId: inventoryAccountId,
            debit: 0,
            credit: totalCost,
            description: `تخفيض مخزون - فاتورة ${invoiceNumber}`
        }
    ];

    return {
        description: `قيد تكلفة البضاعة المباعة - فاتورة رقم ${invoiceNumber}`,
        lines
    };
}

/**
 * بناء قيد المشتريات
 */
export function buildPurchaseJournalLines(
    purchase: PurchaseInput,
    inventoryAccountId: AccountId,
    creditAccountId: AccountId
): JournalResult {
    const lines: JournalLine[] = [
        {
            accountId: inventoryAccountId,
            debit: purchase.totalAmount,
            credit: 0,
            description: `مشتريات فاتورة ${purchase.invoiceNumber}`
        },
        {
            accountId: creditAccountId,
            debit: 0,
            credit: purchase.totalAmount,
            description: `مشتريات فاتورة ${purchase.invoiceNumber}`
        }
    ];

    return {
        description: `قيد مشتريات - فاتورة رقم ${purchase.invoiceNumber}`,
        lines
    };
}

/**
 * بناء قيد المصروفات
 */
export function buildExpenseJournalLines(
    expense: ExpenseInput,
    cashAccountId: AccountId
): JournalResult {
    const lines: JournalLine[] = [
        {
            accountId: expense.expenseAccountId,
            debit: expense.amount,
            credit: 0,
            description: expense.description
        },
        {
            accountId: cashAccountId,
            debit: 0,
            credit: expense.amount,
            description: expense.description
        }
    ];

    return {
        description: `قيد مصروف - ${expense.expenseNumber}: ${expense.description}`,
        lines
    };
}

/**
 * بناء قيد السند
 */
export function buildVoucherJournalLines(
    voucher: VoucherInput,
    cashAccountId: AccountId,
    fxGainAccountId?: AccountId,
    fxLossAccountId?: AccountId
): JournalResult {
    const lines: JournalLine[] = [];

    if (voucher.voucherType === 'receipt') {
        // سند قبض: مدين النقدية، دائن العميل
        lines.push({
            accountId: cashAccountId,
            debit: voucher.amount,
            credit: 0,
            description: `سند قبض ${voucher.voucherNumber} - ${voucher.partyName}`
        });
        lines.push({
            accountId: voucher.partyAccountId,
            debit: 0,
            credit: voucher.amount,
            description: `سند قبض ${voucher.voucherNumber} - ${voucher.partyName}`
        });
    } else {
        // سند صرف: مدين المورد، دائن النقدية
        lines.push({
            accountId: voucher.partyAccountId,
            debit: voucher.amount,
            credit: 0,
            description: `سند صرف ${voucher.voucherNumber} - ${voucher.partyName}`
        });
        lines.push({
            accountId: cashAccountId,
            debit: 0,
            credit: voucher.amount,
            description: `سند صرف ${voucher.voucherNumber} - ${voucher.partyName}`
        });
    }

    // Handle exchange rate differences if needed
    const fxDiff = voucher.amount * (voucher.exchangeRate - voucher.invoiceExchangeRate);
    if (fxDiff !== 0 && fxGainAccountId && fxLossAccountId) {
        const fxAccountId = fxDiff > 0 ? fxGainAccountId : fxLossAccountId;
        lines.push({
            accountId: fxAccountId,
            debit: fxDiff < 0 ? Math.abs(fxDiff) : 0,
            credit: fxDiff > 0 ? fxDiff : 0,
            description: `فرق عملة - سند ${voucher.voucherNumber}`
        });
    }

    return {
        description: `قيد ${voucher.voucherType === 'receipt' ? 'سند قبض' : 'سند صرف'} - ${voucher.voucherNumber}`,
        lines
    };
}
