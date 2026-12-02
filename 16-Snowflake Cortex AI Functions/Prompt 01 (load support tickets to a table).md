
```text
Prompt 01 (load support tickets to a table)
-----------------------------------
I see that we haven't processed support_tickets.csv.
If support_tickets doesn't exist in silver layer, load it to the bronze and the silver layers as we have done with other tables.
```

## Output

`support_tickets.csv` is now loaded into Bronze and Silver the same way as the other tables. The Silver table is active, refreshing every minute, and has passed its first refresh.

**Bronze: `BRONZE.BRONZE_SUPPORT_TICKETS`**
- **Load:** 300 tickets, 8 text columns, values exactly as written in the file.
- **New file format:** `CSV_QUOTED_RAW_FMT` was added. 148 ticket texts contain commas inside double quotes, and the existing `CSV_RAW_FMT` ignores quotes, so it would have split those texts into extra columns. The new format is the same except that it respects quotes.
- **Naming:** the table was created with uppercase names from the start, so it needs no rename step.

**Silver: `SILVER.STG_SUPPORT_TICKETS`** (1-minute target lag)
- **Types:** the IDs are numbers, `created_date` is a DATE, and text is trimmed. One row per ticket, 300 rows.
- **Tickets without a booking:** 66 tickets have no reservation (60 of them say "#N/A" in the text), so `reservation_id` is NULL for them.
- **Data-quality flags:**
  - `is_known_customer`: TRUE for all 300.
  - `is_known_reservation` and `reservation_matches_customer`: TRUE for all 234 tickets that have a reservation, and NULL when there isn't one. Every linked reservation belongs to the same customer who raised the ticket, and the reservation number in the text always matches `reservation_id`.
  - `body_contains_email` (94 tickets) and `body_contains_phone` (74 tickets): new flags. The ticket text holds personal data in free text, unlike the other tables, which keep it in dedicated columns.
- **Refresh mode:** FULL, like the other Silver tables with lookup joins; at 300 rows this costs almost nothing.
- **Range:** tickets from 2023-08-20 to 2025-09-23, in 8 categories. Billing Question is the largest with 49 tickets, and 16 of those are escalated.

| Category | Tickets | Resolved | Escalated | No reservation |
|---|---|---|---|---|
| Billing Question | 49 | 10 | 16 | 8 |
| Vehicle Issue | 44 | 12 | 9 | 11 |
| General Feedback | 39 | 9 | 8 | 5 |
| Damage Claim | 36 | 8 | 11 | 7 |
| Account Access | 36 | 10 | 9 | 6 |
| Roadside Assistance | 36 | 14 | 6 | 12 |
| Refund Request | 33 | 10 | 8 | 10 |
| Booking Change | 27 | 4 | 10 | 7 |

**Files added:** `bronze/BRONZE_SUPPORT_TICKETS.sql`, `bronze/source_files/support_tickets.csv` (identical to the original) and `silver/STG_SUPPORT_TICKETS.sql`.

**Not yet updated or done:**
- `silver/Silver layer documentation.md` doesn't include this table yet.
- There's no Gold table for tickets; only Bronze and Silver were requested.
- `reviews.csv` in the same `Unstructured/` folder hasn't been loaded either.

## Commands and SQL used

### 1. Check whether a support-tickets table already exists (result: none)

```sql
SELECT table_schema, table_name
FROM AVELTO_RENTALS.INFORMATION_SCHEMA.TABLES
WHERE table_name ILIKE '%TICKET%' OR table_name ILIKE '%SUPPORT%';
```

### 2. Profile the source file (shell)

