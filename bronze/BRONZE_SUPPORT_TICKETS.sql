-- Bronze: BRONZE_SUPPORT_TICKETS
-- Source file: source_files/support_tickets.csv (Unstructured), 300 data rows + header
-- ticket_body is free text and may contain customer emails and phone numbers (PII).
-- Requires: 00_SETUP.sql (stage)
-- Run on 2026-11-24. Unlike the earlier tables, this one was created with uppercase names directly, so no rename step is needed.
USE SCHEMA AVELTO_RENTALS.BRONZE;

-- 1. Upload the file to the stage.
--    PUT runs only from a client (SnowSQL / Snowflake CLI / VS Code extension), not from a Snowsight worksheet.
--    Original path shown; when running from this repo you can use 'file://bronze/source_files/support_tickets.csv'.
PUT file:///home/sulp/CLAUDE_PROJECTS_VL2020_REPO/SNOWFLAKE/snowflake-using-ai/Source_Data/Bronze/Unstructured/support_tickets.csv @AVELTO_RENTALS.BRONZE.BRONZE_LANDING_STAGE AUTO_COMPRESS=FALSE OVERWRITE=TRUE;

-- 2. Quote-aware CSV format. 148 ticket_body values contain commas inside double quotes, which
--    CSV_RAW_FMT (FIELD_OPTIONALLY_ENCLOSED_BY = NONE) would split into extra columns.
--    Otherwise identical to CSV_RAW_FMT: header used for column names, values kept exactly as written.
CREATE FILE FORMAT IF NOT EXISTS AVELTO_RENTALS.BRONZE.CSV_QUOTED_RAW_FMT
  TYPE = CSV
  PARSE_HEADER = TRUE
  TRIM_SPACE = FALSE
  EMPTY_FIELD_AS_NULL = FALSE
  NULL_IF = ()
  ENCODING = 'UTF8'
  FIELD_OPTIONALLY_ENCLOSED_BY = '"';

-- 3. Create the table with the file's column names (uppercased), all VARCHAR (no type changes)
CREATE OR REPLACE TABLE AVELTO_RENTALS.BRONZE.BRONZE_SUPPORT_TICKETS (
  TICKET_ID VARCHAR, CUSTOMER_ID VARCHAR, RESERVATION_ID VARCHAR, CATEGORY VARCHAR,
  CHANNEL VARCHAR, STATUS VARCHAR, CREATED_DATE VARCHAR, TICKET_BODY VARCHAR);

-- 4. Load the file. CASE_INSENSITIVE matches the lowercase CSV header to the uppercase columns.
COPY INTO AVELTO_RENTALS.BRONZE.BRONZE_SUPPORT_TICKETS
  FROM @AVELTO_RENTALS.BRONZE.BRONZE_LANDING_STAGE
  FILES = ('support_tickets.csv')
  FILE_FORMAT = (FORMAT_NAME = 'AVELTO_RENTALS.BRONZE.CSV_QUOTED_RAW_FMT')
  MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
  ON_ERROR = ABORT_STATEMENT;
