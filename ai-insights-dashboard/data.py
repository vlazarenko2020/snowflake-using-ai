"""Shared, cached data loaders for the AI insights dashboard.

Reads stored AI results only (no AI functions are called), so the app uses no Cortex credits.
All SQL is fixed; filtering happens in pandas, so no user input reaches a query.
"""
import os

import pandas as pd
import streamlit as st

TICKETS_SQL = """
SELECT ticket_id, customer_id, reservation_id, category, ai_category, channel, status,
       created_date, ticket_body_redacted, body_contains_email, body_contains_phone
FROM AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED
"""

REVIEWS_SQL = """
SELECT r.review_id, r.customer_id, r.branch_id, b.branch_name, r.rating, r.language,
       r.review_text, r.review_text_en, r.sentiment, r.review_date
FROM AVELTO_RENTALS.SILVER.REVIEWS_ENRICHED r
LEFT JOIN AVELTO_RENTALS.SILVER.STG_BRANCHES b ON b.branch_id = r.branch_id
"""

# Same mapping as Prompt 04: AI_SENTIMENT returns a label, not a number.
SENTIMENT_SCORE = {"positive": 1, "neutral": 0, "mixed": 0, "negative": -1}


def _conn():
    return st.connection("snowflake", ttl=os.getenv("SNOWFLAKE_CONNECTION_TTL"))


@st.cache_data(ttl="1h", show_spinner="Loading support tickets...")
def load_tickets() -> pd.DataFrame:
    df = _conn().query(TICKETS_SQL, ttl=0)
    df.columns = [c.lower() for c in df.columns]
    df["created_date"] = pd.to_datetime(df["created_date"]).dt.date
    body = df["ticket_body_redacted"].fillna("")
    df["names"] = body.str.count(r"\[NAME\]")
    df["emails"] = body.str.count(r"\[EMAIL\]")
    df["phones"] = body.str.count(r"\[PHONE_NUMBER\]")
    df["pii_items"] = df["names"] + df["emails"] + df["phones"]
    df["has_pii"] = df["pii_items"] > 0
    df["category_mismatch"] = df["ai_category"] != df["category"]
    return df


@st.cache_data(ttl="1h", show_spinner="Loading reviews...")
def load_reviews() -> pd.DataFrame:
    df = _conn().query(REVIEWS_SQL, ttl=0)
    df.columns = [c.lower() for c in df.columns]
    df["review_date"] = pd.to_datetime(df["review_date"]).dt.date
    df["branch_name"] = df["branch_name"].fillna("Unknown branch")
    df["sentiment_score"] = df["sentiment"].map(SENTIMENT_SCORE)
    df["rating_score"] = (df["rating"].astype(float) - 3) / 2  # 1..5 stars -> -1..+1
    df["disagreement"] = (df["sentiment_score"] - df["rating_score"]).abs()
    return df


def clear_data_cache() -> None:
    load_tickets.clear()
    load_reviews.clear()
