```text
Prompt 06 (AI_SUMMARIZE_AGG for all Ferrari cars)
------------------------------------------------
Use AI_SUMMARIZE_AGG to summarize all customer tickets related to Ferrari cars.
```

## Output

"Related to Ferrari" was taken to mean: the ticket's reservation is for a car whose model is a Ferrari. Only 5 of the 15 matching tickets name the car in `ticket_body`, so a text search alone would miss 10. None of the 15 mentions a different model. The only Ferrari in the fleet is the Ferrari 488.

The query is saved as `Prompt 06 (AI_SUMMARIZE_AGG for all Ferrari cars).sql`.

| model | tickets | summary |
|---|---|---|
| Ferrari 488 | 15 | Multiple customers are requesting assistance with their reservations, including refunds, extensions, and roadside support due to issues with the Ferrari 488. Some customers are reporting damages or incidents, while others are inquiring about changing return branches. A few customers have also provided positive feedback on their pickup experiences. Additionally, there are reports of duplicate charges and a suggestion for a mobile check-in option. |

The summary is broad. From the tickets themselves:

- **3 customers reported the Ferrari 488 wouldn't start after an overnight stop** and needed roadside assistance (tickets 69, 176, 190). This is the most notable issue.
- 3 booking changes (return branch or extension), 2 damage reports, 2 duplicate-charge complaints, 1 rattling noise, 1 refund request, and 3 pieces of positive feedback or suggestions.
- The summary says the refunds and extensions were "due to issues with the Ferrari 488", which the tickets don't support. The refund was for a flight delay.

The query runs the model on 15 tickets each time, so it uses a small amount of AI credits.

## SQL used

### 1. Count Ferrari tickets: by text mention vs by reserved car

```sql
SELECT COUNT_IF(t.ticket_body ILIKE '%ferrari%') by_text,
       COUNT_IF(car.model ILIKE '%ferrari%') by_car,
       COUNT_IF(t.ticket_body ILIKE '%ferrari%' OR car.model ILIKE '%ferrari%') either,
       COUNT_IF(t.ticket_body ILIKE '%ferrari%' AND car.model ILIKE '%ferrari%') both_
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS t
LEFT JOIN AVELTO_RENTALS.SILVER.STG_BOOKWAVE_RESERVATIONS r ON r.reservation_id = t.reservation_id
LEFT JOIN AVELTO_RENTALS.SILVER.STG_CARS car ON car.car_id = r.car_id;
```

Result: `by_text = 5`, `by_car = 15`, `either = 15`, `both_ = 5`. Every ticket that names Ferrari is also linked to a Ferrari reservation.

### 2. List the Ferrari-linked tickets

```sql
SELECT t.ticket_id, car.model, t.category, t.ticket_body
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS t
JOIN AVELTO_RENTALS.SILVER.STG_BOOKWAVE_RESERVATIONS r ON r.reservation_id = t.reservation_id
JOIN AVELTO_RENTALS.SILVER.STG_CARS car ON car.car_id = r.car_id
WHERE car.model ILIKE '%ferrari%'
ORDER BY 1;
```

| ticket_id | model | category | ticket_body |
|---|---|---|---|
| 19 | Ferrari 488 | Refund Request | Requesting a refund for reservation #1999 since we had to cancel due to a flight delay. Email is sarahibarra@example.org. |
| 20 | Ferrari 488 | Booking Change | Can I change the return branch for reservation #248? Let me know what's possible, thanks - Joseph Chavez. |
| 56 | Ferrari 488 | Vehicle Issue | There's a strange rattling noise coming from the Ferrari 488 (reservation #367). Can I get a replacement vehicle? |
| 69 | Ferrari 488 | Roadside Assistance | The Ferrari 488 won't start after our overnight stop (reservation #1499). Need roadside support ASAP. |
| 79 | Ferrari 488 | Booking Change | Can I change the return branch for reservation #1705? Let me know what's possible, thanks - Jeanne Brown. |
| 158 | Ferrari 488 | Booking Change | I need to extend reservation #1462 by two days. Please confirm availability and email me at webbkenneth@example.org. |
| 176 | Ferrari 488 | Roadside Assistance | The Ferrari 488 won't start after our overnight stop (reservation #338). Need roadside support ASAP. |
| 179 | Ferrari 488 | General Feedback | Suggestion: it would help to have a mobile check-in option, would have made reservation #1453 even faster. |
| 190 | Ferrari 488 | Roadside Assistance | The Ferrari 488 won't start after our overnight stop (reservation #1705). Need roadside support ASAP. |
| 193 | Ferrari 488 | Damage Claim | Filing a damage report for reservation #1462 - a small scratch on the rear bumper of the Ferrari 488 was already there at pickup. |
| 210 | Ferrari 488 | Billing Question | Hi, this is Toni Garcia. I was charged twice for reservation #647. Please refund the duplicate charge. You can reach me at +1-558-969-3806x86879 or christian08@example.net. |
| 215 | Ferrari 488 | General Feedback | Just wanted to say the pickup experience for reservation #1730 was smooth, great job by the Jordanville Branch team! |
| 245 | Ferrari 488 | General Feedback | Just wanted to say the pickup experience for reservation #1443 was smooth, great job by the West Kristinaside Branch team! |
| 288 | Ferrari 488 | Damage Claim | We were involved in a minor parking-lot incident during reservation #1881. Please send the claim form to lelinda@example.net. |
| 291 | Ferrari 488 | Billing Question | Hi, this is Jonathan Lee. I was charged twice for reservation #1655. Please refund the duplicate charge. You can reach me at (915)393-9982x45587 or daustin@example.net. |

### 3. Summarize all Ferrari tickets with AI_SUMMARIZE_AGG

```sql
SELECT car.model,
       COUNT(*)                         AS tickets,
       AI_SUMMARIZE_AGG(t.ticket_body)  AS summary
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS t
JOIN AVELTO_RENTALS.SILVER.STG_BOOKWAVE_RESERVATIONS r ON r.reservation_id = t.reservation_id
JOIN AVELTO_RENTALS.SILVER.STG_CARS car                ON car.car_id = r.car_id
WHERE car.model ILIKE '%ferrari%'
GROUP BY car.model;
```

Result: one row, shown in the Output section above.
