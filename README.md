# Snowflake Using AI: Avelto Rentals

An end-to-end Snowflake project for a car-rental business, Avelto Rentals, built by prompting an AI assistant. It takes raw files through a Bronze / Silver / Gold (medallion) pipeline, enriches free text with Snowflake Cortex AI Functions, and presents the results in a Streamlit dashboard. The prompts and their outputs are kept in the repository next to the code.

## Architecture

```mermaid
flowchart LR
    SRC["Source files<br/>CSV + JSON"] --> B["BRONZE<br/>raw tables"]
    B --> S["SILVER STG_*<br/>dynamic tables, 1 min lag"]
    S --> G["GOLD<br/>star schema, 3 min lag"]
    S --> E["SILVER *_ENRICHED<br/>Cortex AI results"]
    E --> D["Streamlit dashboard"]
```

| Layer | Contents |
|---|---|
| **Bronze** | Source data as received: all-`VARCHAR` tables, plus one `VARIANT` column for the reservation JSON |
| **Silver** | Typed, trimmed and standardised tables with data-quality flags. Bad rows are flagged, not dropped |
| **Gold** | `FACT_RESERVATIONS`, five dimensions and a branch/category availability bridge |
| **Enriched** | `SUPPORT_TICKETS_ENRICHED` and `REVIEWS_ENRICHED`, stored in the Silver schema |

Everything lives in the `AVELTO_RENTALS` database.

## Data

| Source | Files | Rows |
|---|---|---|
| FleetOps | `customers`, `cars`, `branches`, `car_categories`, `countries`, `currencies`, `branch_category_availability` | 500 customers, 210 cars, 10 branches, 7 countries |
| BookWave | `reservations_export.json` | 2,000 reservations with nested payments |
| Unstructured | `reviews.csv` (English, German, Spanish, French) | 1,400 |
| Unstructured | `support_tickets.csv` (English) | 300 |
| Unstructured | `policy_documents/*.md` | 6 documents, not yet used |

`cars_fleet_expansion.csv` is marked superseded and is not loaded.

## Cortex AI Functions

| Function | Used for |
|---|---|
| `AI_CLASSIFY` | Assigning each support ticket to one of 8 categories |
| `AI_REDACT` | Removing names, emails and phone numbers from ticket text |
| `AI_SENTIMENT` | Labelling reviews positive, negative, neutral or mixed |
| `AI_TRANSLATE` | Translating the 113 non-English reviews into English |
| `AI_SUMMARIZE_AGG` | Summarising tickets by customer or by car model |

Cost-related design choices:

- Translation has its own incremental dynamic table (`STG_REVIEW_TRANSLATIONS`), so only new or changed reviews are translated.
- The enriched tables are plain `CREATE TABLE AS SELECT` tables. They do not refresh on their own; rerunning a script calls the AI functions again on every row.
- The dashboard reads stored results only and calls no AI functions.

## Dashboard

[`ai-insights-dashboard/`](ai-insights-dashboard/) is a two-page Streamlit in Snowflake app.

- **Support tickets:** categories, redaction rates, AI versus source category mismatches, and a search over redacted text.
- **Reviews:** sentiment by rating and branch, cases where sentiment and star rating disagree, and translations.

It needs `SUPPORT_TICKETS_ENRICHED`, `REVIEWS_ENRICHED` and `STG_BRANCHES`. Deployment settings are in [`snowflake.yml`](ai-insights-dashboard/snowflake.yml) (warehouse `COMPUTE_WH`, compute pool `SYSTEM_COMPUTE_POOL_CPU`).

## Repository layout

| Path | Contents |
|---|---|
| [`Source_Data/`](Source_Data/) | Input files |
| [`bronze/`](bronze/) | Setup and load SQL, one file per table |
| [`silver/`](silver/) | Silver and enrichment SQL, analysis queries, [layer documentation](silver/Silver%20layer%20documentation.md) |
| [`gold/`](gold/) | [Star schema documentation](gold/Gold%20layer%20star%20schema%20documentation%20-%20current%20build.md); `old_trial/` holds an earlier attempt |
| [`ai-insights-dashboard/`](ai-insights-dashboard/) | Streamlit app |
| [`10-Load Data to Bronze/`](10-Load%20Data%20to%20Bronze/) | Prompt log: Bronze |
| [`12-Load Data to Silver/`](12-Load%20Data%20to%20Silver/) | Prompt log: Silver |
| [`14-Load Data to Gold/`](14-Load%20Data%20to%20Gold/) | Prompt log: Gold, including the original Gold SQL |
| [`16-Snowflake Cortex AI Functions/`](16-Snowflake%20Cortex%20AI%20Functions/) | Prompt log: AI functions and dashboard |
| [`.cortex/plans/`](.cortex/plans/) | Plans saved by the AI assistant |

