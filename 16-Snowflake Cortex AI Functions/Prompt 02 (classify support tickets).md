
```text
Prompt 02 (classify support tickets)
-----------------------------------
Write SQL using AI_CLASSIFY to assign each row in support_tickets a category,
based on the ticket_body column. Use this category list: Billing Question,
Vehicle Issue, General Feedback, Roadside Assistance, Damage Claim, Account
Access, Refund Request, Booking Change. Return ticket_id, ticket_body, and
the assigned category. Run it and show me the first 10 rows.
```

## Output

Here's the `AI_CLASSIFY` query, run against all 300 tickets in `SILVER.STG_SUPPORT_TICKETS`:

```sql
SELECT
    ticket_id,
    ticket_body,
    AI_CLASSIFY(
        ticket_body,
        ['Billing Question', 'Vehicle Issue', 'General Feedback', 'Roadside Assistance',
         'Damage Claim', 'Account Access', 'Refund Request', 'Booking Change']
    ):labels[0]::STRING AS assigned_category
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS
ORDER BY ticket_id;
```

`AI_CLASSIFY` returns an object shaped like `{"labels": ["..."]}`, so `:labels[0]::STRING` pulls out the single assigned category as text.

**First 10 rows**

| ticket_id | ticket_body | assigned_category |
|---|---|---|
| 1 | The Porsche 911 I picked up under reservation #1902 has a check-engine light on. Please advise, my contact number is +1-210-343-3218x1960. | Vehicle Issue |
| 2 | Suggestion: it would help to have a mobile check-in option, would have made reservation #1108 even faster. | General Feedback |
| 3 | Just wanted to say the pickup experience for reservation #212 was smooth, great job by the Suttonburgh Branch team! | General Feedback |
| 4 | Just wanted to say the pickup experience for reservation #1020 was smooth, great job by the Davidstad Branch team! | General Feedback |
| 5 | Hi, this is Cody Hendricks. I was charged twice for reservation #546. Please refund the duplicate charge. You can reach me at 001-783-550-3056x413 or pfoster@example.com. | Refund Request |
| 6 | Just wanted to say the pickup experience for reservation #828 was smooth, great job by the North Valerie Branch team! | General Feedback |
| 7 | Requesting a refund for reservation #N/A since we had to cancel due to a flight delay. Email is tasha01@example.net. | Refund Request |
| 8 | I can't log into my Avelto account anymore, my registered email is harrellkenneth@example.net. Can you help me reset access? | Account Access |
| 9 | The Honda Civic I picked up under reservation #N/A has a check-engine light on. Please advise, my contact number is 793.625.2880x95701. | Vehicle Issue |
| 10 | Filing a damage report for reservation #799 - a small scratch on the rear bumper of the Nissan Altima was already there at pickup. | Damage Claim |

**Compared with the existing `category` column:** the run also returned each ticket's existing `category`. The AI label matches it on **283 of 300 tickets (94%)**, and every ticket got a label (no NULLs).

All 17 differences are the same pattern: "I was charged twice for reservation #… Please refund the duplicate charge." The source data files these as **Billing Question**, but `AI_CLASSIFY` calls them **Refund Request**; ticket 5 above is one of them. The text supports either reading.

To make those land in Billing Question, a short description could be passed for the two labels, for example: "Billing Question: wrong, unrecognised or duplicate charges" and "Refund Request: money back after a cancellation". Running this used Cortex credits for all 300 tickets.

## Commands and SQL used

### 1. Look up the AI_CLASSIFY syntax

```bash
cortex search docs "AI_CLASSIFY function syntax categories labels output"
```

The full reference page was then read from `https://docs.snowflake.com/en/sql-reference/functions/ai_classify.md`. Syntax: `AI_CLASSIFY(<input>, <list_of_categories> [, <config_object>] [, <return_error_details>])`; it returns an object whose `labels` array has exactly one element in the default single-label mode.

### 2. Check that the current role can call AI_CLASSIFY (result: `authorized: true`)

```sql
-- Analyses privileges only; it does not call the function or use credits
SELECT EXPLAIN_PRIVILEGES(statement => $$SELECT AI_CLASSIFY('x',['a','b'])$$, missing_only => true) AS ai_classify;
```

### 3. Estimate the input size

```sql
-- Result: 300 rows; the token columns came back NULL, so no token estimate was available.
-- The tickets are one or two sentences each, so the run was treated as small.
SELECT COUNT(*) rows_,
       ROUND(AVG(AI_COUNT_TOKENS('ai_classify', ticket_body))) avg_tokens,
       SUM(AI_COUNT_TOKENS('ai_classify', ticket_body)) total_tokens
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS;
```

### 4. Compile-check the query (result: compiled successfully)

The query shown in the Output section was first validated with `only_compile = true`, which checks syntax without running the model.

### 5. Run the classification on all 300 tickets

The run added the existing `category` column, so the AI labels could be compared with it:

```sql
SELECT
    ticket_id,
    ticket_body,
    AI_CLASSIFY(
        ticket_body,
        ['Billing Question', 'Vehicle Issue', 'General Feedback', 'Roadside Assistance',
         'Damage Claim', 'Account Access', 'Refund Request', 'Booking Change']
    ):labels[0]::STRING AS assigned_category,
    category AS source_category
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS
ORDER BY ticket_id;
```

### 6. Compare AI labels with the source categories (shell)

The 300 result rows were saved as JSON by the query tool and compared with Python:

```bash
python3 -c "
import json,collections
d=json.load(open('<saved query result>.json'))
rows=d['rows']
a=[(r[2],r[3]) for r in rows]          # (assigned_category, source_category)
print('rows',len(a),'nulls',sum(x is None for x,_ in a),'match',sum(x==y for x,y in a))
for (s,ai),n in collections.Counter((y,x) for x,y in a if x!=y).most_common(): print(n,'| source:',s,'| ai:',ai)
"
```

Result: `rows 300 nulls 0 match 283`, and `17 | source: Billing Question | ai: Refund Request`.

The same comparison can be done in SQL alone:

```sql
SELECT source_category, assigned_category, COUNT(*) AS tickets
FROM (
    SELECT category AS source_category,
           AI_CLASSIFY(ticket_body,
               ['Billing Question', 'Vehicle Issue', 'General Feedback', 'Roadside Assistance',
                'Damage Claim', 'Account Access', 'Refund Request', 'Booking Change']
           ):labels[0]::STRING AS assigned_category
    FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS
)
GROUP BY 1, 2
ORDER BY (source_category = assigned_category), tickets DESC;
```

This SQL version was compile-checked but not run: running it would call `AI_CLASSIFY` on all 300 tickets again and use credits a second time.



Add the output and all commands/SQLs to "16-Snowflake Cortex AI Functions/Prompt 02 (classify support tickets).md" file.






