```text
Prompt 11 (enriched support tickets and reviews tables)
-------------------------------------------------------
Now combine all of that into one enriched table. Create a new table called
support_tickets_enriched from support_tickets, adding
  - a category column (AI_CLASSIFY),
  - a redacted ticket_body column (AI_REDACT) instead of the raw body,
  - and keep the other columns as-is.
Separately, create reviews_enriched from reviews, adding
  - a sentiment column (AI_SENTIMENT)
  - and a translated review_text column (AI_TRANSLATE, only where language is not 'en',
    otherwise just copy the original text).
Run both and show me row counts to confirm they match the source tables.
```

## Output

Both tables were created in the SILVER schema, and their **row counts match the source tables exactly**.

| table | source rows | enriched rows | unique IDs | NULL AI values |
|---|---|---|---|---|
| `AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED` | 300 (`STG_SUPPORT_TICKETS`) | 300 | 300 | 0 |
| `AVELTO_RENTALS.SILVER.REVIEWS_ENRICHED` | 1,400 (`STG_REVIEWS`) | 1,400 | 1,400 | 0 |

Scripts: `silver/SUPPORT_TICKETS_ENRICHED.sql`, `silver/REVIEWS_ENRICHED.sql`.

### Design choices

- **Plain tables (`CREATE TABLE ... AS SELECT`), not dynamic tables.** Each AI function runs once: 300 AI_CLASSIFY + 300 AI_REDACT + 1,400 AI_SENTIMENT calls. Both source tables refresh in FULL mode, so a dynamic table built on them would re-run the AI on every row whenever anything changed. The trade-off is that these tables do **not** update when new tickets or reviews arrive. Rerunning the scripts rebuilds them and runs the AI on all rows again.
- **Tickets: AI_CLASSIFY runs on the original text,** before redaction, so placeholders can't affect the category. The source `category` column is kept for comparison.
- **Tickets: the raw `ticket_body` is dropped;** `ticket_body_redacted` takes its place. The flags `body_contains_email` and `body_contains_phone` are kept and still describe the original text.
- **Reviews: the translation is reused.** `STG_REVIEWS.review_text_en` already holds AI_TRANSLATE output for non-English reviews and a copy of the original for English ones (Prompt 08), so nothing was translated a second time.
- **Reviews: AI_SENTIMENT runs on the original `review_text`.** It handles German, French and Spanish; Prompt 04 showed it reading them correctly.

### SUPPORT_TICKETS_ENRICHED

**Columns**

| column | source |
|---|---|
| ticket_id, customer_id, reservation_id, category, channel, status, created_date | STG_SUPPORT_TICKETS, as-is |
| **ai_category** | AI_CLASSIFY of the original ticket_body (8 labels from Prompt 02) |
| **ticket_body_redacted** | AI_REDACT of names, emails and phone numbers (replaces ticket_body) |
| is_known_customer, is_known_reservation, reservation_matches_customer, body_contains_email, body_contains_phone | STG_SUPPORT_TICKETS, as-is |

**ai_category distribution**

| ai_category | tickets | differs from source category |
|---|---|---|
| Refund Request | 50 | 17 |
| Vehicle Issue | 44 | 0 |
| General Feedback | 39 | 0 |
| Account Access | 36 | 0 |
| Damage Claim | 36 | 0 |
| Roadside Assistance | 36 | 0 |
| Billing Question | 32 | 0 |
| Booking Change | 27 | 0 |

The 17 differences are the same "charged twice, please refund" tickets as in Prompt 03: the source says Billing Question, AI_CLASSIFY says Refund Request.

**Redaction check**

| check | tickets |
|---|---|
| emails left in redacted text | 0 |
| phone numbers left in redacted text | 0 |
| tickets with `[EMAIL]` (original text had an email: 94) | 94 |
| tickets with `[PHONE_NUMBER]` (phone pattern flagged: 74) | 86 |
| tickets with `[NAME]` | 43 |

There are 86 phone placeholders but only 74 flagged tickets because the `body_contains_phone` pattern misses numbers without separators, such as `7068762676`. AI_REDACT caught those as well, so the flag under-counts phone numbers.

### REVIEWS_ENRICHED

**Columns**

| column | source |
|---|---|
| review_id, reservation_id, customer_id, car_id, branch_id, rating, language, review_text | STG_REVIEWS, as-is |
| **review_text_en** | STG_REVIEWS: AI_TRANSLATE where language <> 'en', otherwise a copy of review_text |
| **sentiment** | AI_SENTIMENT overall label of review_text |
| review_date, is_valid_rating, is_known_customer, is_known_car, is_known_branch, is_known_reservation, reservation_matches_customer | STG_REVIEWS, as-is |

**sentiment distribution**

