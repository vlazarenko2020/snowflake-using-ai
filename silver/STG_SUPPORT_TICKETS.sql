-- Silver: one row per support ticket, typed and trimmed, with reference-check and PII flags.
-- Empty reservation_id (tickets not tied to a booking) becomes NULL; the reservation flags are then NULL too.
-- ticket_body is free text and may contain customer emails and phone numbers (PII).
-- Source: AVELTO_RENTALS.BRONZE.BRONZE_SUPPORT_TICKETS, BRONZE_CUSTOMERS, BRONZE_BOOKWAVE_RESERVATIONS_RAW
CREATE SCHEMA IF NOT EXISTS AVELTO_RENTALS.SILVER;

CREATE OR REPLACE DYNAMIC TABLE AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS
  TARGET_LAG = '1 minute'
  WAREHOUSE  = COMPUTE_WH
  REFRESH_MODE = AUTO
AS
SELECT
    TRY_TO_NUMBER(TRIM(t.ticket_id))                    AS ticket_id,
    TRY_TO_NUMBER(TRIM(t.customer_id))                  AS customer_id,
    TRY_TO_NUMBER(NULLIF(TRIM(t.reservation_id), ''))   AS reservation_id,
    TRIM(t.category)                                    AS category,
    TRIM(t.channel)                                     AS channel,
    TRIM(t.status)                                      AS status,
    TRY_TO_DATE(TRIM(t.created_date), 'YYYY-MM-DD')     AS created_date,
    TRIM(t.ticket_body)                                 AS ticket_body,
    c.id IS NOT NULL                                    AS is_known_customer,
    IFF(NULLIF(TRIM(t.reservation_id), '') IS NULL, NULL, r.raw IS NOT NULL)  AS is_known_reservation,
    IFF(r.raw IS NULL, NULL, r.raw:customerRef::NUMBER = TRY_TO_NUMBER(TRIM(t.customer_id))) AS reservation_matches_customer,
    REGEXP_LIKE(t.ticket_body, '.*[^@ ]+@[^@ ]+\\.[A-Za-z]+.*')                AS body_contains_email,
    REGEXP_LIKE(t.ticket_body, '.*[0-9]{3}[-.)][0-9]{3}[-.][0-9]{4}.*')       AS body_contains_phone
FROM AVELTO_RENTALS.BRONZE.BRONZE_SUPPORT_TICKETS t
LEFT JOIN AVELTO_RENTALS.BRONZE.BRONZE_CUSTOMERS c
  ON TRY_TO_NUMBER(TRIM(c.id)) = TRY_TO_NUMBER(TRIM(t.customer_id))
LEFT JOIN AVELTO_RENTALS.BRONZE.BRONZE_BOOKWAVE_RESERVATIONS_RAW r
  ON r.raw:reservationId::NUMBER = TRY_TO_NUMBER(NULLIF(TRIM(t.reservation_id), ''));
