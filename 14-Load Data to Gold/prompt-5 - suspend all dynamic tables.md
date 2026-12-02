```text
Can you disable all dynamoc tables to save credits.
```




I'll suspend all 15 dynamic tables (7 Gold and 8 Silver). Suspending stops scheduled refreshes but keeps the data, and it can be undone with `RESUME`.

```sql
USE DATABASE AVELTO_RENTALS;
ALTER DYNAMIC TABLE GOLD.FACT_RESERVATIONS SUSPEND;
ALTER DYNAMIC TABLE GOLD.DIM_BRANCHES SUSPEND;
ALTER DYNAMIC TABLE GOLD.DIM_CARS SUSPEND;
ALTER DYNAMIC TABLE GOLD.DIM_CUSTOMERS SUSPEND;
ALTER DYNAMIC TABLE GOLD.DIM_COUNTRIES SUSPEND;
ALTER DYNAMIC TABLE GOLD.DIM_CURRENCIES SUSPEND;
ALTER DYNAMIC TABLE GOLD.BRIDGE_BRANCH_CATEGORY_AVAILABILITY SUSPEND;
ALTER DYNAMIC TABLE SILVER.STG_BOOKWAVE_RESERVATIONS SUSPEND;
ALTER DYNAMIC TABLE SILVER.STG_BRANCHES SUSPEND;
ALTER DYNAMIC TABLE SILVER.STG_BRANCH_CATEGORY_AVAILABILITY SUSPEND;
ALTER DYNAMIC TABLE SILVER.STG_CARS SUSPEND;
ALTER DYNAMIC TABLE SILVER.STG_CAR_CATEGORIES SUSPEND;
ALTER DYNAMIC TABLE SILVER.STG_COUNTRIES SUSPEND;
ALTER DYNAMIC TABLE SILVER.STG_CURRENCIES SUSPEND;
ALTER DYNAMIC TABLE SILVER.STG_CUSTOMERS SUSPEND;
SELECT schema_name, LISTAGG(name||'='||scheduling_state:state::string, ', ') FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLES()) WHERE schema_name IN ('SILVER','GOLD') GROUP BY 1
```

All 15 dynamic tables are now `SUSPENDED`, 8 in Silver and 7 in Gold. They will stop refreshing, so they no longer use `COMPUTE_WH` credits.

- **Data:** the tables still exist and can be queried. They hold the data from their last refresh and won't pick up changes made in Bronze.
- **Storage:** storage costs, which are small at these table sizes, continue.

To turn them back on, resume each table, Silver first and then Gold:

```sql
ALTER DYNAMIC TABLE AVELTO_RENTALS.SILVER.STG_BOOKWAVE_RESERVATIONS RESUME;
-- ...repeat for the other 7 Silver tables, then the 7 Gold tables
```