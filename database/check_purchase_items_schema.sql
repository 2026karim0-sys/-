
SELECT 
    column_name, 
    data_type, 
    is_identity, 
    is_generated, 
    generation_expression
FROM 
    information_schema.columns 
WHERE 
    table_schema = 'public' 
    AND table_name = 'purchase_items';
