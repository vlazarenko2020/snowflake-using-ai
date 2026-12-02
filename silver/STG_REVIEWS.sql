-- Silver: one row per customer review, typed and trimmed, with an English text column and reference-check flags.
-- review_text is free text in English, German, Spanish and French (see language).
-- review_text_en: the original text for English reviews, the AI_TRANSLATE output from STG_REVIEW_TRANSLATIONS otherwise.
--   Machine translation: branch names can come out misspelled, so use branch_id, not names from review_text_en.
-- Source: AVELTO_RENTALS.BRONZE.BRONZE_REVIEWS, BRONZE_CUSTOMERS, BRONZE_CARS, BRONZE_BRANCHES, BRONZE_BOOKWAVE_RESERVATIONS_RAW,
--         AVELTO_RENTALS.SILVER.STG_REVIEW_TRANSLATIONS (create that first: silver/STG_REVIEW_TRANSLATIONS.sql)
CREATE SCHEMA IF NOT EXISTS AVELTO_RENTALS.SILVER;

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