## Getting started

### Prerequisites

- A Snowflake account with Cortex AI Functions available
- A warehouse named `COMPUTE_WH`
- A role that can create databases, schemas, stages, tables and dynamic tables
- A Snowflake Workspace, or a client that supports `PUT` (Snowflake CLI, SnowSQL or the VS Code extension)

The scripts are a record of what was run, not a one-command installer. Read the notes in each step before running them.

### 1. Bronze

1. Run [`bronze/00_SETUP.sql`](bronze/00_SETUP.sql).
2. Run the eight FleetOps and BookWave table scripts. Their `PUT` statements contain an absolute local path, so change it to your own clone.
3. Before loading reviews and tickets, create the stage and file format they use, which `00_SETUP.sql` does not include:

   ```sql
   CREATE STAGE IF NOT EXISTS AVELTO_RENTALS.BRONZE.LANDING;
   CREATE OR REPLACE FILE FORMAT AVELTO_RENTALS.BRONZE.FF_CSV
     TYPE = CSV SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"'
     TRIM_SPACE = FALSE EMPTY_FIELD_AS_NULL = FALSE ENCODING = 'UTF8';
   ```

4. Run `BRONZE_REVIEWS.sql` and `BRONZE_SUPPORT_TICKETS.sql`. Their `COPY FILES` statements read from a Workspace named `snowflake-using-ai`.

### 2. Silver

Run the `STG_*.sql` files in [`silver/`](silver/). `STG_REVIEW_TRANSLATIONS.sql` must run before `STG_REVIEWS.sql`; the others can run in any order.

### 3. Gold

There is no standalone Gold script yet. The SQL that first built the seven tables is in the [Gold prompt 1 log](14-Load%20Data%20to%20Gold/prompt-1%20and%20output%20and%20SQLs.md); create the `AVELTO_RENTALS.GOLD` schema first.

That SQL is older than the [current Gold documentation](gold/Gold%20layer%20star%20schema%20documentation%20-%20current%20build.md), which describes additional and renamed columns (for example `IS_ONE_WAY`, `BOOKED_ON_DATE` and `CATEGORY_NAME`). Running it will not reproduce the documented schema exactly.

### 4. AI enrichment

Run [`SUPPORT_TICKETS_ENRICHED.sql`](silver/SUPPORT_TICKETS_ENRICHED.sql) and [`REVIEWS_ENRICHED.sql`](silver/REVIEWS_ENRICHED.sql). Both consume Cortex credits, as do `STG_REVIEW_TRANSLATIONS.sql`, `sentiment_reviews.sql` and `summarize_customer_tickets.sql`.

### 5. Dashboard

Deploy `ai-insights-dashboard/` as a Streamlit in Snowflake app, from the Workspace or with the Snowflake CLI.

## Cost control

Dynamic tables with short target lags keep using warehouse credits. Suspend them when you are not working on the project:

```sql
ALTER DYNAMIC TABLE AVELTO_RENTALS.SILVER.STG_CUSTOMERS SUSPEND;  -- repeat per table; RESUME to restart
```

The statements for the original 15 tables are in the [suspend log](14-Load%20Data%20to%20Gold/prompt-5%20-%20suspend%20all%20dynamic%20tables.md). It does not cover the review and support-ticket tables added later.

## Data protection

`STG_CUSTOMERS` and `DIM_CUSTOMERS` hold unmasked personal data, and no masking or row-access policy is applied. Ticket text is redacted only in `SUPPORT_TICKETS_ENRICHED`; the Bronze and `STG_SUPPORT_TICKETS` copies still contain the original text.

## Known limitations

- Only the first payment of each reservation is kept (each currently has exactly one).
- USD amounts use current exchange rates, not the rate on the payment date.
- Dimensions keep no history, and there is no date dimension.
- The source data has overlapping bookings for the same car and some renters under the minimum age. These are not filtered out.
- Machine translation can misspell branch names, so join on `branch_id`.
- The Silver documentation covers the original eight tables, not the review and ticket tables.
