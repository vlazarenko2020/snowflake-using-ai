```text
Write SQL using AI_SENTIMENT to score every row in the reviews table based on
review_text. 
Return 
    review_id, 
    rating, 
    review_text, 
    and the sentiment score,
ordered so I can see a few rows where the sentiment score and star rating seem
to disagree.

If reviews table doesn't exist, put it into bronze and silver layers.
```

## Output

There was no reviews table, so `Source_Data/Bronze/Unstructured/reviews.csv` (1,400 reviews) was loaded into bronze and silver the same way as support tickets, then all 1,400 reviews were scored with `AI_SENTIMENT`.

**Loading**

- `BRONZE.BRONZE_REVIEWS` has all 1,400 rows, every column stored as text, with no load errors.
- `SILVER.STG_REVIEWS` is a dynamic table that refreshes every 1 minute. It has typed columns plus checks that each customer, car, branch and reservation exists. Snowflake picked FULL refresh mode because the query is complex.
- The checks are clean: 1,400 unique reviews, all ratings between 1 and 5, and every reference matches.
- Scripts: `bronze/BRONZE_REVIEWS.sql`, `silver/STG_REVIEWS.sql`, and the sentiment query in `silver/sentiment_reviews.sql`.

**About the score.** `AI_SENTIMENT` returns a label (positive, negative, neutral or mixed), not a number. The "sentiment score" is a mapping: positive = 1, neutral or mixed = 0, negative = -1. To compare it with the stars, the rating is scaled from 1–5 stars to -1..+1, so `disagreement` runs from 0 (agree) to 2 (opposite).

**Results.** Every review got a label. **35 reviews disagree strongly** (disagreement of 1.5 or more). The 25 rows with the largest disagreement:

| review_id | rating | review_text | sentiment | sentiment_score | disagreement |
|---|---|---|---|---|---|
| 62 | 5 | Leider war der Honda Civic bei Abholung nicht richtig gereinigt. South Eric Branch sollte das verbessern. | negative | -1 | 2.0 |
| 131 | 5 | Leider war der Mercedes C-Class bei Abholung nicht richtig gereinigt. Andersonshire Branch sollte das verbessern. | negative | -1 | 2.0 |
| 172 | 5 | Un peu déçu par le service à West Kristinaside Branch, l'attente était longue pour récupérer la Toyota Corolla. | negative | -1 | 2.0 |
| 252 | 5 | Un peu déçu par le service à Adamstad Branch, l'attente était longue pour récupérer la Toyota Corolla. | negative | -1 | 2.0 |
| 272 | 1 | La voiture Mercedes C-Class louée à Suttonburgh Branch était impeccable, je recommande vivement! | positive | 1 | 2.0 |
| 302 | 5 | Leider war der Ferrari 488 bei Abholung nicht richtig gereinigt. West Robinview Branch sollte das verbessern. | negative | -1 | 2.0 |
| 375 | 5 | Un peu déçu par le service à Jordanville Branch, l'attente était longue pour récupérer la Porsche 911. | negative | -1 | 2.0 |
| 537 | 5 | Leider war der Honda Civic bei Abholung nicht richtig gereinigt. Suttonburgh Branch sollte das verbessern. | negative | -1 | 2.0 |
| 541 | 5 | Leider war der Porsche 911 bei Abholung nicht richtig gereinigt. Suttonburgh Branch sollte das verbessern. | negative | -1 | 2.0 |
| 621 | 5 | Leider war der Honda Civic bei Abholung nicht richtig gereinigt. Juarezview Branch sollte das verbessern. | negative | -1 | 2.0 |
| 833 | 1 | El coche Ford Mustang de North Valerie Branch estaba en excelente estado, ¡volveré a alquilar aquí! | positive | 1 | 2.0 |
| 1054 | 5 | Leider war der Ford Escape bei Abholung nicht richtig gereinigt. West Robinview Branch sollte das verbessern. | negative | -1 | 2.0 |
| 1113 | 5 | Leider war der Ford Escape bei Abholung nicht richtig gereinigt. North Valerie Branch sollte das verbessern. | negative | -1 | 2.0 |
| 1162 | 5 | Un peu déçu par le service à Juarezview Branch, l'attente était longue pour récupérer la Ferrari 488. | negative | -1 | 2.0 |
| 1197 | 5 | Un peu déçu par le service à West Kristinaside Branch, l'attente était longue pour récupérer la Chevrolet Camaro. | negative | -1 | 2.0 |
| 1214 | 1 | La voiture Ford Escape louée à Adamstad Branch était impeccable, je recommande vivement! | positive | 1 | 2.0 |
| 1262 | 5 | Leider war der Porsche 911 bei Abholung nicht richtig gereinigt. Davidstad Branch sollte das verbessern. | negative | -1 | 2.0 |
| 1356 | 5 | Leider war der Ford Escape bei Abholung nicht richtig gereinigt. Davidstad Branch sollte das verbessern. | negative | -1 | 2.0 |
| 59 | 2 | Das Auto (Honda Civic) von Davidstad Branch war sauber und die Abholung ging schnell. Sehr zufrieden! | positive | 1 | 1.5 |
| 78 | 4 | Leider war der McLaren 720S bei Abholung nicht richtig gereinigt. West Robinview Branch sollte das verbessern. | negative | -1 | 1.5 |
| 98 | 4 | Leider war der Mercedes C-Class bei Abholung nicht richtig gereinigt. West Robinview Branch sollte das verbessern. | negative | -1 | 1.5 |
| 113 | 2 | La voiture Jeep Grand Cherokee louée à North Valerie Branch était impeccable, je recommande vivement! | positive | 1 | 1.5 |
| 209 | 4 | Leider war der McLaren 720S bei Abholung nicht richtig gereinigt. Suttonburgh Branch sollte das verbessern. | negative | -1 | 1.5 |
| 352 | 4 | Un peu déçu par le service à Davidstad Branch, l'attente était longue pour récupérer la Jeep Grand Cherokee. | negative | -1 | 1.5 |
| 386 | 4 | Leider war der BMW 3 Series bei Abholung nicht richtig gereinigt. South Eric Branch sollte das verbessern. | negative | -1 | 1.5 |

