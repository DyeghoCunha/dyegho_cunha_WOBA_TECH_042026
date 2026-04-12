import duckdb

conn = duckdb.connect('data/generated/woba_analytics.duckdb', read_only=True)

tables = [
    'main_gold.mart_credit_utilization',
    'main_gold.mart_company_cohort',
    'main_gold.mart_space_performance',
    'main_gold.mart_cross_sell_opportunities',
    'main_gold.mart_rfm_analysis',
    'main_gold.fct_bookings',
    'main_gold.dim_date',
    'main_gold.dim_spaces',
    'main_gold.dim_users',
    'main_gold.dim_companies',
    'main_gold.dim_plans',
    'main_gold.dim_booking_types',
    'main_gold.dim_booking_statuses',
    'main_gold.dim_groups',
    'main_gold.dim_booking_reasons',
]

for table in tables:
    name = table.split('.')[-1]
    conn.execute(f"COPY {table} TO 'data/output/{name}.csv' (HEADER, DELIMITER ',')")
    print(f"Exportado: {name}.csv")

conn.close()