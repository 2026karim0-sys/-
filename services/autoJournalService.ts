/**
 * Auto Journal Service - خدمة القيود الآلية
 * 
 * هذه الخدمة مسؤولة عن إنشاء القيود المحاسبية تلقائياً
 * عند إنشاء فواتير المبيعات والمشتريات والسندات
 * 
 * تم إعادة تصميمها لتعمل مباشرة مع AccountingService
 */

import { supabase } from '../lib/supabaseClient';

// ==================================================
// أكواد الحسابات الافتراضية (Default Account Codes)
// يجب أن تتطابق مع الحسابات الموجودة في جدول accounts
// هذه الأكواد تطابق ما يتم إنشاؤه في migration: complete_schema_v2.sql
// ==================================================
export const DEFAULT_ACCOUNT_CODES = {
    CASH: '1.1.1',           // الصندوق
    BANK: '1.1.2',           // البنك
    RECEIVABLES: '1.1.3',    // العملاء (المدينون)
    INVENTORY: '1.1.4',      // المخزون
    PAYABLES: '2.1',         // الموردون (الدائنون)
    VAT_PAYABLE: '2.2',      // ضريبة القيمة المضافة
    SALES_REVENUE: '4.1',    // إيرادات المبيعات
    OTHER_REVENUE: '4.2',    // إيرادات أخرى
    COGS: '5.1',             // تكلفة البضاعة المباعة
    OPERATING_EXPENSES: '5.2', // مصروفات تشغيلية
    ADMIN_EXPENSES: '5.3'    // مصروفات إدارية
};

// ==================================================
// Helper: Find Account by Code
// ==================================================
async function findAccountByCode(companyId: string, code: string): Promise<string | null> {
    const { data, error } = await supabase
        .from('accounts')
        .select('id')
        .eq('company_id', companyId)
        .eq('code', code)
        .eq('is_active', true)
        .maybeSingle();

    if (error || !data) {
        console.warn(`Account with code ${code} not found for company ${companyId}`);
        return null;
    }
    return data.id;
}

// ==================================================
// Helper: Create Journal Entry
// ==================================================
interface JournalLine {
    account_id: string;
    debit_amount: number;
    credit_amount: number;
    description: string;
}

interface CreateEntryParams {
    companyId: string;
    userId: string;
    entryDate: string;
    description: string;
    referenceType: string;
    referenceId: string;
    lines: JournalLine[];
}

async function createJournalEntry(params: CreateEntryParams): Promise<boolean> {
    const { companyId, userId, entryDate, description, referenceType, referenceId, lines } = params;

    // Validate: Total Debit must equal Total Credit
    const totalDebit = lines.reduce((sum, l) => sum + l.debit_amount, 0);
    const totalCredit = lines.reduce((sum, l) => sum + l.credit_amount, 0);

    if (Math.abs(totalDebit - totalCredit) > 0.01) {
        console.error(`Unbalanced entry: Debit ${totalDebit} != Credit ${totalCredit}`);
        return false;
    }

    // Generate entry number
    const entryNumber = `JE-${Date.now()}`;

    try {
        // 1. Insert Header
        const { data: entry, error: entryError } = await supabase
            .from('journal_entries')
            .insert({
                company_id: companyId,
                entry_number: entryNumber,
                entry_date: entryDate,
                description: description,
                reference_type: referenceType,
                reference_id: referenceId,
                total_debit: totalDebit,
                total_credit: totalCredit,
                status: 'posted',
                created_by: userId,
                created_at: new Date().toISOString()
            })
            .select()
            .single();

        if (entryError || !entry) {
            console.error('Error creating journal entry header:', entryError);
            return false;
        }

        // 2. Insert Lines
        const linesPayload = lines.map((line, index) => ({
            journal_entry_id: entry.id,
            account_id: line.account_id,
            line_number: index + 1,
            description: line.description,
            debit_amount: line.debit_amount,
            credit_amount: line.credit_amount,
            currency: 'SAR',
            exchange_rate: 1
        }));

        const { error: linesError } = await supabase
            .from('journal_entry_lines')
            .insert(linesPayload);

        if (linesError) {
            console.error('Error creating journal entry lines:', linesError);
            // Rollback: Delete the header
            await supabase.from('journal_entries').delete().eq('id', entry.id);
            return false;
        }

        console.log(`✅ Journal entry created: ${entryNumber} for ${referenceType}:${referenceId}`);
        return true;

    } catch (error) {
        console.error('Error in createJournalEntry:', error);
        return false;
    }
}

