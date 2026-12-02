```text
Prompt 13 (Create insights Streamlit dashboard)
-----------------------------------------------
Build a Streamlit app

(Follow-up choices: content = "AI insights dashboard"; app type left open, so
Streamlit in Snowflake / Workspace was assumed; then "Proceed" on the plan.)
```

## Output

A two-page Streamlit in Snowflake dashboard was created in the workspace folder `ai-insights-dashboard/`. It reads **only the stored AI results** from the enriched tables (Prompt 11). No AI functions are called, so it uses **no Cortex credits**, only warehouse and compute-pool time while open.

**Data read**

| Object | Used for |
|---|---|
| `AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED` | Support tickets page (redacted text only) |
| `AVELTO_RENTALS.SILVER.REVIEWS_ENRICHED` | Reviews page |
| `AVELTO_RENTALS.SILVER.STG_BRANCHES` | Branch names for reviews (from `branch_id`, not from translated text) |

**Support tickets page**

- **KPIs:** tickets, % with PII, PII items redacted, AI vs source category mismatches.
- **Filters:** channel, status, AI category, created-date range.
- **Charts:** tickets by AI category; redaction rate by category.
- **PII by category table:** names, emails, phones, PII per ticket (the Prompt 12 logic).
- **AI vs source category:** summary plus the mismatched tickets (Prompt 03).
- **Ticket browser:** text search over the redacted ticket text.

**Reviews page**

- **KPIs:** reviews, average rating, % positive, % non-English.
- **Filters:** language, branch, star rating, sentiment, review-date range.
- **Charts:** sentiment breakdown, and sentiment share by star rating.
- **Disagreements:** reviews where sentiment and stars conflict (Prompt 04 score), with an adjustable threshold and original + English text.
- **Sentiment by branch:** % positive and % negative per branch.
- **Translated reviews:** original vs English text, with a note that branch names in translations can be wrong.

**Shared:** data is cached for 1 hour, a sidebar **Reload data** button clears the cache, and all SQL is fixed text. Filters run in pandas, so no user input reaches a query.

**Checks done**

- Both app queries compile against the real tables.
- All Python files pass a syntax check.
- The values the code relies on match the data: sentiment labels `positive, mixed, negative, neutral`; channels `Phone, Email, Chat`; every review matches a branch; `rating` is `NUMBER(38,0)`.
- Session setup: role `ACCOUNTADMIN`, warehouse `COMPUTE_WH` (listed in `SHOW WAREHOUSES`), and compute pool `SYSTEM_COMPUTE_POOL_CPU`, which is the account default and is listed in `SHOW COMPUTE POOLS`.

**To run it:** open `ai-insights-dashboard/streamlit_app.py` and click **Run**. The agent can't start the app. First run failed with `TypeError: Page.__init__() got an unexpected keyword argument 'help'`; fixed by removing `help=` from both `st.Page(...)` calls. Both pages were then tested with Streamlit's AppTest using stubbed sample data and ran without errors, including with filters applied. The app's database and schema come from App Settings; set them to `AVELTO_RENTALS.GOLD` there if the app should live in that schema.

## Project files

```
ai-insights-dashboard/
├── .streamlit/config.toml
├── app_pages/
│   ├── reviews.py
│   └── tickets.py
├── data.py
├── pyproject.toml        (default Workspace template, unchanged)
├── snowflake.yml
└── streamlit_app.py      (entry file, main_file)
```

## How the .py files are connected (and why there are four)

Follow-up question: *"Can you explain how all these .py files are connected. Why do we use 4 .py files instead of just one."*

There are four files because each does one job: one sets up the app, one fetches data, and one draws each page.

```
streamlit_app.py            ← entry point (snowflake.yml: main_file)
 ├─ imports data.py         (only for the "Reload data" button)
 ├─ st.navigation([...])    → chooses which page to show
 └─ page.run()
      ├─ app_pages/tickets.py  ── imports load_tickets  from data.py
      └─ app_pages/reviews.py  ── imports load_reviews  from data.py
                                          │
                            data.py ── st.connection("snowflake") → SQL → cached DataFrame
```

**What each file does**