| sentiment | reviews |
|---|---|
| positive | 896 |
| negative | 301 |
| mixed | 176 |
| neutral | 27 |

`review_text_en`: all 1,400 rows filled. The 113 non-English reviews hold translations, and none of them is just a copy of the original.

## SQL used

### 1. Create SUPPORT_TICKETS_ENRICHED

```sql
CREATE TABLE AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED AS
SELECT
    ticket_id,
    customer_id,
    reservation_id,
    category,
    AI_CLASSIFY(ticket_body,
        ['Billing Question', 'Vehicle Issue', 'General Feedback', 'Roadside Assistance',
         'Damage Claim', 'Account Access', 'Refund Request', 'Booking Change']
    ):labels[0]::VARCHAR                                        AS ai_category,
    channel,
    status,
    created_date,
    AI_REDACT(ticket_body, ['NAME', 'EMAIL', 'PHONE_NUMBER'])   AS ticket_body_redacted,
    is_known_customer,
    is_known_reservation,
    reservation_matches_customer,
    body_contains_email,
    body_contains_phone
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS;
```

Result: `Table SUPPORT_TICKETS_ENRICHED successfully created.` The saved script uses `CREATE OR REPLACE TABLE` so it can be rerun.

### 2. Create REVIEWS_ENRICHED

```sql
CREATE TABLE AVELTO_RENTALS.SILVER.REVIEWS_ENRICHED AS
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
```

Result: `Table REVIEWS_ENRICHED successfully created.` The saved script uses `CREATE OR REPLACE TABLE`.

### 3. Compare row counts with the source tables and check for NULLs

```sql
SELECT 'SUPPORT_TICKETS' AS dataset,
       (SELECT COUNT(*) FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS) AS source_rows,
       COUNT(*) AS enriched_rows,
       COUNT(DISTINCT ticket_id) AS distinct_ids,
       COUNT_IF(ai_category IS NULL) AS null_ai_col_1,
       COUNT_IF(ticket_body_redacted IS NULL) AS null_ai_col_2,
       COUNT_IF(body_contains_email AND ticket_body_redacted ILIKE '%@%') AS leftover_check
FROM AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED
UNION ALL
SELECT 'REVIEWS',
       (SELECT COUNT(*) FROM AVELTO_RENTALS.SILVER.STG_REVIEWS),
       COUNT(*), COUNT(DISTINCT review_id),
       COUNT_IF(sentiment IS NULL), COUNT_IF(review_text_en IS NULL),
       COUNT_IF(language <> 'en' AND review_text_en = review_text)
FROM AVELTO_RENTALS.SILVER.REVIEWS_ENRICHED;
```

| dataset | source_rows | enriched_rows | distinct_ids | null_ai_col_1 | null_ai_col_2 | leftover_check |
|---|---|---|---|---|---|---|
| SUPPORT_TICKETS | 300 | 300 | 300 | 0 | 0 | 0 |
| REVIEWS | 1400 | 1400 | 1400 | 0 | 0 | 0 |

For tickets, `null_ai_col_1` / `null_ai_col_2` are `ai_category` / `ticket_body_redacted`, and `leftover_check` counts emails left in the redacted text. For reviews, they are `sentiment` / `review_text_en`, and `leftover_check` counts non-English reviews whose "translation" is just the original text.

### 4. Distribution of ai_category and sentiment

```sql
SELECT 'ai_category' col, ai_category val, COUNT(*) n, COUNT_IF(ai_category <> category) differs_from_source
FROM AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED GROUP BY 1,2
UNION ALL
SELECT 'sentiment', sentiment, COUNT(*), NULL
FROM AVELTO_RENTALS.SILVER.REVIEWS_ENRICHED GROUP BY 1,2
ORDER BY 1, 3 DESC;
```

Result: shown in the ai_category and sentiment distribution tables above.

### 5. Check the redacted text for leftover phone numbers

```sql
SELECT COUNT_IF(REGEXP_LIKE(ticket_body_redacted, '.*[0-9]{3}[-.)][0-9]{3}[-.][0-9]{4}.*')) leftover_phones,
       COUNT_IF(body_contains_phone) had_phone,
       COUNT_IF(ticket_body_redacted ILIKE '%[PHONE_NUMBER]%') phone_placeholders,
       COUNT_IF(body_contains_email) had_email,
       COUNT_IF(ticket_body_redacted ILIKE '%[EMAIL]%') email_placeholders,
       COUNT_IF(ticket_body_redacted ILIKE '%[NAME]%') name_placeholders
FROM AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED;
```

Result: `leftover_phones = 0`, `had_phone = 74`, `phone_placeholders = 86`, `had_email = 94`, `email_placeholders = 94`, `name_placeholders = 43`.
