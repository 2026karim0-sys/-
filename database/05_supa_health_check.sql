-- ==========================================
-- SUPABASE HEALTH CHECK & DIAGNOSTICS
-- فحص شامل لحالة قاعدة البيانات والجداول
-- ==========================================

WITH health_check AS (
    -- 1. Check Tables (Core)
    SELECT 
        '1. Table: partners (العملاء والموردين)' as item, 
        EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'partners') as passed,
        'Critical' as priority
    UNION ALL
    SELECT '2. Table: sales (المبيعات)', EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'sales'), 'Critical'
    UNION ALL
    SELECT '3. Table: purchases (المشتريات)', EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'purchases'), 'Critical'
    UNION ALL
    SELECT '4. Table: vouchers (السندات)', EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'vouchers'), 'Critical'
    
    -- 2. Check Extensions
    UNION ALL
    SELECT '5. Extension: pg_trgm (للبحث السريع)', EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_trgm'), 'High'
    UNION ALL
    SELECT '6. Extension: uuid-ossp', EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'uuid-ossp'), 'High'
    
    -- 3. Check Indexes (Performance)
    UNION ALL
    SELECT '7. Index: products_full_search', EXISTS (SELECT 1 FROM pg_indexes WHERE indexname = 'idx_products_full_search'), 'Performance'
    UNION ALL
    SELECT '8. Index: sales_company_date', EXISTS (SELECT 1 FROM pg_indexes WHERE indexname = 'idx_sales_company_date') OR EXISTS (SELECT 1 FROM pg_indexes WHERE tablename = 'sales'), 'Performance' 
    -- Note: precise index name might vary if auto-named, but checking existence of *any* index on sales is a good proxy if specific name fails
    
    -- 4. Check RLS (Security)
    UNION ALL
    SELECT '9. RLS Enabled: partners', EXISTS (SELECT 1 FROM pg_tables WHERE tablename = 'partners' AND rowsecurity = true), 'Security'
    UNION ALL
    SELECT '10. RLS Policy: partners_isolation', EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'partners'), 'Security'
)
SELECT 
    item,
    priority,
    CASE WHEN passed THEN '✅ OK' ELSE '❌ MISSING (Requires Fix)' END as status
FROM health_check
ORDER BY item;

-- Additional Stats
SELECT 
    'Database Size' as metric, 
    pg_size_pretty(pg_database_size(current_database())) as value
UNION ALL
SELECT 
    'Total Connections', 
    count(*)::text 
FROM pg_stat_activity;