// ==================================================
// MAIN SERVICE: AutoJournalService
// ==================================================
export const AutoJournalService = {

    /**
     * إنشاء قيد مبيعات
     * من حـ/ النقدية أو العملاء (حسب طريقة الدفع)
     * إلى حـ/ إيرادات المبيعات
     */
    createSaleEntry: async (
        sale: {
            id: string;
            invoice_number?: string;
            date?: string;
            grand_total: number;
            payment_method?: string;
        },
        companyId: string,
        userId: string
    ): Promise<boolean> => {
        try {
            // Determine debit account based on payment method
            const debitAccountCode = sale.payment_method === 'cash'
                ? DEFAULT_ACCOUNT_CODES.CASH
                : DEFAULT_ACCOUNT_CODES.RECEIVABLES;

            const [debitAccountId, salesAccountId] = await Promise.all([
                findAccountByCode(companyId, debitAccountCode),
                findAccountByCode(companyId, DEFAULT_ACCOUNT_CODES.SALES_REVENUE)
            ]);

            if (!debitAccountId || !salesAccountId) {
                console.error('Required accounts not found for sale entry');
                return false;
            }

            const invoiceNumber = sale.invoice_number || 'N/A';
            const totalAmount = sale.grand_total || 0;

            if (totalAmount <= 0) {
                console.warn('Sale amount is zero or negative, skipping journal entry');
                return true; // Not an error, just skip
            }

            return await createJournalEntry({
                companyId,
                userId,
                entryDate: sale.date || new Date().toISOString().split('T')[0],
                description: `قيد مبيعات - فاتورة رقم ${invoiceNumber}`,
                referenceType: 'sale',
                referenceId: sale.id,
                lines: [
                    {
                        account_id: debitAccountId,
                        debit_amount: totalAmount,
                        credit_amount: 0,
                        description: `مبيعات فاتورة ${invoiceNumber}`
                    },
                    {
                        account_id: salesAccountId,
                        debit_amount: 0,
                        credit_amount: totalAmount,
                        description: `مبيعات فاتورة ${invoiceNumber}`
                    }
                ]
            });

        } catch (error) {
            console.error('Failed to create sale journal entry:', error);
            return false;
        }
    },

    /**
     * إنشاء قيد مشتريات
     * من حـ/ المخزون
     * إلى حـ/ النقدية أو الموردين (حسب طريقة الدفع)
     */
    createPurchaseEntry: async (
        purchase: {
            id: string;
            bill_number?: string;
            date?: string;
            grand_total: number;
            payment_method?: string;
        },
        companyId: string,
        userId: string
    ): Promise<boolean> => {
        try {
            // Determine credit account based on payment method
            const creditAccountCode = purchase.payment_method === 'cash'
                ? DEFAULT_ACCOUNT_CODES.CASH
                : DEFAULT_ACCOUNT_CODES.PAYABLES;

            const [inventoryAccountId, creditAccountId] = await Promise.all([
                findAccountByCode(companyId, DEFAULT_ACCOUNT_CODES.INVENTORY),
                findAccountByCode(companyId, creditAccountCode)
            ]);

            if (!inventoryAccountId || !creditAccountId) {
                console.error('Required accounts not found for purchase entry');
                return false;
            }

            const billNumber = purchase.bill_number || 'N/A';
            const totalAmount = purchase.grand_total || 0;

            if (totalAmount <= 0) {
                console.warn('Purchase amount is zero or negative, skipping journal entry');
                return true;
            }

            return await createJournalEntry({
                companyId,
                userId,
                entryDate: purchase.date || new Date().toISOString().split('T')[0],
                description: `قيد مشتريات - فاتورة رقم ${billNumber}`,
                referenceType: 'purchase',
                referenceId: purchase.id,
                lines: [
                    {
                        account_id: inventoryAccountId,
                        debit_amount: totalAmount,
                        credit_amount: 0,
                        description: `مشتريات فاتورة ${billNumber}`
                    },
                    {
                        account_id: creditAccountId,
                        debit_amount: 0,
                        credit_amount: totalAmount,
                        description: `مشتريات فاتورة ${billNumber}`
                    }
                ]
            });

        } catch (error) {
            console.error('Failed to create purchase journal entry:', error);
            return false;
        }
    },

    /**
     * إنشاء قيد سند قبض
     * من حـ/ النقدية
     * إلى حـ/ العملاء (ذمم مدينة)
     */
    createReceiptVoucherEntry: async (
        voucher: {
            id: string;
            voucher_number?: string;
            voucher_date?: string;
            amount: number;
            partner_name?: string;
        },
        companyId: string,
        userId: string
    ): Promise<boolean> => {
        try {
            const [cashAccountId, receivablesAccountId] = await Promise.all([
                findAccountByCode(companyId, DEFAULT_ACCOUNT_CODES.CASH),
                findAccountByCode(companyId, DEFAULT_ACCOUNT_CODES.RECEIVABLES)
            ]);

            if (!cashAccountId || !receivablesAccountId) {
                console.error('Required accounts not found for receipt voucher entry');
                return false;
            }

            const voucherNumber = voucher.voucher_number || 'N/A';
            const amount = voucher.amount || 0;
            const partyName = voucher.partner_name || '';

            if (amount <= 0) {
                console.warn('Voucher amount is zero or negative, skipping journal entry');
                return true;
            }

            return await createJournalEntry({
                companyId,
                userId,
                entryDate: voucher.voucher_date || new Date().toISOString().split('T')[0],
                description: `سند قبض رقم ${voucherNumber} - ${partyName}`,
                referenceType: 'receipt_voucher',
                referenceId: voucher.id,
                lines: [
                    {
                        account_id: cashAccountId,
                        debit_amount: amount,
                        credit_amount: 0,
                        description: `سند قبض ${voucherNumber} - ${partyName}`
                    },
                    {
                        account_id: receivablesAccountId,
                        debit_amount: 0,
                        credit_amount: amount,
                        description: `سند قبض ${voucherNumber} - ${partyName}`
                    }
                ]
            });

        } catch (error) {
            console.error('Failed to create receipt voucher journal entry:', error);
            return false;
        }
    },

    /**
     * إنشاء قيد سند صرف
     * من حـ/ الموردين (ذمم دائنة)
     * إلى حـ/ النقدية
     */
    createPaymentVoucherEntry: async (
        voucher: {
            id: string;
            voucher_number?: string;
            voucher_date?: string;
            amount: number;
            partner_name?: string;
        },
        companyId: string,
        userId: string
    ): Promise<boolean> => {
        try {
            const [cashAccountId, payablesAccountId] = await Promise.all([
                findAccountByCode(companyId, DEFAULT_ACCOUNT_CODES.CASH),
                findAccountByCode(companyId, DEFAULT_ACCOUNT_CODES.PAYABLES)
            ]);

            if (!cashAccountId || !payablesAccountId) {
                console.error('Required accounts not found for payment voucher entry');
                return false;
            }

            const voucherNumber = voucher.voucher_number || 'N/A';
            const amount = voucher.amount || 0;
            const partyName = voucher.partner_name || '';

            if (amount <= 0) {
                console.warn('Voucher amount is zero or negative, skipping journal entry');
                return true;
            }

            return await createJournalEntry({
                companyId,
                userId,
                entryDate: voucher.voucher_date || new Date().toISOString().split('T')[0],
                description: `سند صرف رقم ${voucherNumber} - ${partyName}`,
                referenceType: 'payment_voucher',
                referenceId: voucher.id,
                lines: [
                    {
                        account_id: payablesAccountId,
                        debit_amount: amount,
                        credit_amount: 0,
                        description: `سند صرف ${voucherNumber} - ${partyName}`
                    },
                    {
                        account_id: cashAccountId,
                        debit_amount: 0,
                        credit_amount: amount,
                        description: `سند صرف ${voucherNumber} - ${partyName}`
                    }
                ]
            });

        } catch (error) {
            console.error('Failed to create payment voucher journal entry:', error);
            return false;
        }
    },

    /**
     * إنشاء قيد مصروف
     * من حـ/ المصروفات (حسب نوع المصروف)
     * إلى حـ/ النقدية
     */
    createExpenseEntry: async (
        expense: {
            id: string;
            expense_number?: string;
            expense_date?: string;
            amount: number;
            description?: string;
            expense_account_id?: string;
        },
        companyId: string,
        userId: string
    ): Promise<boolean> => {
        try {
            const cashAccountId = await findAccountByCode(companyId, DEFAULT_ACCOUNT_CODES.CASH);

            // Use specified account or default expenses account
            let expenseAccountId = expense.expense_account_id;
            if (!expenseAccountId) {
                expenseAccountId = await findAccountByCode(companyId, DEFAULT_ACCOUNT_CODES.OPERATING_EXPENSES);
            }

            if (!cashAccountId || !expenseAccountId) {
                console.error('Required accounts not found for expense entry');
                return false;
            }

            const expenseNumber = expense.expense_number || 'N/A';
            const amount = expense.amount || 0;
            const desc = expense.description || 'مصروف';

            if (amount <= 0) {
                console.warn('Expense amount is zero or negative, skipping journal entry');
                return true;
            }

            return await createJournalEntry({
                companyId,
                userId,
                entryDate: expense.expense_date || new Date().toISOString().split('T')[0],
                description: `قيد مصروف - ${expenseNumber}: ${desc}`,
                referenceType: 'expense',
                referenceId: expense.id,
                lines: [
                    {
                        account_id: expenseAccountId,
                        debit_amount: amount,
                        credit_amount: 0,
                        description: desc
                    },
                    {
                        account_id: cashAccountId,
                        debit_amount: 0,
                        credit_amount: amount,
                        description: desc
                    }
                ]
            });

        } catch (error) {
            console.error('Failed to create expense journal entry:', error);
            return false;
        }
    }
};

export default AutoJournalService;