| File | Job | Shows anything itself? |
|---|---|---|
| `streamlit_app.py` | Sets up the page, defines the two pages and the top menu, draws the title and the sidebar **Reload data** button, then calls `page.run()` | Only the parts shared by both pages |
| `data.py` | Holds the two fixed SQL queries, the Snowflake connection and the cached loaders. It also works out the extra columns, such as PII counts, mismatches and the sentiment score | No |
| `app_pages/tickets.py` | Filters, headline numbers, charts and tables for tickets | Yes, the Support tickets page |
| `app_pages/reviews.py` | The same for reviews | Yes, the Reviews page |

**What happens on each click.** Streamlit reruns the script from the top whenever you change a widget. Snowflake starts at `streamlit_app.py`, the file `snowflake.yml` names as `main_file`. It builds the menu, then `page.run()` runs only the page file you're on. That page calls `load_tickets()` or `load_reviews()` from `data.py`. The first call queries Snowflake; later calls return the cached copy for an hour. **Reload data** calls `clear_data_cache()`, which empties that cache so the next call queries Snowflake again.

**Why not one file**

1. **Only the page you're viewing runs.** With `st.navigation`, the reviews code doesn't run while you're on the tickets page. In a single file you'd need a big `if page == ...` block to get the same effect.
2. **SQL and data logic live in one place.** Both pages share the connection, caching and the Reload button. If a column name changes in Snowflake, you fix it in `data.py` only, not in two pages.
3. **Each file stays small enough to read.** The page files are about 160 lines each. Merged, it would be about 400 lines mixing SQL, data prep and UI, and harder to change without breaking something.
4. **Adding a page is simple.** You create `app_pages/new_page.py`, add one `st.Page(...)` line in `streamlit_app.py`, and add the file to `artifacts` in `snowflake.yml`.
5. **It follows Streamlit's recommended layout for multi-page apps:** an entry file, an `app_pages/` folder (not `pages/`, which triggers older auto-discovery) and a shared module for cached helpers.

**One requirement:** every file must be listed under `artifacts` in `snowflake.yml`, because only listed files are deployed. If you add a page and forget to list it, the app fails with "file not found".

A single file would still work for an app this size; splitting it is about making it easier to maintain, not about whether it runs.

## SQL used

### 1. Session role and warehouse

```sql
SELECT CURRENT_ROLE() AS primary_role, CURRENT_WAREHOUSE() AS active_warehouse;
```

Result: `ACCOUNTADMIN`, `COMPUTE_WH`.

### 2. Account default Streamlit compute pool

```sql
SHOW PARAMETERS LIKE 'DEFAULT_STREAMLIT_COMPUTE_POOL' IN ACCOUNT;
```

Result: `SYSTEM_COMPUTE_POOL_CPU`.

### 3. Confirm the warehouse and pool are available

```sql
SHOW WAREHOUSES LIKE 'COMPUTE_WH';
SHOW COMPUTE POOLS;
```

Result: `COMPUTE_WH` is listed. The pools are `SYSTEM_COMPUTE_POOL_CPU` and `SYSTEM_COMPUTE_POOL_GPU`.

### 4. Compile-check the app's queries (`only_compile`, not executed)

```sql
SELECT ticket_id, customer_id, reservation_id, category, ai_category, channel, status,
       created_date, ticket_body_redacted, body_contains_email, body_contains_phone
FROM AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED;

SELECT r.review_id, r.customer_id, r.branch_id, b.branch_name, r.rating, r.language,
       r.review_text, r.review_text_en, r.sentiment, r.review_date
FROM AVELTO_RENTALS.SILVER.REVIEWS_ENRICHED r
LEFT JOIN AVELTO_RENTALS.SILVER.STG_BRANCHES b ON b.branch_id = r.branch_id;
```

Result: both `SQL compiled successfully.`

### 5. Check the values the code depends on

```sql
SELECT (SELECT LISTAGG(DISTINCT sentiment, ',') FROM AVELTO_RENTALS.SILVER.REVIEWS_ENRICHED) sentiments,
       (SELECT COUNT_IF(b.branch_name IS NULL)
          FROM AVELTO_RENTALS.SILVER.REVIEWS_ENRICHED r
          LEFT JOIN AVELTO_RENTALS.SILVER.STG_BRANCHES b ON b.branch_id = r.branch_id) unmatched_branches,
       (SELECT LISTAGG(DISTINCT channel, ',') FROM AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED) channels,
       (SELECT SYSTEM$TYPEOF(MAX(rating)) FROM AVELTO_RENTALS.SILVER.REVIEWS_ENRICHED) rating_type;
```