```bash
cd Source_Data/Bronze/Unstructured
file support_tickets.csv && wc -l support_tickets.csv
python3 -c "
import csv
rows=list(csv.reader(open('support_tickets.csv',newline='',encoding='utf-8')))
print('header:',rows[0]); print('records:',len(rows)-1)
from collections import Counter
print('field counts:',Counter(len(r) for r in rows[1:]))
print('records with embedded newlines:',sum(1 for r in rows[1:] if any('\n' in c for c in r)))
print('records with commas in a field:',sum(1 for r in rows[1:] if any(',' in c for c in r)))
for i,h in enumerate(rows[0]):
  vals=[r[i] for r in rows[1:]]; print(h,'| distinct',len(set(vals)),'| empty',sum(v=='' for v in vals))
"
```

Result: 300 records, 8 fields each, no embedded newlines, 148 records with commas inside a quoted field, and 66 empty `reservation_id` values.

### 3. Upload the file to the Bronze stage

```sql
PUT file:///home/sulp/CLAUDE_PROJECTS_VL2020_REPO/SNOWFLAKE/snowflake-using-ai/Source_Data/Bronze/Unstructured/support_tickets.csv @AVELTO_RENTALS.BRONZE.BRONZE_LANDING_STAGE AUTO_COMPRESS=FALSE OVERWRITE=TRUE;
```

### 4. Create the file format and Bronze table, and load it

These ran together in one `EXECUTE IMMEDIATE $$ BEGIN ... END; $$` block.

```sql
CREATE FILE FORMAT IF NOT EXISTS AVELTO_RENTALS.BRONZE.CSV_QUOTED_RAW_FMT
  TYPE = CSV
  PARSE_HEADER = TRUE
  TRIM_SPACE = FALSE
  EMPTY_FIELD_AS_NULL = FALSE
  NULL_IF = ()
  ENCODING = 'UTF8'
  FIELD_OPTIONALLY_ENCLOSED_BY = '"';

CREATE OR REPLACE TABLE AVELTO_RENTALS.BRONZE.BRONZE_SUPPORT_TICKETS (
  TICKET_ID VARCHAR, CUSTOMER_ID VARCHAR, RESERVATION_ID VARCHAR, CATEGORY VARCHAR,
  CHANNEL VARCHAR, STATUS VARCHAR, CREATED_DATE VARCHAR, TICKET_BODY VARCHAR);

COPY INTO AVELTO_RENTALS.BRONZE.BRONZE_SUPPORT_TICKETS
  FROM @AVELTO_RENTALS.BRONZE.BRONZE_LANDING_STAGE
  FILES = ('support_tickets.csv')
  FILE_FORMAT = (FORMAT_NAME = 'AVELTO_RENTALS.BRONZE.CSV_QUOTED_RAW_FMT')
  MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
  ON_ERROR = ABORT_STATEMENT;
```

### 5. Verify the Bronze load against the file

```sql
-- Result: 300 rows, 300 ids, 66 empty reservation_id, 148 bodies with commas, 293 distinct bodies,
--         0 bodies still quoted, 0 bad dates, 0 bad ids, 0 bad reservation ids, 0 untrimmed values
SELECT COUNT(*) n, COUNT(DISTINCT ticket_id) ids, COUNT_IF(reservation_id = '') empty_res,
       COUNT_IF(ticket_body LIKE '%,%') bodies_with_commas, COUNT(DISTINCT ticket_body) distinct_bodies,
       COUNT_IF(ticket_body LIKE '"%') bodies_still_quoted,
       COUNT_IF(TRY_TO_DATE(created_date,'YYYY-MM-DD') IS NULL) bad_dates,
       COUNT_IF(TRY_TO_NUMBER(ticket_id) IS NULL OR TRY_TO_NUMBER(customer_id) IS NULL) bad_ids,
       COUNT_IF(reservation_id <> '' AND TRY_TO_NUMBER(reservation_id) IS NULL) bad_res,
       COUNT_IF(ticket_body <> TRIM(ticket_body) OR category <> TRIM(category)) untrimmed
FROM AVELTO_RENTALS.BRONZE.BRONZE_SUPPORT_TICKETS;
```

### 6. Check references and content before designing the Silver flags

