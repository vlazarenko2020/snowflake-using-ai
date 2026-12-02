```text
Prompt 03 (Show tickets where AI_CLASSIFY and the ticket text suggest different categories)
-----------------------------------------------------------------------------------------
Show tickets where AI_CLASSIFY and the ticket text suggest different categories
```

## Output

The prompt was read as: compare the `AI_CLASSIFY` label with each ticket's existing `category` column, and list the tickets where they disagree. The query ran against all 300 tickets in `SILVER.STG_SUPPORT_TICKETS`.

**17 of 300 tickets (about 6%) disagree, and all of them are the same pattern:**

- **Source category:** Billing Question
- **AI category:** Refund Request
- **Ticket text:** almost word for word, "I was charged twice for reservation #X. Please refund the duplicate charge."

| ticket_id | source_category | ai_category | ticket_body |
|---|---|---|---|
| 5 | Billing Question | Refund Request | Hi, this is Cody Hendricks. I was charged twice for reservation #546. Please refund the duplicate charge. You can reach me at 001-783-550-3056x413 or pfoster@example.com. |
| 14 | Billing Question | Refund Request | Hi, this is David Wright. I was charged twice for reservation #1477. Please refund the duplicate charge. You can reach me at +1-610-965-1333x87262 or nancyjones@example.net. |
| 48 | Billing Question | Refund Request | Hi, this is Kevin Reeves. I was charged twice for reservation #N/A. Please refund the duplicate charge. You can reach me at (932)681-2067 or halljasmine@example.net. |
| 96 | Billing Question | Refund Request | Hi, this is James Hines. I was charged twice for reservation #1052. Please refund the duplicate charge. You can reach me at (218)851-8888 or ywilliams@example.com. |
| 97 | Billing Question | Refund Request | Hi, this is Michelle Gregory. I was charged twice for reservation #1368. Please refund the duplicate charge. You can reach me at 705-415-3195x205 or epollard@example.net. |
| 149 | Billing Question | Refund Request | Hi, this is Bryan Cameron. I was charged twice for reservation #1616. Please refund the duplicate charge. You can reach me at 658.566.2961 or millereric@example.net. |
| 177 | Billing Question | Refund Request | Hi, this is Kimberly Smith. I was charged twice for reservation #112. Please refund the duplicate charge. You can reach me at 523-841-3899x94043 or debbie37@example.com. |
| 201 | Billing Question | Refund Request | Hi, this is Robin Parker. I was charged twice for reservation #28. Please refund the duplicate charge. You can reach me at 454-752-2675 or elizabetholsen@example.com. |
| 204 | Billing Question | Refund Request | Hi, this is Angela Jackson. I was charged twice for reservation #1329. Please refund the duplicate charge. You can reach me at 7068762676 or poolekristina@example.net. |
| 206 | Billing Question | Refund Request | Hi, this is Diana Young. I was charged twice for reservation #1849. Please refund the duplicate charge. You can reach me at 599-870-6296x20153 or donna43@example.org. |
| 210 | Billing Question | Refund Request | Hi, this is Toni Garcia. I was charged twice for reservation #647. Please refund the duplicate charge. You can reach me at +1-558-969-3806x86879 or christian08@example.net. |
| 212 | Billing Question | Refund Request | Hi, this is Deborah Duran. I was charged twice for reservation #1488. Please refund the duplicate charge. You can reach me at 916-286-8548 or jrodriguez@example.org. |
| 218 | Billing Question | Refund Request | Hi, this is Mikayla Smith. I was charged twice for reservation #N/A. Please refund the duplicate charge. You can reach me at 001-885-252-4140 or melissachan@example.org. |
| 258 | Billing Question | Refund Request | Hi, this is Shelley Washington. I was charged twice for reservation #422. Please refund the duplicate charge. You can reach me at +1-481-443-5368 or jeffreydavenport@example.org. |
| 276 | Billing Question | Refund Request | Hi, this is Katherine Vance. I was charged twice for reservation #9. Please refund the duplicate charge. You can reach me at 272.413.8658 or aoconnell@example.org. |
| 289 | Billing Question | Refund Request | Hi, this is Jacob Walker. I was charged twice for reservation #686. Please refund the duplicate charge. You can reach me at (963)622-7026x72885 or anna90@example.com. |
| 291 | Billing Question | Refund Request | Hi, this is Jonathan Lee. I was charged twice for reservation #1655. Please refund the duplicate charge. You can reach me at (915)393-9982x45587 or daustin@example.net. |

Both labels are defensible: the problem is a billing error, but the customer asks for a refund. This is a gap in how the two categories are defined, not a model mistake. The other 283 tickets match exactly.

If duplicate charges should count as Billing Question, AI_CLASSIFY accepts a short description per label, for example "Billing Question: incorrect or duplicate charges" and "Refund Request: refund after a cancellation".

The query ran the model on all 300 tickets, so it uses AI_CLASSIFY credits each time it runs. Check current rates on the AI Functions costs page in the Snowflake docs.

## SQL used

### 1. List tickets where the AI label differs from the source category

```sql
WITH c AS (
  SELECT ticket_id, category AS source_category, ticket_body,
    AI_CLASSIFY(ticket_body, ['Billing Question','Vehicle Issue','General Feedback','Roadside Assistance',
      'Damage Claim','Account Access','Refund Request','Booking Change']):labels[0]::VARCHAR AS ai_category
  FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS)
SELECT ticket_id, source_category, ai_category, ticket_body, COUNT(*) OVER () AS total_mismatches
FROM c
WHERE ai_category IS DISTINCT FROM source_category
ORDER BY ticket_id;
```

Result: 17 rows, all with `total_mismatches = 17`. `IS DISTINCT FROM` also catches a ticket that gets no AI label (NULL); there were none.
