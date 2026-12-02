```text
Write SQL using AI_SUMMARIZE_AGG to summarize all of customer 441's tickets
from 
 support_tickets 
into one paragraph, grouped by customer_id. 
Return customer_id and the summary.
```

```sql
Select *
from AVELTO_RENTALS.SILVER.STG_REVIEWS
where customer_id in (441)
```

## Output

Customer 441 has 5 tickets in `SILVER.STG_SUPPORT_TICKETS`. The query is saved as `silver/summarize_customer_tickets.sql`.

| customer_id | summary |
|---|---|
| 441 | Avelto customers reported issues with their rentals, including a pre-existing scratch on a McLaren 720S (reservation #276) and a rattling noise in a Honda Civic (reservation #1295), with a request for a replacement vehicle. Additionally, a customer requested to change the return branch for reservation #276 and another needed help resetting their account access. A suggestion was also made to implement a mobile check-in option to speed up the process. |

The summary covers all five tickets, but it describes them as coming from several customers ("customers", "another"). `AI_SUMMARIZE_AGG` only sees the ticket text, not `customer_id`, so it doesn't know they all come from one person. `AI_AGG` takes an instruction and can fix that, for example:
`AI_AGG(ticket_body, 'Summarize this single customer''s support tickets in one paragraph')`.

The query uses AI credits on each run (5 tickets here).

## SQL used

### 1. Summarize customer 441's tickets

```sql
SELECT customer_id,
       AI_SUMMARIZE_AGG(ticket_body) AS summary
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS
WHERE customer_id = 441
GROUP BY customer_id;
```

The run also returned `COUNT(*) AS tickets` (result: 5) to confirm how many tickets went into the summary.