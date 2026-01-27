SELECT table_name 
FROM information_schema.tables 
WHERE table_schema = 'public' 
AND table_name IN ('journal_entries', 'payments', 'exchange_rates', 'warehouses', 'purchases');

SELECT table_name, column_name, data_type 
FROM information_schema.columns 
WHERE table_name IN ('warehouses', 'purchases')
ORDER BY table_name, ordinal_position;
