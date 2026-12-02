import altair as alt
import streamlit as st

from data import load_reviews

SENTIMENT_ORDER = ["positive", "mixed", "neutral", "negative"]
SENTIMENT_COLORS = ["#2ca02c", "#ff7f0e", "#7f7f7f", "#d62728"]

st.caption(
    "Source: AVELTO_RENTALS.SILVER.REVIEWS_ENRICHED. Sentiment comes from AI_SENTIMENT; English text "
    "comes from AI_TRANSLATE for German, French and Spanish reviews."
)

reviews = load_reviews()

# ---- Filters -------------------------------------------------------------------------------
with st.sidebar:
    st.header("Review filters")
    languages = st.multiselect("Language", sorted(reviews["language"].dropna().unique()))
    branches = st.multiselect("Branch", sorted(reviews["branch_name"].dropna().unique()))
    ratings = st.multiselect("Star rating", [1, 2, 3, 4, 5])
    sentiments = st.multiselect("Sentiment", SENTIMENT_ORDER)
    min_d, max_d = reviews["review_date"].min(), reviews["review_date"].max()
    date_range = st.date_input("Reviewed between", value=(min_d, max_d), min_value=min_d, max_value=max_d)

df = reviews
if languages:
    df = df[df["language"].isin(languages)]
if branches:
    df = df[df["branch_name"].isin(branches)]
if ratings:
    df = df[df["rating"].isin(ratings)]
if sentiments:
    df = df[df["sentiment"].isin(sentiments)]
if isinstance(date_range, tuple) and len(date_range) == 2:
    df = df[(df["review_date"] >= date_range[0]) & (df["review_date"] <= date_range[1])]

if df.empty:
    st.info("No reviews match the current filters.")
    st.stop()

# ---- KPIs ----------------------------------------------------------------------------------
k1, k2, k3, k4 = st.columns(4)
k1.metric("Reviews", f"{len(df):,}")
k2.metric("Average rating", f"{df['rating'].mean():.2f} ★")
k3.metric("Positive sentiment", f"{(df['sentiment'] == 'positive').mean():.0%}")
k4.metric("Non-English", f"{(df['language'] != 'en').mean():.0%}")

# ---- Sentiment breakdown -------------------------------------------------------------------
color = alt.Color("sentiment:N", scale=alt.Scale(domain=SENTIMENT_ORDER, range=SENTIMENT_COLORS), title="Sentiment")

left, right = st.columns(2)
with left:
    with st.container(border=True):
        st.subheader("Sentiment")
        counts = df.groupby("sentiment").size().reset_index(name="reviews")
        st.altair_chart(
            alt.Chart(counts)
            .mark_bar()
            .encode(
                x=alt.X("sentiment:N", sort=SENTIMENT_ORDER, title=None),
                y=alt.Y("reviews:Q", title="Reviews"),
                color=color,
                tooltip=["sentiment", "reviews"],
            ),
            use_container_width=True,
        )
with right:
    with st.container(border=True):
        st.subheader("Sentiment by star rating")
        by_rating = df.groupby(["rating", "sentiment"]).size().reset_index(name="reviews")
        st.altair_chart(
            alt.Chart(by_rating)
            .mark_bar()
            .encode(
                x=alt.X("rating:O", title="Stars"),
                y=alt.Y("reviews:Q", stack="normalize", title="Share of reviews", axis=alt.Axis(format="%")),
                color=color,
                order=alt.Order("sentiment_order:Q"),
                tooltip=["rating", "sentiment", "reviews"],
            )
            .transform_calculate(
                sentiment_order="indexof(['positive','mixed','neutral','negative'], datum.sentiment)"
            ),
            use_container_width=True,
        )

# ---- Sentiment vs stars disagreements -------------------------------------------------------
with st.container(border=True):
    st.subheader("Where sentiment and star rating disagree")
    st.caption(
        "Score: positive = 1, neutral/mixed = 0, negative = -1, compared with the rating scaled from "
        "1–5 stars to -1..+1. Disagreement runs from 0 (agree) to 2 (opposite)."
    )
    threshold = st.slider("Minimum disagreement", 0.5, 2.0, 1.5, 0.5)
    dis = df[df["disagreement"] >= threshold].sort_values(["disagreement", "review_id"], ascending=[False, True])
    st.write(f"**{len(dis):,}** reviews with disagreement ≥ {threshold}.")
    st.dataframe(
        dis[["review_id", "rating", "sentiment", "disagreement", "language", "branch_name", "review_text", "review_text_en"]],
        hide_index=True,
        use_container_width=True,
        column_config={
            "review_id": "Review",
            "rating": st.column_config.NumberColumn("Stars", format="%d ★"),
            "sentiment": "Sentiment",
            "disagreement": st.column_config.NumberColumn("Disagreement", format="%.1f"),
            "language": "Lang",
            "branch_name": "Branch",
            "review_text": st.column_config.TextColumn("Original text", width="large"),
            "review_text_en": st.column_config.TextColumn("English text", width="large"),
        },
    )

# ---- Sentiment by branch -------------------------------------------------------------------
with st.container(border=True):
    st.subheader("Sentiment by branch")
    by_branch = (
        df.groupby("branch_name")
        .agg(
            reviews=("review_id", "count"),
            avg_rating=("rating", "mean"),
            positive=("sentiment", lambda s: (s == "positive").mean()),
            negative=("sentiment", lambda s: (s == "negative").mean()),
        )
        .reset_index()
        .sort_values("positive", ascending=False)
    )
    st.dataframe(
        by_branch,
        hide_index=True,
        use_container_width=True,
        column_config={
            "branch_name": "Branch",
            "reviews": "Reviews",
            "avg_rating": st.column_config.NumberColumn("Avg stars", format="%.2f"),
            "positive": st.column_config.ProgressColumn("Positive", format="percent", min_value=0, max_value=1),
            "negative": st.column_config.ProgressColumn("Negative", format="percent", min_value=0, max_value=1),
        },
    )

# ---- Translations --------------------------------------------------------------------------
with st.container(border=True):
    st.subheader("Translated reviews")
    st.caption(
        "Machine translation keeps meaning and tone but can misspell branch names (e.g. 'North Vallee'). "
        "Branch names in this app come from branch_id, not from the translated text."
    )
    tr = df[df["language"] != "en"].sort_values("review_id")
    if tr.empty:
        st.write("No non-English reviews in the current filter.")
    else:
        st.dataframe(
            tr[["review_id", "language", "rating", "sentiment", "review_text", "review_text_en"]],
            hide_index=True,
            use_container_width=True,
            column_config={
                "review_id": "Review",
                "language": "Lang",
                "rating": st.column_config.NumberColumn("Stars", format="%d ★"),
                "sentiment": "Sentiment",
                "review_text": st.column_config.TextColumn("Original text", width="large"),
                "review_text_en": st.column_config.TextColumn("English text", width="large"),
            },
        )
