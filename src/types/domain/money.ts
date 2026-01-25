/**
 * Money Domain Types - Stub Implementation
 * أنواع العملات والمبالغ
 */

// Branded type for Account IDs
export type AccountId = string & { readonly __brand: 'AccountId' };

// Helper to convert string to AccountId
export const toAccountId = (id: string): AccountId => id as AccountId;

// Money value object (simplified)
export interface Money {
    amount: number;
    currency: string;
}

export const createMoney = (amount: number, currency: string = 'SAR'): Money => ({
    amount,
    currency
});

export const addMoney = (a: Money, b: Money): Money => ({
    amount: a.amount + b.amount,
    currency: a.currency
});

export const subtractMoney = (a: Money, b: Money): Money => ({
    amount: a.amount - b.amount,
    currency: a.currency
});