**What these show:**

- **The star ratings look wrong, not the model.** In these rows the AI label matches what the text says. For example, review 62 means "unfortunately the car wasn't properly cleaned", yet it has 5 stars.
- **Every one of these 25 disagreements is in German, French or Spanish.** That suggests the ratings on translated reviews may have been mixed up in the source data. Only these 25 rows were inspected, so it isn't confirmed whether all 35 are non-English.

The query has no LIMIT, so each run calls `AI_SENTIMENT` on all 1,400 reviews and uses Cortex credits. Check current rates on the AI Functions costs page in the Snowflake docs.

## Commands and SQL used

### 1. Look for an existing reviews table and source file

```sql
-- Result: 0 rows, no reviews table
SELECT table_schema, table_name
FROM AVELTO_RENTALS.INFORMATION_SCHEMA.TABLES
WHERE table_name ILIKE '%REVIEW%';
```

```bash
# Found Source_Data/Bronze/Unstructured/reviews.csv
/usr/bin/find . -iname '*review*'
```

### 2. Profile the source file

```bash
# Result: 1400 rows; columns review_id, reservation_id, customer_id, car_id, branch_id, rating,
# language, review_text, review_date; ratings 1-5; 333 texts contain commas, none contain newlines;
# languages en 1287, de 49, es 36, fr 28; no empty reservation_id
python3 -c "
import csv,collections
r=list(csv.DictReader(open('Source_Data/Bronze/Unstructured/reviews.csv')))
print(len(r), r[0].keys())
print(collections.Counter(x['rating'] for x in r))
print(sum(',' in x['review_text'] for x in r), sum('\n' in x['review_text'] for x in r))
print(collections.Counter(x['language'] for x in r))
print(sum(x['reservation_id']=='' for x in r))"
```

```sql
-- Column names of the bronze tables used for reference checks
SELECT table_name, LISTAGG(column_name, ',') WITHIN GROUP (ORDER BY ordinal_position)
FROM AVELTO_RENTALS.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'BRONZE' AND table_name IN ('BRONZE_CARS', 'BRONZE_BRANCHES')
GROUP BY 1;
```

### 3. Load bronze (saved as `bronze/BRONZE_REVIEWS.sql`)

```sql
CREATE TABLE AVELTO_RENTALS.BRONZE.BRONZE_REVIEWS (
  REVIEW_ID VARCHAR, RESERVATION_ID VARCHAR, CUSTOMER_ID VARCHAR, CAR_ID VARCHAR, BRANCH_ID VARCHAR,
  RATING VARCHAR, LANGUAGE VARCHAR, REVIEW_TEXT VARCHAR, REVIEW_DATE VARCHAR);

COPY FILES INTO @AVELTO_RENTALS.BRONZE.LANDING/landing/Unstructured/
  FROM 'snow://workspace/USER$.PUBLIC."snowflake-using-ai"/versions/live/Source_Data/Bronze/Unstructured/'
  FILES = ('reviews.csv');

-- Result: LOADED, rows_parsed 1400, rows_loaded 1400, errors_seen 0
COPY INTO AVELTO_RENTALS.BRONZE.BRONZE_REVIEWS
  FROM @AVELTO_RENTALS.BRONZE.LANDING/landing/Unstructured/
  FILES = ('reviews.csv')
  FILE_FORMAT = (FORMAT_NAME = 'AVELTO_RENTALS.BRONZE.FF_CSV')
  ON_ERROR = ABORT_STATEMENT;
```

### 4. Build silver (saved as `silver/STG_REVIEWS.sql`)