```sql
-- Result: 0 unknown customers, 0 unknown reservations, 0 reservations owned by another customer,
--         0 tickets created before their booking, 0 text/reservation_id mismatches,
--         60 "#N/A", 94 with an email, 74 with a phone number, dates 2023-08-20 to 2025-09-23, 7 duplicate texts
WITH t AS (SELECT TRY_TO_NUMBER(ticket_id) tid, TRY_TO_NUMBER(customer_id) cid, TRY_TO_NUMBER(NULLIF(reservation_id,'')) rid,
                  TRY_TO_DATE(created_date,'YYYY-MM-DD') d, ticket_body b FROM AVELTO_RENTALS.BRONZE.BRONZE_SUPPORT_TICKETS)
SELECT 'unknown customer' chk, COUNT(*) n FROM t LEFT JOIN AVELTO_RENTALS.SILVER.STG_CUSTOMERS c ON c.customer_id=t.cid WHERE c.customer_id IS NULL
UNION ALL SELECT 'unknown reservation', COUNT(*) FROM t LEFT JOIN AVELTO_RENTALS.SILVER.STG_BOOKWAVE_RESERVATIONS r ON r.reservation_id=t.rid WHERE t.rid IS NOT NULL AND r.reservation_id IS NULL
UNION ALL SELECT 'reservation belongs to other customer', COUNT(*) FROM t JOIN AVELTO_RENTALS.SILVER.STG_BOOKWAVE_RESERVATIONS r ON r.reservation_id=t.rid WHERE r.customer_id<>t.cid
UNION ALL SELECT 'ticket created before booking', COUNT(*) FROM t JOIN AVELTO_RENTALS.SILVER.STG_BOOKWAVE_RESERVATIONS r ON r.reservation_id=t.rid WHERE t.d < r.booked_on
UNION ALL SELECT 'body #id <> reservation_id', COUNT_IF(t.rid IS NOT NULL AND TRY_TO_NUMBER(REGEXP_SUBSTR(b,'reservation #([0-9]+)',1,1,'e',1)) <> t.rid) FROM t
UNION ALL SELECT 'body says #N/A', COUNT_IF(b ILIKE '%#N/A%') FROM t
UNION ALL SELECT 'body has email', COUNT_IF(REGEXP_LIKE(b,'.*[^@ ]+@[^@ ]+\\.[a-z]+.*')) FROM t
UNION ALL SELECT 'body has phone', COUNT_IF(REGEXP_LIKE(b,'.*[0-9]{3}[-.)][0-9]{3}[-.][0-9]{4}.*')) FROM t
UNION ALL SELECT 'dates ' || MIN(d) || ' to ' || MAX(d), NULL FROM t
UNION ALL SELECT 'duplicate body texts', COUNT(*) - COUNT(DISTINCT b) FROM t;
```

### 7. Create the Silver dynamic table

