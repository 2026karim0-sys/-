-- =============================================================================
-- Migration: 20260124_seed_currencies.sql
-- Description: إدراج العملات الأساسية والأنواع المحاسبية.
--             هذا ضروري لأن جدول المشتريات والمبيعات يرتبط بجدول العملات (FK).
-- Author: Assistant
-- Date: 2026-01-24
-- =============================================================================

-- 1. Seed Currencies (العملات)
INSERT INTO public.currencies (code, name_ar, name_en, symbol, decimal_places, is_default, is_active)
VALUES 
    ('SAR', 'ريال سعودي', 'Saudi Riyal', 'ر.س', 2, true, true),
    ('YER', 'ريال يمني', 'Yemeni Rial', 'ر.ي', 2, false, true),
    ('OMR', 'ريال عماني', 'Omani Rial', 'ر.ع', 3, false, true),
    ('USD', 'دولار أمريكي', 'US Dollar', '$', 2, false, true),
    ('CNY', 'يوان صيني', 'Chinese Yuan', '¥', 2, false, true)
ON CONFLICT (code) DO UPDATE 
SET 
    name_ar = EXCLUDED.name_ar,
    name_en = EXCLUDED.name_en,
    symbol = EXCLUDED.symbol,
    decimal_places = EXCLUDED.decimal_places;


-- 2. Seed Account Types (الأنواع المحاسبية) - Global Types
INSERT INTO public.account_types (code, name_ar, name_en, normal_balance, report_type)
VALUES
    ('ASSET', 'أصول', 'Assets', 'debit', 'balance_sheet'),
    ('LIABILITY', 'خصوم', 'Liabilities', 'credit', 'balance_sheet'),
    ('EQUITY', 'حقوق ملكية', 'Equity', 'credit', 'balance_sheet'),
    ('REVENUE', 'إيرادات', 'Revenue', 'credit', 'income_statement'),
    ('EXPENSE', 'مصروفات', 'Expenses', 'debit', 'income_statement')
ON CONFLICT (code) DO NOTHING;

-- 3. Seed Units (وحدات القياس العامة) - Optional if table is global
-- (Note: In this schema, units are company-specific, so we skip global seed or seed for each company if needed)
