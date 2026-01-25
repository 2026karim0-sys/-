/**
 * Sales Calculations - Domain Layer Stub
 * حسابات المبيعات
 */

export interface SaleItemCalculation {
    productId: string;
    productName: string;
    quantity: number;
    unitPrice: number;
    costPrice: number;
    discountPercent: number;
    taxRate: number;
}

export interface ValidationResult {
    valid: boolean;
    errors: string[];
}

/**
 * التحقق من صحة أصناف البيع
 */
export function validateSaleItems(items: SaleItemCalculation[]): ValidationResult {
    const errors: string[] = [];

    if (!items || items.length === 0) {
        errors.push('يجب إضافة صنف واحد على الأقل');
        return { valid: false, errors };
    }

    items.forEach((item, index) => {
        if (item.quantity <= 0) {
            errors.push(`الكمية غير صحيحة للصنف ${index + 1}: ${item.productName}`);
        }
        if (item.unitPrice < 0) {
            errors.push(`السعر غير صحيح للصنف ${index + 1}: ${item.productName}`);
        }
    });

    return {
        valid: errors.length === 0,
        errors
    };
}

/**
 * حساب إجمالي الصنف
 */
export function calculateItemTotal(item: SaleItemCalculation): number {
    const subtotal = item.quantity * item.unitPrice;
    const discount = subtotal * (item.discountPercent / 100);
    const afterDiscount = subtotal - discount;
    const tax = afterDiscount * item.taxRate;
    return afterDiscount + tax;
}

/**
 * حساب إجمالي المبيعات
 */
export function calculateSaleTotal(items: SaleItemCalculation[]): {
    subtotal: number;
    discount: number;
    tax: number;
    total: number;
} {
    let subtotal = 0;
    let totalDiscount = 0;
    let totalTax = 0;

    items.forEach(item => {
        const itemSubtotal = item.quantity * item.unitPrice;
        const itemDiscount = itemSubtotal * (item.discountPercent / 100);
        const afterDiscount = itemSubtotal - itemDiscount;
        const itemTax = afterDiscount * item.taxRate;

        subtotal += itemSubtotal;
        totalDiscount += itemDiscount;
        totalTax += itemTax;
    });

    return {
        subtotal,
        discount: totalDiscount,
        tax: totalTax,
        total: subtotal - totalDiscount + totalTax
    };
}

/**
 * حساب تكلفة البضاعة المباعة
 */
export function calculateCOGS(items: SaleItemCalculation[]): number {
    return items.reduce((sum, item) => sum + (item.quantity * item.costPrice), 0);
}
