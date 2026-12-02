```text
Prompt 08 (AI_TRANSLATE and save the result to separate table)
-------------------------------------------------------------
Add the translated column to the silver layer.
Do we need to add this in the dynamic table definition as well?
```

## Output

**Yes, the column has to go in the dynamic table definition.** A dynamic table's columns come only from its query, so `ALTER TABLE ... ADD COLUMN` isn't possible. `STG_REVIEWS` was recreated with the new column. The 1,400 reviews themselves are unchanged.

**AI_TRANSLATE was not put directly into `STG_REVIEWS`.** Snowflake refreshes `STG_REVIEWS` in full; it picked FULL because the query joins several tables. If the translation lived there, every change to reviews, customers, cars, branches or reservations would re-translate all 113 non-English reviews and charge credits again. Instead:

- **New dynamic table `SILVER.STG_REVIEW_TRANSLATIONS`** holds only the translation. It uses `REFRESH_MODE = INCREMENTAL` and reads `BRONZE_REVIEWS` directly, so only new or changed non-English reviews are translated (and charged). Creating it translated the 113 reviews once.
- **`SILVER.STG_REVIEWS` joins to it** for the new column `review_text_en`. Its full refresh only reads the stored translations and never calls the model.
- **English reviews** get their original text in `review_text_en`, so the column is filled for every review.

**Check results**

| rows | missing review_text_en | translated (de/es/fr) | English copied | rows in STG_REVIEW_TRANSLATIONS |
|---|---|---|---|---|
| 1400 | 0 | 113 | 1287 | 113 |

| dynamic table | refresh_mode | rows | state |
|---|---|---|---|
| STG_REVIEW_TRANSLATIONS | INCREMENTAL | 113 | ACTIVE |
| STG_REVIEWS | FULL (AUTO, "complex query") | 1400 | ACTIVE |

**Files**

- `silver/STG_REVIEW_TRANSLATIONS.sql` (new). Create this first.
- `silver/STG_REVIEWS.sql` (updated), which depends on the translations table.

The translations have the quality issues listed in Prompt 07, such as misspelled branch names. Use `branch_id`, not branch names taken from `review_text_en`.

## SQL used

### 1. Create the incremental translations table

```sql
CREATE DYNAMIC TABLE AVELTO_RENTALS.SILVER.STG_REVIEW_TRANSLATIONS
  TARGET_LAG = '1 minute'
  WAREHOUSE  = COMPUTE_WH
  REFRESH_MODE = INCREMENTAL
AS
SELECT
    TRY_TO_NUMBER(TRIM(review_id))                                   AS review_id,
    LOWER(TRIM(language))                                            AS language,
    AI_TRANSLATE(TRIM(review_text), LOWER(TRIM(language)), 'en')     AS review_text_en
FROM AVELTO_RENTALS.BRONZE.BRONZE_REVIEWS
WHERE LOWER(TRIM(language)) <> 'en';
```

Result: created successfully. `INCREMENTAL` was accepted, which confirms that AI_TRANSLATE can be refreshed incrementally.

### 2. Recreate STG_REVIEWS with the review_text_en column

```sql
CREATE OR REPLACE DYNAMIC TABLE AVELTO_RENTALS.SILVER.STG_REVIEWS
  TARGET_LAG = '1 minute'
  WAREHOUSE  = COMPUTE_WH
  REFRESH_MODE = AUTO
AS
SELECT
    TRY_TO_NUMBER(TRIM(rv.review_id))                   AS review_id,
    TRY_TO_NUMBER(NULLIF(TRIM(rv.reservation_id), ''))  AS reservation_id,
    TRY_TO_NUMBER(TRIM(rv.customer_id))                 AS customer_id,
    TRY_TO_NUMBER(TRIM(rv.car_id))                      AS car_id,
    TRY_TO_NUMBER(TRIM(rv.branch_id))                   AS branch_id,
    TRY_TO_NUMBER(TRIM(rv.rating))                      AS rating,
    LOWER(TRIM(rv.language))                            AS language,
    TRIM(rv.review_text)                                AS review_text,
    IFF(LOWER(TRIM(rv.language)) = 'en', TRIM(rv.review_text), tr.review_text_en) AS review_text_en,
    TRY_TO_DATE(TRIM(rv.review_date), 'YYYY-MM-DD')     AS review_date,
    TRY_TO_NUMBER(TRIM(rv.rating)) BETWEEN 1 AND 5      AS is_valid_rating,
    c.id IS NOT NULL                                    AS is_known_customer,
    car.id IS NOT NULL                                  AS is_known_car,
    b.id IS NOT NULL                                    AS is_known_branch,
    IFF(NULLIF(TRIM(rv.reservation_id), '') IS NULL, NULL, r.raw IS NOT NULL) AS is_known_reservation,
    IFF(r.raw IS NULL, NULL, r.raw:customerRef::NUMBER = TRY_TO_NUMBER(TRIM(rv.customer_id))) AS reservation_matches_customer
FROM AVELTO_RENTALS.BRONZE.BRONZE_REVIEWS rv
LEFT JOIN AVELTO_RENTALS.SILVER.STG_REVIEW_TRANSLATIONS tr
  ON tr.review_id = TRY_TO_NUMBER(TRIM(rv.review_id))
LEFT JOIN AVELTO_RENTALS.BRONZE.BRONZE_CUSTOMERS c
  ON TRY_TO_NUMBER(TRIM(c.id)) = TRY_TO_NUMBER(TRIM(rv.customer_id))
LEFT JOIN AVELTO_RENTALS.BRONZE.BRONZE_CARS car
  ON TRY_TO_NUMBER(TRIM(car.id)) = TRY_TO_NUMBER(TRIM(rv.car_id))
LEFT JOIN AVELTO_RENTALS.BRONZE.BRONZE_BRANCHES b
  ON TRY_TO_NUMBER(TRIM(b.id)) = TRY_TO_NUMBER(TRIM(rv.branch_id))
LEFT JOIN AVELTO_RENTALS.BRONZE.BRONZE_BOOKWAVE_RESERVATIONS_RAW r
  ON r.raw:reservationId::NUMBER = TRY_TO_NUMBER(NULLIF(TRIM(rv.reservation_id), ''));
```

Result: created successfully. Snowflake chose FULL refresh mode: "This dynamic table contains a complex query."

### 3. Validate the new column

```sql
SELECT COUNT(*) n,
       COUNT_IF(review_text_en IS NULL) missing,
       COUNT_IF(language <> 'en' AND review_text_en <> review_text) translated,
       COUNT_IF(language = 'en' AND review_text_en = review_text) en_copied,
       (SELECT COUNT(*) FROM AVELTO_RENTALS.SILVER.STG_REVIEW_TRANSLATIONS) tr_rows
FROM AVELTO_RENTALS.SILVER.STG_REVIEWS;
```

Result: `1400, 0, 113, 1287, 113`.

### 4. Check refresh modes

```sql
SHOW DYNAMIC TABLES LIKE 'STG_REVIEW%' IN SCHEMA AVELTO_RENTALS.SILVER;
```

Result: `STG_REVIEW_TRANSLATIONS` uses INCREMENTAL and `STG_REVIEWS` uses FULL; both are ACTIVE.

A first attempt to read `refresh_mode` from `INFORMATION_SCHEMA.DYNAMIC_TABLES()` failed with `invalid identifier 'REFRESH_MODE'` (that function doesn't return the column), so `SHOW DYNAMIC TABLES` was used instead.