Result: `positive,mixed,negative,neutral` | `0` | `Phone,Email,Chat` | `NUMBER(38,0)`.

## Python code and config


### `snowflake.yml`

```yaml
# created-by: streamlit-in-workspaces; skill-version=1.0.0
definition_version: 2
entities:
  streamlit_app:
    type: streamlit
    query_warehouse: "COMPUTE_WH"
    compute_pool: "SYSTEM_COMPUTE_POOL_CPU"
    main_file: streamlit_app.py
    artifacts:
      - pyproject.toml
      - streamlit_app.py
      - data.py
      - app_pages/tickets.py
      - app_pages/reviews.py
      - .streamlit/config.toml
```

### `streamlit_app.py`

```python
import os

import streamlit as st

from data import clear_data_cache

st.set_page_config(page_title="Avelto AI insights", page_icon=":material/insights:", layout="wide")

page = st.navigation(
    [
        st.Page(
            "app_pages/tickets.py",
            title="Support tickets",
            icon=":material/support_agent:",
        ),
        st.Page(
            "app_pages/reviews.py",
            title="Reviews",
            icon=":material/reviews:",
        ),
    ],
    position="top",
)

st.title(f"Avelto AI insights: {page.title}")

with st.sidebar:
    st.button(
        "Reload data",
        icon=":material/refresh:",
        on_click=clear_data_cache,
        help="Clear the 1-hour cache and re-read the enriched tables (no AI functions are re-run).",
    )
    st.caption(f"Snowflake connection TTL: {os.getenv('SNOWFLAKE_CONNECTION_TTL') or 'default'}")

page.run()
```

### `data.py`

```python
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
```

### `app_pages/tickets.py`

