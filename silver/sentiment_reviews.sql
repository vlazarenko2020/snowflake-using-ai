-- Sentiment vs star rating for every review in SILVER.STG_REVIEWS.
-- AI_SENTIMENT returns a label (positive / negative / neutral / mixed), not a number, so it is mapped to
-- a score: positive = 1, neutral or mixed = 0, negative = -1. The 1-5 star rating is scaled to -1..+1, and
-- disagreement = |sentiment_score - rating_score| runs from 0 (agree) to 2 (opposite); largest first.
-- Calls AI_SENTIMENT on all 1,400 reviews each run, so it uses Cortex credits every time.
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
