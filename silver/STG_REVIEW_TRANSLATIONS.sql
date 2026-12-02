-- Silver: English translation of every non-English review (de / es / fr), one row per review.
-- Kept separate from STG_REVIEWS so AI_TRANSLATE runs incrementally: only new or changed reviews are
-- translated (and charged), instead of all of them on every refresh of STG_REVIEWS, which Snowflake runs as FULL.
-- Create this before silver/STG_REVIEWS.sql, which joins to it.
-- Source: AVELTO_RENTALS.BRONZE.BRONZE_REVIEWS
CREATE SCHEMA IF NOT EXISTS AVELTO_RENTALS.SILVER;

CREATE OR REPLACE DYNAMIC TABLE AVELTO_RENTALS.SILVER.STG_REVIEW_TRANSLATIONS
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
