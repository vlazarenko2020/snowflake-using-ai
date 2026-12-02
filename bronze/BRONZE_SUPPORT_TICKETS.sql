-- Bronze: BRONZE_SUPPORT_TICKETS
-- Source file: source_files/support_tickets.csv (Unstructured), 300 data rows + header
-- ticket_body is free text and may contain customer emails and phone numbers (PII).
-- Run on 2026-12-02 (role ACCOUNTADMIN) against the current account, which uses stage LANDING
-- and file format FF_CSV (quote-aware, SKIP_HEADER = 1) rather than the BRONZE_LANDING_STAGE /
-- CSV_RAW_FMT objects from 00_SETUP.sql. Created with uppercase names directly, so no rename step is needed.
USE SCHEMA AVELTO_RENTALS.BRONZE;

-- 1. Create the table with the file's column names (uppercased), all VARCHAR (no type changes)
CREATE TABLE IF NOT EXISTS AVELTO_RENTALS.BRONZE.BRONZE_SUPPORT_TICKETS (
  TICKET_ID VARCHAR, CUSTOMER_ID VARCHAR, RESERVATION_ID VARCHAR, CATEGORY VARCHAR,
  CHANNEL VARCHAR, STATUS VARCHAR, CREATED_DATE VARCHAR, TICKET_BODY VARCHAR);

-- 2. Copy the file from this workspace into the stage, next to the other source folders
COPY FILES INTO @AVELTO_RENTALS.BRONZE.LANDING/landing/Unstructured/
  FROM 'snow://workspace/USER$.PUBLIC."snowflake-using-ai"/versions/live/bronze/source_files/'
  FILES = ('support_tickets.csv');

-- 3. Load the file. FF_CSV handles the 148 ticket_body values with quoted commas; columns load by position.
COPY INTO AVELTO_RENTALS.BRONZE.BRONZE_SUPPORT_TICKETS
  FROM @AVELTO_RENTALS.BRONZE.LANDING/landing/Unstructured/
  FILES = ('support_tickets.csv')
  FILE_FORMAT = (FORMAT_NAME = 'AVELTO_RENTALS.BRONZE.FF_CSV')
  ON_ERROR = ABORT_STATEMENT;
