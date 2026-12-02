-- Bronze: BRONZE_REVIEWS
-- Source file: Source_Data/Bronze/Unstructured/reviews.csv, 1400 data rows + header
-- review_text is free text in en/de/es/fr; 333 values contain commas inside double quotes.
-- Run on 2026-12-02 (role ACCOUNTADMIN) using stage LANDING and file format FF_CSV
-- (quote-aware, SKIP_HEADER = 1), the same way as BRONZE_SUPPORT_TICKETS.
USE SCHEMA AVELTO_RENTALS.BRONZE;

-- 1. Create the table with the file's column names (uppercased), all VARCHAR (no type changes)
CREATE TABLE IF NOT EXISTS AVELTO_RENTALS.BRONZE.BRONZE_REVIEWS (
  REVIEW_ID VARCHAR, RESERVATION_ID VARCHAR, CUSTOMER_ID VARCHAR, CAR_ID VARCHAR, BRANCH_ID VARCHAR,
  RATING VARCHAR, LANGUAGE VARCHAR, REVIEW_TEXT VARCHAR, REVIEW_DATE VARCHAR);

-- 2. Copy the file from this workspace into the stage
COPY FILES INTO @AVELTO_RENTALS.BRONZE.LANDING/landing/Unstructured/
  FROM 'snow://workspace/USER$.PUBLIC."snowflake-using-ai"/versions/live/Source_Data/Bronze/Unstructured/'
  FILES = ('reviews.csv');

-- 3. Load the file; columns load by position
COPY INTO AVELTO_RENTALS.BRONZE.BRONZE_REVIEWS
  FROM @AVELTO_RENTALS.BRONZE.LANDING/landing/Unstructured/
  FILES = ('reviews.csv')
  FILE_FORMAT = (FORMAT_NAME = 'AVELTO_RENTALS.BRONZE.FF_CSV')
  ON_ERROR = ABORT_STATEMENT;
