{{ config(
    materialized = 'incremental',
    schema = 'silver',
    unique_key = 'company_id',
    incremental_strategy = 'merge',
    table_type = 'iceberg',
    on_schema_change = 'append_new_columns'
) }}


/*
a teoria clássica diz que Dimensão é Table, mas como estamos rodando em AWS Athena e Apache Iceberg, 
essa lógica muda por causa do bolso e da performance. O Athena cobra por cada giga escaneado no S3. 
Se eu der um Full Refresh numa dimensão de 1 milhão de usuários todo dia, estou queimando dinheiro da empresa sem necessidade. 
Usando o modo Incremental, eu só processo quem mudou ou chegou agora. 
Como estamos usando tabelas Iceberg, o MERGE funcionade forma linda. Diferente de uma tabela Parquet comum, 
o Iceberg permite atualizar registros específicos sem ter que reescrever a tabela inteira do zero. 
integridade de banco de dados com custo de data lake.
*/




WITH companies_source AS (
    SELECT
        company_id,
        company_name,
        industry,
        registered_employee_count,
        is_active,
        created_at,
        updated_at
    FROM {{ ref('stg_companies') }}
    {% if is_incremental() %}
    WHERE updated_at > (SELECT COALESCE(MAX(company_last_updated_at), CAST('{{ var("default_date") }}' AS TIMESTAMP)) FROM {{ this }})
    {% endif %}
),

final_transformed AS (
    SELECT
        CAST(company_id AS BIGINT) AS company_id,
        CAST(COALESCE(company_name, '{{ var("default_string") }}') AS VARCHAR) AS company_name,
        CAST(COALESCE(industry, '{{ var("default_string") }}') AS VARCHAR) AS industry,
        CAST(COALESCE(registered_employee_count, {{ var("default_number") }}) AS INTEGER) AS registered_employee_count,
        CAST(CASE WHEN is_active THEN 1 ELSE 0 END AS INTEGER) AS is_active,
        
        CAST(CASE
            WHEN registered_employee_count <= 10 THEN 'micro'
            WHEN registered_employee_count <= 50 THEN 'small'
            WHEN registered_employee_count <= 200 THEN 'medium'
            WHEN registered_employee_count <= 1000 THEN 'large'
            ELSE 'enterprise'
        END AS VARCHAR) AS company_size_segment,

        CAST(COALESCE(created_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)) AS TIMESTAMP) AS company_created_at,
        CAST(COALESCE(updated_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)) AS TIMESTAMP) AS company_last_updated_at,
        CAST(format_datetime(COALESCE(created_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)), 'yyyyMMdd') AS INTEGER) AS created_date_id
    FROM companies_source
)

SELECT
    company_id,
    company_name,
    industry,
    registered_employee_count,
    is_active,
    company_size_segment,
    company_created_at,
    company_last_updated_at,
    created_date_id
FROM final_transformed