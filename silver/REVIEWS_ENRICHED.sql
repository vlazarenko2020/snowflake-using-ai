-- Silver: REVIEWS_ENRICHED - reviews with an AI sentiment label and English review text.
-- Columns from STG_REVIEWS as-is, plus:
--   sentiment:      AI_SENTIMENT overall label (positive / negative / neutral / mixed) over the original review_text.
--   review_text_en: taken from STG_REVIEWS - AI_TRANSLATE output (via STG_REVIEW_TRANSLATIONS) where language <> 'en',
--                   otherwise a copy of review_text. Reused so the 113 reviews are not translated (and charged) again.
-- Plain table (CTAS), not a dynamic table: AI_SENTIMENT runs once (1,400 calls).
-- It does not refresh on its own; rerun this script to rebuild after new reviews arrive (re-runs AI_SENTIMENT on all rows).
-- Created 2026-12-02. Source: AVELTO_RENTALS.SILVER.STG_REVIEWS (1,400 rows)
CREATE OR REPLACE TABLE AVELTO_RENTALS.SILVER.REVIEWS_ENRICHED AS
SELECT
    review_id,
    reservation_id,
    customer_id,
    car_id,
    branch_id,
    rating,
    language,
    review_text,
    review_text_en,
    AI_SENTIMENT(review_text):categories[0]:sentiment::VARCHAR AS sentiment,
    review_date,
    is_valid_rating,
    is_known_customer,
    is_known_car,
    is_known_branch,
    is_known_reservation,
    reservation_matches_customer
FROM AVELTO_RENTALS.SILVER.STG_REVIEWS;