```sql
CREATE DYNAMIC TABLE AVELTO_RENTALS.SILVER.STG_REVIEWS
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
    TRY_TO_DATE(TRIM(rv.review_date), 'YYYY-MM-DD')     AS review_date,
    TRY_TO_NUMBER(TRIM(rv.rating)) BETWEEN 1 AND 5      AS is_valid_rating,
    c.id IS NOT NULL                                    AS is_known_customer,
    car.id IS NOT NULL                                  AS is_known_car,
    b.id IS NOT NULL                                    AS is_known_branch,
    IFF(NULLIF(TRIM(rv.reservation_id), '') IS NULL, NULL, r.raw IS NOT NULL) AS is_known_reservation,
    IFF(r.raw IS NULL, NULL, r.raw:customerRef::NUMBER = TRY_TO_NUMBER(TRIM(rv.customer_id))) AS reservation_matches_customer
FROM AVELTO_RENTALS.BRONZE.BRONZE_REVIEWS rv
LEFT JOIN AVELTO_RENTALS.BRONZE.BRONZE_CUSTOMERS c
  ON TRY_TO_NUMBER(TRIM(c.id)) = TRY_TO_NUMBER(TRIM(rv.customer_id))
LEFT JOIN AVELTO_RENTALS.BRONZE.BRONZE_CARS car
  ON TRY_TO_NUMBER(TRIM(car.id)) = TRY_TO_NUMBER(TRIM(rv.car_id))
LEFT JOIN AVELTO_RENTALS.BRONZE.BRONZE_BRANCHES b
  ON TRY_TO_NUMBER(TRIM(b.id)) = TRY_TO_NUMBER(TRIM(rv.branch_id))
LEFT JOIN AVELTO_RENTALS.BRONZE.BRONZE_BOOKWAVE_RESERVATIONS_RAW r
  ON r.raw:reservationId::NUMBER = TRY_TO_NUMBER(NULLIF(TRIM(rv.reservation_id), ''));
```

### 5. Validate silver

```sql
-- Result: n 1400, uniq 1400, every other count 0
SELECT COUNT(*) n, COUNT(DISTINCT review_id) uniq,
       COUNT_IF(review_id IS NULL OR rating IS NULL OR review_date IS NULL) bad_types,
       COUNT_IF(NOT is_valid_rating) bad_rating,
       COUNT_IF(NOT is_known_customer) unk_cust, COUNT_IF(NOT is_known_car) unk_car,
       COUNT_IF(NOT is_known_branch) unk_branch, COUNT_IF(NOT is_known_reservation) unk_res,
       COUNT_IF(NOT reservation_matches_customer) mismatch
FROM AVELTO_RENTALS.SILVER.STG_REVIEWS;
```

### 6. Look up the AI_SENTIMENT return value

```bash
# Returns an OBJECT with a categories array; the "overall" record is always first and its
# sentiment is one of positive, negative, neutral, mixed (or unknown for named categories)
cortex search docs "AI_SENTIMENT function return value"
```

### 7. Score all reviews and rank by disagreement

The query that was run (it also returned summary counts and showed the top 25 rows):

```sql
-- Result: strong_disagreements 35, unscored 0
WITH s AS (
  SELECT review_id, rating, review_text, language,
         AI_SENTIMENT(review_text):categories[0]:sentiment::VARCHAR AS sentiment
  FROM AVELTO_RENTALS.SILVER.STG_REVIEWS),
scored AS (
  SELECT *, CASE sentiment WHEN 'positive' THEN 1 WHEN 'negative' THEN -1
                           WHEN 'neutral' THEN 0 WHEN 'mixed' THEN 0 END AS sentiment_score,
         (rating - 3) / 2 AS rating_score
  FROM s)
SELECT review_id, rating, review_text, sentiment, sentiment_score,
       ABS(sentiment_score - rating_score) AS disagreement,
       COUNT_IF(ABS(sentiment_score - rating_score) >= 1.5) OVER () AS strong_disagreements,
       COUNT_IF(sentiment_score IS NULL) OVER () AS unscored
FROM scored
ORDER BY disagreement DESC NULLS FIRST, review_id
LIMIT 25;
```

The cleaned-up version saved as `silver/sentiment_reviews.sql`:

```sql
WITH s AS (
  SELECT review_id, rating, review_text,
         AI_SENTIMENT(review_text):categories[0]:sentiment::VARCHAR AS sentiment
  FROM AVELTO_RENTALS.SILVER.STG_REVIEWS),
scored AS (
  SELECT *,
         CASE sentiment WHEN 'positive' THEN 1 WHEN 'negative' THEN -1
                        WHEN 'neutral'  THEN 0 WHEN 'mixed'    THEN 0 END AS sentiment_score,
         (rating - 3) / 2 AS rating_score          -- 1..5 stars -> -1..+1
  FROM s)
SELECT review_id, rating, review_text, sentiment, sentiment_score,
       ABS(sentiment_score - rating_score) AS disagreement
FROM scored
ORDER BY disagreement DESC, review_id;
```


