-- Silver: SUPPORT_TICKETS_ENRICHED - support tickets with an AI category and a redacted ticket body.
-- Columns from STG_SUPPORT_TICKETS as-is, except ticket_body, which is replaced by ticket_body_redacted.
--   ai_category:          AI_CLASSIFY over the original ticket_body (before redaction), 8 labels from Prompt 02.
--                         The source category column is kept for comparison (17 tickets differ: Billing Question vs Refund Request).
--   ticket_body_redacted: AI_REDACT of names, emails and phone numbers -> [NAME], [EMAIL], [PHONE_NUMBER].
--   body_contains_email / body_contains_phone still describe the ORIGINAL text.
-- Plain table (CTAS), not a dynamic table: AI functions run once (300 AI_CLASSIFY + 300 AI_REDACT calls).
-- It does not refresh on its own; rerun this script to rebuild after new tickets arrive (re-runs the AI on all rows).
-- Created 2026-12-02. Source: AVELTO_RENTALS.SILVER.STG_SUPPORT_TICKETS (300 rows)
CREATE OR REPLACE TABLE AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED AS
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
