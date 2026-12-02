```text
Prompt 10 (AI_REDACT - remove real phones and emails)
-----------------------------------------------------
Write SQL using AI_REDACT to remove personal information (names, phone
numbers, email addresses) from the ticket_body column in support_tickets.
Return ticket_id, ticket_body, and the redacted version, for ticket_id 5
specifically, plus a few other rows.
```

## Output

The query ran on ticket 5 plus 7 other tickets from `AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS`. The others were picked to cover each kind of personal info (name, phone, email) and one ticket with none. **AI_REDACT caught every name, phone number and email address in these 8 rows.**

| ticket_id | ticket_body | redacted_ticket_body |
|---|---|---|
| 1 | The Porsche 911 I picked up under reservation #1902 has a check-engine light on. Please advise, my contact number is +1-210-343-3218x1960. | The Porsche 911 I picked up under reservation #1902 has a check-engine light on. Please advise, my contact number is [PHONE_NUMBER]. |
| 2 | Suggestion: it would help to have a mobile check-in option, would have made reservation #1108 even faster. | Suggestion: it would help to have a mobile check-in option, would have made reservation #1108 even faster. |
| **5** | Hi, this is Cody Hendricks. I was charged twice for reservation #546. Please refund the duplicate charge. You can reach me at 001-783-550-3056x413 or pfoster@example.com. | Hi, this is [NAME]. I was charged twice for reservation #546. Please refund the duplicate charge. You can reach me at [PHONE_NUMBER] or [EMAIL]. |
| 7 | Requesting a refund for reservation #N/A since we had to cancel due to a flight delay. Email is tasha01@example.net. | Requesting a refund for reservation #N/A since we had to cancel due to a flight delay. Email is [EMAIL]. |
| 8 | I can't log into my Avelto account anymore, my registered email is harrellkenneth@example.net. Can you help me reset access? | I can't log into my Avelto account anymore, my registered email is [EMAIL]. Can you help me reset access? |
| 9 | The Honda Civic I picked up under reservation #N/A has a check-engine light on. Please advise, my contact number is 793.625.2880x95701. | The Honda Civic I picked up under reservation #N/A has a check-engine light on. Please advise, my contact number is [PHONE_NUMBER]. |
| 20 | Can I change the return branch for reservation #248? Let me know what's possible, thanks - Joseph Chavez. | Can I change the return branch for reservation #248? Let me know what's possible, thanks - [NAME]. |
| 288 | We were involved in a minor parking-lot incident during reservation #1881. Please send the claim form to lelinda@example.net. | We were involved in a minor parking-lot incident during reservation #1881. Please send the claim form to [EMAIL]. |

- **Phone formats:** every format was redacted, including extensions (`+1-210-343-3218x1960`, `001-783-550-3056x413`) and dot-separated numbers (`793.625.2880x95701`).
- **Names:** "Cody Hendricks" and "Joseph Chavez" became `[NAME]`.
- **Everything else is kept:** car models, reservation numbers and other details stay, so the redacted text is still useful for analysis.
- **Ticket 2** has no personal info and came back unchanged.

The `['NAME', 'EMAIL', 'PHONE_NUMBER']` list limits redaction to those three types. Leaving it out redacts every type AI_REDACT supports, such as addresses and dates of birth.

Snowflake describes AI_REDACT as best-effort, so check the output before relying on it for compliance.

This query processed only 8 tickets. Running it on all 300 uses AI credits on every run. For a redacted column in silver, a separate incremental dynamic table (the pattern from Prompt 08) would redact each ticket only once.

## Commands and SQL used

### 1. Look up the AI_REDACT syntax and PII categories

```bash
cortex search docs "AI_REDACT function syntax categories"
cortex search docs "AI_REDACT detected PII categories NAME EMAIL PHONE_NUMBER"
```

The docs give the syntax as `AI_REDACT(<input> [, <categories>] [, <return_error_details>] [, <mode>])`. The default `redact` mode replaces detected PII with placeholders such as `[NAME]`. Supported categories include `NAME`, `EMAIL`, `PHONE_NUMBER`, `DATE_OF_BIRTH`, `GENDER`, `AGE` and `ADDRESS`.

### 2. Redact names, emails and phone numbers for ticket 5 and other sample tickets

```sql
SELECT ticket_id,
       ticket_body,
       AI_REDACT(ticket_body, ['NAME', 'EMAIL', 'PHONE_NUMBER']) AS redacted_ticket_body
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS
WHERE ticket_id IN (5, 1, 2, 7, 8, 9, 20, 288)
ORDER BY ticket_id;
```

Result: 8 rows, shown in the Output section above.
