-- One-paragraph summary of all support tickets for one customer, using AI_SUMMARIZE_AGG.
-- AI_SUMMARIZE_AGG only sees ticket_body (not customer_id), so the summary may describe the tickets as
-- coming from several customers. Uses Cortex credits on each run (5 tickets for customer 441).
SELECT customer_id,
       AI_SUMMARIZE_AGG(ticket_body) AS summary
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS
WHERE customer_id = 441
GROUP BY customer_id;