```sql
CREATE OR REPLACE DYNAMIC TABLE AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS
  TARGET_LAG = '1 minute'
  WAREHOUSE  = COMPUTE_WH
  REFRESH_MODE = AUTO
AS
SELECT
    TRY_TO_NUMBER(TRIM(t.ticket_id))                    AS ticket_id,
    TRY_TO_NUMBER(TRIM(t.customer_id))                  AS customer_id,
    TRY_TO_NUMBER(NULLIF(TRIM(t.reservation_id), ''))   AS reservation_id,
    TRIM(t.category)                                    AS category,
    TRIM(t.channel)                                     AS channel,
    TRIM(t.status)                                      AS status,
    TRY_TO_DATE(TRIM(t.created_date), 'YYYY-MM-DD')     AS created_date,
    TRIM(t.ticket_body)                                 AS ticket_body,
    c.id IS NOT NULL                                    AS is_known_customer,
    IFF(NULLIF(TRIM(t.reservation_id), '') IS NULL, NULL, r.raw IS NOT NULL)  AS is_known_reservation,
    IFF(r.raw IS NULL, NULL, r.raw:customerRef::NUMBER = TRY_TO_NUMBER(TRIM(t.customer_id))) AS reservation_matches_customer,
    REGEXP_LIKE(t.ticket_body, '.*[^@ ]+@[^@ ]+\\.[A-Za-z]+.*')                AS body_contains_email,
    REGEXP_LIKE(t.ticket_body, '.*[0-9]{3}[-.)][0-9]{3}[-.][0-9]{4}.*')       AS body_contains_phone
FROM AVELTO_RENTALS.BRONZE.BRONZE_SUPPORT_TICKETS t
LEFT JOIN AVELTO_RENTALS.BRONZE.BRONZE_CUSTOMERS c
  ON TRY_TO_NUMBER(TRIM(c.id)) = TRY_TO_NUMBER(TRIM(t.customer_id))
LEFT JOIN AVELTO_RENTALS.BRONZE.BRONZE_BOOKWAVE_RESERVATIONS_RAW r
  ON r.raw:reservationId::NUMBER = TRY_TO_NUMBER(NULLIF(TRIM(t.reservation_id), ''));
```

### 8. Verify the Silver table

```sql
-- Grain, conversions and flags.
-- Result: 300 rows, 300 ids, 0 NULLs in required columns, 66 without a reservation, 0 unknown customers,
--         0 unknown reservations, 0 customer mismatches, 94 bodies with email, 74 with phone, 2023-08-20 to 2025-09-23
SELECT COUNT(*) n, COUNT(DISTINCT ticket_id) ids,
       COUNT_IF(ticket_id IS NULL OR customer_id IS NULL OR created_date IS NULL OR ticket_body IS NULL) null_required,
       COUNT_IF(reservation_id IS NULL) no_reservation,
       COUNT_IF(NOT is_known_customer) unknown_customer,
       COUNT_IF(is_known_reservation = FALSE) unknown_reservation,
       COUNT_IF(reservation_matches_customer = FALSE) reservation_customer_mismatch,
       COUNT_IF(body_contains_email) bodies_with_email,
       COUNT_IF(body_contains_phone) bodies_with_phone,
       MIN(created_date) first_ticket, MAX(created_date) last_ticket
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS;

-- Column types
SELECT column_name, data_type
FROM AVELTO_RENTALS.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'SILVER' AND table_name = 'STG_SUPPORT_TICKETS'
ORDER BY ordinal_position;

-- Tickets by category and status (table above)
SELECT category, COUNT(*) tickets, COUNT_IF(status='Resolved') resolved, COUNT_IF(status='Escalated') escalated,
       COUNT_IF(reservation_id IS NULL) no_reservation
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS
GROUP BY 1 ORDER BY 2 DESC;

-- Refresh state (result: ACTIVE, 60 s target lag, last refresh SUCCEEDED)
SELECT name, scheduling_state:state::STRING state, target_lag_sec, last_completed_refresh_state
FROM TABLE(AVELTO_RENTALS.INFORMATION_SCHEMA.DYNAMIC_TABLES(NAME => 'AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS'));
```

### 9. Copy the source file and write the SQL files (shell)

```bash
cd /home/sulp/CLAUDE_PROJECTS_VL2020_REPO/SNOWFLAKE/snowflake-using-ai
cp -p Source_Data/Bronze/Unstructured/support_tickets.csv bronze/source_files/
cmp bronze/source_files/support_tickets.csv Source_Data/Bronze/Unstructured/support_tickets.csv   # identical
```

The statements from steps 3, 4 and 7 were saved as `bronze/BRONZE_SUPPORT_TICKETS.sql` and `silver/STG_SUPPORT_TICKETS.sql`.

Add the output and all commands/SQLs to "16-Snowflake Cortex AI Functions/Prompt 01 (load support tickets to a table).md" file.