```python
import altair as alt
import streamlit as st

from data import load_tickets

st.caption(
    "Source: AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED. Ticket text is shown redacted only "
    "(AI_REDACT of names, emails and phone numbers). Categories come from AI_CLASSIFY."
)

tickets = load_tickets()

# ---- Filters -------------------------------------------------------------------------------
with st.sidebar:
    st.header("Ticket filters")
    channels = st.multiselect("Channel", sorted(tickets["channel"].dropna().unique()))
    statuses = st.multiselect("Status", sorted(tickets["status"].dropna().unique()))
    categories = st.multiselect("AI category", sorted(tickets["ai_category"].dropna().unique()))
    min_d, max_d = tickets["created_date"].min(), tickets["created_date"].max()
    date_range = st.date_input("Created between", value=(min_d, max_d), min_value=min_d, max_value=max_d)

df = tickets
if channels:
    df = df[df["channel"].isin(channels)]
if statuses:
    df = df[df["status"].isin(statuses)]
if categories:
    df = df[df["ai_category"].isin(categories)]
if isinstance(date_range, tuple) and len(date_range) == 2:
    df = df[(df["created_date"] >= date_range[0]) & (df["created_date"] <= date_range[1])]

if df.empty:
    st.info("No tickets match the current filters.")
    st.stop()

# ---- KPIs ----------------------------------------------------------------------------------
k1, k2, k3, k4 = st.columns(4)
k1.metric("Tickets", f"{len(df):,}")
k2.metric("Tickets with PII", f"{df['has_pii'].mean():.0%}")
k3.metric("PII items redacted", f"{int(df['pii_items'].sum()):,}")
k4.metric("AI vs source category mismatches", f"{int(df['category_mismatch'].sum()):,}")

# ---- Category volume and PII ---------------------------------------------------------------
by_cat = (
    df.groupby("ai_category")
    .agg(
        tickets=("ticket_id", "count"),
        redaction_rate=("has_pii", "mean"),
        pii_items=("pii_items", "sum"),
        names=("names", "sum"),
        emails=("emails", "sum"),
        phones=("phones", "sum"),
    )
    .reset_index()
    .sort_values("tickets", ascending=False)
)
by_cat["pii_per_ticket"] = by_cat["pii_items"] / by_cat["tickets"]

left, right = st.columns(2)
with left:
    with st.container(border=True):
        st.subheader("Tickets by AI category")
        st.altair_chart(
            alt.Chart(by_cat)
            .mark_bar()
            .encode(
                x=alt.X("tickets:Q", title="Tickets"),
                y=alt.Y("ai_category:N", sort="-x", title=None),
                tooltip=["ai_category", "tickets"],
            ),
            use_container_width=True,
        )
with right:
    with st.container(border=True):
        st.subheader("Redaction rate by category")
        st.altair_chart(
            alt.Chart(by_cat)
            .mark_bar(color="#d62728")
            .encode(
                x=alt.X("redaction_rate:Q", title="Tickets with PII", axis=alt.Axis(format="%"), scale=alt.Scale(domain=[0, 1])),
                y=alt.Y("ai_category:N", sort="-x", title=None),
                tooltip=["ai_category", alt.Tooltip("redaction_rate:Q", format=".0%"), "pii_items"],
            ),
            use_container_width=True,
        )

with st.container(border=True):
    st.subheader("PII by category")
    st.dataframe(
        by_cat[["ai_category", "tickets", "redaction_rate", "pii_items", "pii_per_ticket", "names", "emails", "phones"]],
        hide_index=True,
        use_container_width=True,
        column_config={
            "ai_category": "AI category",
            "tickets": "Tickets",
            "redaction_rate": st.column_config.ProgressColumn("Redaction rate", format="percent", min_value=0, max_value=1),
            "pii_items": "PII items",
            "pii_per_ticket": st.column_config.NumberColumn("PII per ticket", format="%.2f"),
            "names": "Names",
            "emails": "Emails",
            "phones": "Phones",
        },
    )

# ---- AI vs source category ------------------------------------------------------------------
with st.container(border=True):
    st.subheader("AI category vs source category")
    mism = df[df["category_mismatch"]]
    if mism.empty:
        st.write("AI_CLASSIFY agrees with the source category for every ticket in the current filter.")
    else:
        summary = mism.groupby(["category", "ai_category"]).size().reset_index(name="tickets")
        st.dataframe(
            summary,
            hide_index=True,
            use_container_width=True,
            column_config={"category": "Source category", "ai_category": "AI category", "tickets": "Tickets"},
        )
        with st.expander(f"Show the {len(mism)} mismatched tickets"):
            st.dataframe(
                mism[["ticket_id", "category", "ai_category", "ticket_body_redacted"]],
                hide_index=True,
                use_container_width=True,
                column_config={
                    "ticket_id": "Ticket",
                    "category": "Source category",
                    "ai_category": "AI category",
                    "ticket_body_redacted": st.column_config.TextColumn("Ticket text (redacted)", width="large"),
                },
            )

# ---- Ticket browser -----------------------------------------------------------------------
with st.container(border=True):
    st.subheader("Ticket browser")
    search = st.text_input("Search redacted ticket text", placeholder="e.g. won't start, scratch, refund")
    view = df
    if search:
        view = view[view["ticket_body_redacted"].str.contains(search, case=False, regex=False, na=False)]
    st.dataframe(
        view.sort_values("ticket_id")[
            ["ticket_id", "created_date", "channel", "status", "ai_category", "category", "pii_items", "ticket_body_redacted"]
        ],
        hide_index=True,
        use_container_width=True,
        column_config={
            "ticket_id": "Ticket",
            "created_date": "Created",
            "channel": "Channel",
            "status": "Status",
            "ai_category": "AI category",
            "category": "Source category",
            "pii_items": "PII items",
            "ticket_body_redacted": st.column_config.TextColumn("Ticket text (redacted)", width="large"),
        },
    )
    st.caption(f"{len(view):,} tickets shown.")
```

### `app_pages/reviews.py`

```python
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
```

### `pyproject.toml`

```toml
# Streamlit in Snowflake apps run with a pre-installed version of the Streamlit library.
# To use a different version of the Streamlit library, you must add an External Access Integration to allow package downloads from PyPI or from another repository.
# Please visit the Streamlit in Snowflake docs (https://docs.snowflake.com/en/developer-guide/streamlit/features/external-access) to learn more on how to set up an External Access Integration.
# If a package repository server is not reachable and the pyproject.toml file has not been modified, the app will fall back to the default version of the Streamlit library.

[project]
name = "streamlit-app"
requires-python = ">= 3.11"
version = "0.0.1"
description = ""
dependencies = [
    "streamlit[snowflake]>=1.54.0"
]

[tool.uv]
# earlier versions of numba require a python version < 3.11
constraint-dependencies = ["numba>=0.56.0"]
```

### `.streamlit/config.toml`

```toml
# This file can be used to set a custom theme for your Streamlit. See
# https://docs.streamlit.io/develop/concepts/configuration/theming for more
# information.
```
