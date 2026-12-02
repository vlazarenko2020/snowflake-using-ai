```text
Prompt 12 (highest redaction rate (most PII))
---------------------------------------------
Query support_ticket_enriched to find the most common ticket categories and
identify which ones have the highest redaction rate (most PII)
```

## Output

The query groups `AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED` by `ai_category`. It counts the `[NAME]`, `[EMAIL]` and `[PHONE_NUMBER]` placeholders that AI_REDACT inserted into `ticket_body_redacted`. No AI functions are called; it only reads the stored results, so it costs no Cortex credits.

- **Redaction rate:** share of tickets in the category with at least one name, email or phone redacted.
- **PII per ticket:** average number of redacted items per ticket.

| ai_category | tickets | % of all | redaction rate | PII items | PII per ticket | names | emails | phones |
|---|---|---|---|---|---|---|---|---|
| Refund Request | 50 | 16.7% | 82.0% | **75** | **1.50** | 17 | 41 | 17 |
| Vehicle Issue | 44 | 14.7% | 40.9% | 18 | 0.41 | 0 | 0 | 18 |
| General Feedback | 39 | 13.0% | **0.0%** | 0 | 0.00 | 0 | 0 | 0 |
| Account Access | 36 | 12.0% | **100%** | 36 | 1.00 | 16 | 20 | 0 |
| Roadside Assistance | 36 | 12.0% | 52.8% | 19 | 0.53 | 0 | 0 | 19 |
| Damage Claim | 36 | 12.0% | 44.4% | 16 | 0.44 | 0 | 16 | 0 |
| Billing Question | 32 | 10.7% | **100%** | 32 | 1.00 | 0 | 0 | 32 |
| Booking Change | 27 | 9.0% | **100%** | 27 | 1.00 | 10 | 17 | 0 |

**Most common categories**

- **Refund Request leads** with 50 tickets (16.7%), followed by Vehicle Issue (44) and General Feedback (39).
- **Volume is spread fairly evenly:** no category goes above 17% or below 9% of tickets.

**Highest PII**

- **Refund Request carries the most PII:** 75 redacted items, 1.5 per ticket, and it is the only category with names, emails and phones. This comes from the 17 "charged twice, please refund" tickets, each of which has all three types (17 × 3 = 51). The other 24 refund tickets have one email each (24), giving 75 in total. The source data files those 17 tickets as Billing Question (see Prompt 03).
- **Account Access, Billing Question and Booking Change are redacted 100% of the time.** Every ticket in these categories contains exactly one item: an email or name for account and booking issues, a phone number for billing questions.
- **General Feedback contains no PII at all.**
- **Vehicle Issue, Roadside Assistance and Damage Claim are redacted about 40–53% of the time,** with one phone or email per redacted ticket.

Overall, customers include contact details when they want a reply about money or access, and feedback tickets have none.

These figures count the placeholders AI_REDACT inserted, so they reflect what it detected. The Prompt 11 checks found no emails or phone numbers left in the redacted text.

## SQL used

### 1. Ticket categories by volume and PII redaction rate

```sql
SELECT ai_category,
       COUNT(*) AS tickets,
       ROUND(100 * RATIO_TO_REPORT(COUNT(*)) OVER (), 1) AS pct_of_tickets,
       COUNT_IF(REGEXP_LIKE(ticket_body_redacted, '.*\\[(NAME|EMAIL|PHONE_NUMBER)\\].*')) AS tickets_redacted,
       ROUND(100 * tickets_redacted / tickets, 1) AS redaction_rate_pct,
       SUM(REGEXP_COUNT(ticket_body_redacted, '\\[(NAME|EMAIL|PHONE_NUMBER)\\]')) AS pii_items,
       ROUND(pii_items / tickets, 2) AS pii_per_ticket,
       SUM(REGEXP_COUNT(ticket_body_redacted, '\\[NAME\\]')) AS names,
       SUM(REGEXP_COUNT(ticket_body_redacted, '\\[EMAIL\\]')) AS emails,
       SUM(REGEXP_COUNT(ticket_body_redacted, '\\[PHONE_NUMBER\\]')) AS phones
FROM AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED
GROUP BY ai_category
ORDER BY tickets DESC;
```

Result: 8 rows, shown in the Output section above. Totals across all categories: 300 tickets, 43 names, 94 emails, 86 phone numbers, which match the placeholder counts from Prompt 11.

- `RATIO_TO_REPORT(COUNT(*)) OVER ()` gives each category's share of all tickets.
- `REGEXP_LIKE` flags tickets with at least one placeholder; `REGEXP_COUNT` counts every placeholder, so a ticket with a name, phone and email counts as 3 PII items.
- Later columns reuse earlier aliases (`tickets_redacted / tickets`, `pii_items / tickets`), which Snowflake allows in the same SELECT.
