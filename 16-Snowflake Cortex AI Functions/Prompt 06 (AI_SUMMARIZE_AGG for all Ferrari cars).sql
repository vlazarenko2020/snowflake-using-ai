-- Prompt 06: Use AI_SUMMARIZE_AGG to summarize all customer tickets related to Ferrari cars.
-- "Related to Ferrari" = the ticket's reservation is for a car whose model is a Ferrari.
-- Only 5 of the 15 tickets name the car in ticket_body, so a text match (ILIKE '%ferrari%') would miss 10.
-- Result (2026-12-02): one row, Ferrari 488, 15 tickets. Uses Cortex credits on each run.
SELECT car.model,
       COUNT(*)                         AS tickets,
       AI_SUMMARIZE_AGG(t.ticket_body)  AS summary
FROM AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS t
JOIN AVELTO_RENTALS.SILVER.STG_BOOKWAVE_RESERVATIONS r ON r.reservation_id = t.reservation_id
JOIN AVELTO_RENTALS.SILVER.STG_CARS car                ON car.car_id = r.car_id
WHERE car.model ILIKE '%ferrari%'
GROUP BY car.model;
