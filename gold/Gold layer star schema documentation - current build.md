# Avelto Rentals – Gold Layer Star Schema

**Database / schema:** `AVELTO_RENTALS.GOLD`
**Object type:** Snowflake Dynamic Tables (7)
**Refresh:** `TARGET_LAG = '3 minutes'`, warehouse `COMPUTE_WH`
**Upstream:** `AVELTO_RENTALS.SILVER` Dynamic Tables (`TARGET_LAG = '1 minute'`), fed from `AVELTO_RENTALS.BRONZE`
**Profiled on:** 2026-12-01 (row counts and value ranges are a snapshot as of this date)

---

## 1. Purpose

The Gold layer is the analytics-ready model of Avelto Rentals' car-rental business. It answers questions such as:

- How many reservations and how much revenue (in USD) did we take, by period, country, region, branch or car category?
- Which routes (pickup branch → return branch) are most common or most valuable?
- Which customers and vehicles generate the most rentals?
- Which car categories does each branch offer?

Revenue is stored both in the **local payment currency** and **converted to USD**, so figures from different countries can be added together.

---

## 2. Model overview

| Table | Type | Grain (one row per…) | Rows | Key |
|---|---|---|---|---|
| `FACT_RESERVATIONS` | Fact | reservation | 2,000 | `RESERVATION_ID` |
| `DIM_CUSTOMERS` | Dimension | customer | 500 | `CUSTOMER_ID` |
| `DIM_CARS` | Dimension | vehicle | 210 | `CAR_ID` |
| `DIM_BRANCHES` | Dimension (role-playing) | rental branch | 10 | `BRANCH_ID` |
| `DIM_COUNTRIES` | Reference dimension | country | 7 | `COUNTRY_ID` |
| `DIM_CURRENCIES` | Reference dimension | currency | 6 | `CURRENCY_CODE` |
| `BRIDGE_BRANCH_CATEGORY_AVAILABILITY` | Bridge | branch × car category | 60 | `BRANCH_ID` + `CATEGORY_ID` |

### Entity-relationship diagram

```mermaid
erDiagram
    FACT_RESERVATIONS }o--|| DIM_CUSTOMERS  : "customer_id"
    FACT_RESERVATIONS }o--|| DIM_CARS       : "car_id"
    FACT_RESERVATIONS }o--|| DIM_BRANCHES   : "pickup_branch_id"
    FACT_RESERVATIONS }o--|| DIM_BRANCHES   : "return_branch_id"
    FACT_RESERVATIONS }o--|| DIM_CURRENCIES : "currency_code"
    DIM_BRANCHES      }o--|| DIM_COUNTRIES  : "country_id"
    DIM_BRANCHES      }o--|| DIM_CURRENCIES : "currency_code"
    DIM_COUNTRIES     }o--|| DIM_CURRENCIES : "currency_code"
    DIM_CARS          }o--|| DIM_BRANCHES   : "current_branch_id"
    BRIDGE_BRANCH_CATEGORY_AVAILABILITY }o--|| DIM_BRANCHES : "branch_id"

    FACT_RESERVATIONS {
        NUMBER reservation_id PK
        NUMBER customer_id FK
        NUMBER car_id FK
        NUMBER pickup_branch_id FK
        NUMBER return_branch_id FK
        DATE booked_on_date
        DATE rental_start_date
        DATE rental_end_date
        NUMBER rental_days
        BOOLEAN is_one_way
        NUMBER payment_id
        VARCHAR payment_method
        DATE payment_date
        NUMBER amount_local
        VARCHAR currency_code FK
        NUMBER usd_exchange_rate
        NUMBER total_amount_usd
    }
    DIM_CUSTOMERS {
        NUMBER customer_id PK
        VARCHAR customer_name
        VARCHAR email
        VARCHAR phone
        VARCHAR driver_license_number
        DATE date_of_birth
    }
    DIM_CARS {
        NUMBER car_id PK
        VARCHAR license_plate
        VARCHAR model
        NUMBER model_year
        NUMBER category_id
        VARCHAR category_name
        NUMBER daily_rate
        NUMBER current_branch_id FK
    }
    DIM_BRANCHES {
        NUMBER branch_id PK
        VARCHAR branch_name
        VARCHAR city
        NUMBER capacity
        NUMBER country_id FK
        VARCHAR country_code
        VARCHAR country_name
        VARCHAR region
        VARCHAR currency_code FK
    }
    DIM_COUNTRIES {
        NUMBER country_id PK
        VARCHAR country_code
        VARCHAR country_name
        VARCHAR region
        VARCHAR currency_code FK
    }
    DIM_CURRENCIES {
        VARCHAR currency_code PK
        VARCHAR currency_name
        VARCHAR currency_symbol
        NUMBER usd_exchange_rate
        NUMBER decimal_places
    }
    BRIDGE_BRANCH_CATEGORY_AVAILABILITY {
        NUMBER branch_id PK
        NUMBER category_id PK
        BOOLEAN is_offered
    }
```

The diagram renders on GitHub and in Markdown viewers with Mermaid support.

### Key conventions

- **Keys are logical, not enforced.** Dynamic tables don't carry primary- or foreign-key constraints, and every column is nullable. Uniqueness and referential integrity are verified by checks (section 6), not enforced by Snowflake.
- **Natural keys:** the source systems' IDs are used directly; there are no surrogate keys.
- **No history (Type 1):** dimensions show current state only. For example, `DIM_CARS.CURRENT_BRANCH_ID` is where a car is now, not where it was at the time of each reservation.
- **Text columns** are `VARCHAR(16777216)` (shown as `VARCHAR` below), Snowflake's default maximum; the declared length has no storage cost.

---

## 3. Relationships

| From (many) | To (one) | Meaning |
|---|---|---|
| `FACT_RESERVATIONS.CUSTOMER_ID` | `DIM_CUSTOMERS.CUSTOMER_ID` | Who rented |
| `FACT_RESERVATIONS.CAR_ID` | `DIM_CARS.CAR_ID` | Which vehicle was rented |
| `FACT_RESERVATIONS.PICKUP_BRANCH_ID` | `DIM_BRANCHES.BRANCH_ID` | Where the rental started |
| `FACT_RESERVATIONS.RETURN_BRANCH_ID` | `DIM_BRANCHES.BRANCH_ID` | Where the vehicle was returned |
| `FACT_RESERVATIONS.CURRENCY_CODE` | `DIM_CURRENCIES.CURRENCY_CODE` | Currency the customer paid in |
| `DIM_BRANCHES.COUNTRY_ID` | `DIM_COUNTRIES.COUNTRY_ID` | Country of the branch (country attributes are also copied into `DIM_BRANCHES`) |
| `DIM_BRANCHES.CURRENCY_CODE` | `DIM_CURRENCIES.CURRENCY_CODE` | Branch's local currency |
| `DIM_COUNTRIES.CURRENCY_CODE` | `DIM_CURRENCIES.CURRENCY_CODE` | Country's local currency |
| `DIM_CARS.CURRENT_BRANCH_ID` | `DIM_BRANCHES.BRANCH_ID` | Branch where the car is currently located |
| `BRIDGE_BRANCH_CATEGORY_AVAILABILITY.BRANCH_ID` | `DIM_BRANCHES.BRANCH_ID` | Branch side of the availability matrix |
| `BRIDGE_BRANCH_CATEGORY_AVAILABILITY.CATEGORY_ID` | `DIM_CARS.CATEGORY_ID` (many-to-many) | Category side; join on **both** branch and category to check whether a car's category is offered at a branch |

Every key above currently finds a match (0 orphans, verified 2026-12-01), so an `INNER JOIN` loses no fact rows. Use `LEFT JOIN` if queries must stay safe against a future unmatched key.

### Role-playing branch dimension

A rental can start and end at different branches: 1,818 of 2,000 reservations (91%) are one-way. `DIM_BRANCHES` is therefore joined **twice**, with one alias per role:

```sql
SELECT pb.branch_name           AS pickup_branch,
       rb.branch_name           AS return_branch,
       COUNT(*)                 AS reservations,
       SUM(f.total_amount_usd)  AS revenue_usd
FROM AVELTO_RENTALS.GOLD.FACT_RESERVATIONS f
JOIN AVELTO_RENTALS.GOLD.DIM_BRANCHES pb ON pb.branch_id = f.pickup_branch_id
JOIN AVELTO_RENTALS.GOLD.DIM_BRANCHES rb ON rb.branch_id = f.return_branch_id
GROUP BY 1, 2
ORDER BY revenue_usd DESC;
```

### Car categories

There is no separate category dimension. Category name and daily rate are copied into `DIM_CARS`. The six categories are:

| CATEGORY_ID | Category | Daily rate | Cars in fleet |
|---|---|---|---|
| 1 | Economy | 40.00 | 45 |
| 2 | Compact | 50.00 | 25 |
| 3 | SUV | 70.00 | 38 |
| 4 | Luxury | 120.00 | 51 |
| 5 | Sports | 200.00 | 41 |
| 6 | Convertible | 150.00 | 10 |

---

## 4. Table reference

### 4.1 `FACT_RESERVATIONS`

**Business description:** Every car-rental booking made through the BookWave booking system, with the payment received for it. This is the central table for booking volume, revenue and rental-length analysis.

**Grain:** one row per reservation. **Rows:** 2,000. **Source:** `SILVER.STG_BOOKWAVE_RESERVATIONS` left-joined to `SILVER.STG_CURRENCIES`.

| # | Column | Data type | Key | Business description | Technical notes |
|---|---|---|---|---|---|
| 1 | `RESERVATION_ID` | NUMBER(38,0) | PK | Unique reservation number from BookWave. | Source field `reservationId`. |
| 2 | `CUSTOMER_ID` | NUMBER(38,0) | FK → `DIM_CUSTOMERS` | Customer who made the booking. | Source `customerRef`. 495 of 500 customers have at least one reservation. |
| 3 | `CAR_ID` | NUMBER(38,0) | FK → `DIM_CARS` | Vehicle assigned to the booking. | Source `vehicleId`. 200 of 210 cars have been rented. |
| 4 | `PICKUP_BRANCH_ID` | NUMBER(38,0) | FK → `DIM_BRANCHES` | Branch where the customer collects the car. | Source `pickupBranch`. |
| 5 | `RETURN_BRANCH_ID` | NUMBER(38,0) | FK → `DIM_BRANCHES` | Branch where the customer returns the car. | Source `dropoffBranch`. |
| 6 | `BOOKED_ON_DATE` | DATE | | Date the customer made the booking. | Converted from `DD/MM/YYYY`. Range 2023-08-11 to 2025-08-10. |
| 7 | `RENTAL_START_DATE` | DATE | | First day of the rental. | Converted from `DD/MM/YYYY`. Range 2023-08-12 to 2025-09-05. Never before the booking date. |
| 8 | `RENTAL_END_DATE` | DATE | | Day the car is due back. | Converted from `DD/MM/YYYY`. Never before the start date. |
| 9 | `RENTAL_DAYS` | NUMBER(9,0) | | Length of the rental in days. | `DATEDIFF(day, RENTAL_START_DATE, RENTAL_END_DATE)`. Min 1, average 7.4, max 14. |
| 10 | `IS_ONE_WAY` | BOOLEAN | | TRUE if the car is returned to a different branch than it was picked up from. | `PICKUP_BRANCH_ID <> RETURN_BRANCH_ID`. TRUE on 1,818 rows. |
| 11 | `PAYMENT_ID` | NUMBER(38,0) | | Identifier of the payment for this reservation. | First element of the source `paymentDetails` array; every reservation currently has exactly one payment. |
| 12 | `PAYMENT_METHOD` | VARCHAR | | How the customer paid. | Bank Transfer (503), PayPal (501), Debit Card (499), Credit Card (497). |
| 13 | `PAYMENT_DATE` | DATE | | Date the payment was received. | Converted from `DD/MM/YYYY`. Never before the booking date; on 132 rows it falls after the rental start (paid during the rental). |
| 14 | `AMOUNT_LOCAL` | NUMBER(12,2) | | Amount paid, in the currency the customer paid in. | Source `amountPaid`. **Not additive across currencies.** Range 31.50 to 417,910.00 (the high end is JPY). |
| 15 | `CURRENCY_CODE` | VARCHAR | FK → `DIM_CURRENCIES` | ISO code of the currency of `AMOUNT_LOCAL`. | Always equals the pickup branch's local currency. |
| 16 | `USD_EXCHANGE_RATE` | NUMBER(18,8) | | Rate used to convert the payment to USD. | Copied from `DIM_CURRENCIES` at refresh time. |
| 17 | `TOTAL_AMOUNT_USD` | NUMBER(14,2) | | Amount paid, converted to US dollars. | `ROUND(AMOUNT_LOCAL × USD_EXCHANGE_RATE, 2)`. Additive. Range 40.00 to 2,800.00, average 757.11, total 1,514,210.12. |

**Measures:** `TOTAL_AMOUNT_USD` (sum or average), `RENTAL_DAYS` (sum or average), `COUNT(*)` (reservations), `COUNT_IF(IS_ONE_WAY)` (one-way rentals). Sum `AMOUNT_LOCAL` only within a single currency.

**Exchange-rate note:** the conversion uses the **current** rate in the currencies table, not the rate on the payment date. If a rate changes, `TOTAL_AMOUNT_USD` is recalculated for all past reservations on the next refresh.

### 4.2 `DIM_CUSTOMERS`

**Business description:** People who have an Avelto Rentals customer account and can book cars.

**Grain:** one row per customer. **Rows:** 500. **Source:** `SILVER.STG_CUSTOMERS`.

| # | Column | Data type | Key | Business description | Technical notes |
|---|---|---|---|---|---|
| 1 | `CUSTOMER_ID` | NUMBER(38,0) | PK | Unique customer number. | |
| 2 | `CUSTOMER_NAME` | VARCHAR | | Customer's full name. | **PII.** Trimmed. |
| 3 | `EMAIL` | VARCHAR | | Customer's email address. | **PII.** Lowercased and trimmed; unique; all pass a basic format check. |
| 4 | `PHONE` | VARCHAR | | Customer's phone number. | **PII.** Trimmed only; formats are mixed (for example `(554)724-9055x11961`, `977.884.1563x39201`). |
| 5 | `DRIVER_LICENSE_NUMBER` | VARCHAR | | Driving licence number given at registration. | **PII.** Uppercased and trimmed; unique. |
| 6 | `DATE_OF_BIRTH` | DATE | | Customer's date of birth, used for age checks. | **PII.** Converted from `YYYY-MM-DD`. Range 1949-08-22 to 2004-07-03. |

**Data protection:** this table contains unmasked personal data. No masking or row-access policy is applied yet.

### 4.3 `DIM_CARS`

**Business description:** The rental fleet: every vehicle Avelto Rentals can assign to a booking, with its rental category and standard daily rate.

**Grain:** one row per vehicle. **Rows:** 210 (22 models). **Source:** `SILVER.STG_CARS` left-joined to `SILVER.STG_CAR_CATEGORIES`.

| # | Column | Data type | Key | Business description | Technical notes |
|---|---|---|---|---|---|
| 1 | `CAR_ID` | NUMBER(38,0) | PK | Unique vehicle number. | IDs 201–210 are the Convertible pilot units. |
| 2 | `LICENSE_PLATE` | VARCHAR | | Vehicle registration plate. | Uppercased and trimmed; unique. |
| 3 | `MODEL` | VARCHAR | | Make and model (for example Ford Mustang, Ferrari 488). | Trimmed. |
| 4 | `MODEL_YEAR` | NUMBER(38,0) | | Model year of the vehicle. | Source column `year`. Range 2015 to 2026. |
| 5 | `CATEGORY_ID` | NUMBER(38,0) | | Rental category the car belongs to. | Matches `BRIDGE_BRANCH_CATEGORY_AVAILABILITY.CATEGORY_ID`. |
| 6 | `CATEGORY_NAME` | VARCHAR | | Category name: Economy, Compact, SUV, Luxury, Sports or Convertible. | Copied from the category master data. |
| 7 | `DAILY_RATE` | NUMBER(12,2) | | Standard daily rental price for the category. | The source file doesn't state a currency. |
| 8 | `CURRENT_BRANCH_ID` | NUMBER(38,0) | FK → `DIM_BRANCHES` | Branch where the vehicle is located now. | Current snapshot only. |

### 4.4 `DIM_BRANCHES`

**Business description:** Avelto Rentals' rental locations, with the country, region and local currency each one operates in. The fact table uses it twice: as the pickup branch and as the return branch.

**Grain:** one row per branch. **Rows:** 10. **Source:** `SILVER.STG_BRANCHES` left-joined to `SILVER.STG_COUNTRIES`.

| # | Column | Data type | Key | Business description | Technical notes |
|---|---|---|---|---|---|
| 1 | `BRANCH_ID` | NUMBER(38,0) | PK | Unique branch number. | Matches `PICKUP_BRANCH_ID` and `RETURN_BRANCH_ID`. |
| 2 | `BRANCH_NAME` | VARCHAR | | Branch display name. | Trimmed. |
| 3 | `CITY` | VARCHAR | | City the branch is in. | Trimmed. |
| 4 | `CAPACITY` | NUMBER(38,0) | | Number of vehicles the branch can hold. | Range 21 to 96. Branch 3 currently holds 22 cars against a capacity of 21. |
| 5 | `COUNTRY_ID` | NUMBER(38,0) | FK → `DIM_COUNTRIES` | Country the branch is in. | |
| 6 | `COUNTRY_CODE` | VARCHAR | | Two-letter ISO country code. | Copied from countries. |
| 7 | `COUNTRY_NAME` | VARCHAR | | Country name. | Copied from countries. |
| 8 | `REGION` | VARCHAR | | World region. | Copied from countries. |
| 9 | `CURRENCY_CODE` | VARCHAR | FK → `DIM_CURRENCIES` | Local currency the branch charges in. | Copied from countries. |

**Branches:**

| ID | Branch | City | Country |
|---|---|---|---|
| 1 | South Eric Branch | Austin | US |
| 2 | Jordanville Branch | Denver | US |
| 3 | West Kristinaside Branch | Toronto | CA |
| 4 | West Robinview Branch | Frankfurt | DE |
| 5 | Andersonshire Branch | Manchester | GB |
| 6 | Adamstad Branch | Munich | DE |
| 7 | Davidstad Branch | Lyon | FR |
| 8 | Juarezview Branch | Osaka | JP |
| 9 | North Valerie Branch | Brisbane | AU |
| 10 | Suttonburgh Branch | Charlotte | US |

### 4.5 `DIM_COUNTRIES`

**Business description:** Countries where Avelto Rentals operates, with their region and local currency.

**Grain:** one row per country. **Rows:** 7. **Source:** `SILVER.STG_COUNTRIES`.

| # | Column | Data type | Key | Business description | Technical notes |
|---|---|---|---|---|---|
| 1 | `COUNTRY_ID` | NUMBER(38,0) | PK | Unique country number. | |
| 2 | `COUNTRY_CODE` | VARCHAR | | Two-letter ISO country code (US, CA, DE, GB, FR, JP, AU). | Uppercased. |
| 3 | `COUNTRY_NAME` | VARCHAR | | Country name. | Trimmed. |
| 4 | `REGION` | VARCHAR | | World region: North America, Europe, Asia or Oceania. | |
| 5 | `CURRENCY_CODE` | VARCHAR | FK → `DIM_CURRENCIES` | Country's local currency. | EUR is shared by Germany and France. |

### 4.6 `DIM_CURRENCIES`

**Business description:** Currencies customers pay in, with the exchange rate used to report revenue in US dollars.

**Grain:** one row per currency. **Rows:** 6. **Source:** `SILVER.STG_CURRENCIES`.

| # | Column | Data type | Key | Business description | Technical notes |
|---|---|---|---|---|---|
| 1 | `CURRENCY_CODE` | VARCHAR | PK | Three-letter ISO currency code. | Uppercased. |
| 2 | `CURRENCY_NAME` | VARCHAR | | Currency name (for example Canadian Dollar). | |
| 3 | `CURRENCY_SYMBOL` | VARCHAR | | Display symbol. | Source column `symbol`. |
| 4 | `USD_EXCHANGE_RATE` | NUMBER(18,8) | | Value of one unit of this currency in US dollars. | Multiply a local amount by this to get USD. One current rate, no history. |
| 5 | `DECIMAL_PLACES` | NUMBER(38,0) | | Number of decimals the currency uses (2 for most, 0 for JPY). | Source column `decimals`. For display formatting. |

**Currencies:**

| Code | Name | Symbol | USD rate | Decimals |
|---|---|---|---|---|
| USD | US Dollar | $ | 1.0 | 2 |
| CAD | Canadian Dollar | CA$ | 0.72 | 2 |
| EUR | Euro | € | 1.08 | 2 |
| GBP | British Pound | £ | 1.27 | 2 |
| JPY | Japanese Yen | ¥ | 0.0067 | 0 |
| AUD | Australian Dollar | A$ | 0.65 | 2 |

### 4.7 `BRIDGE_BRANCH_CATEGORY_AVAILABILITY`

**Business description:** Which car categories each branch offers to customers: a complete matrix of every branch against every category.

**Grain:** one row per branch × car category. **Rows:** 60 (10 × 6); 53 are offered. **Source:** `SILVER.STG_BRANCH_CATEGORY_AVAILABILITY`.

| # | Column | Data type | Key | Business description | Technical notes |
|---|---|---|---|---|---|
| 1 | `BRANCH_ID` | NUMBER(38,0) | PK (part), FK → `DIM_BRANCHES` | The branch. | |
| 2 | `CATEGORY_ID` | NUMBER(38,0) | PK (part) | The car category. | Matches `DIM_CARS.CATEGORY_ID`. |
| 3 | `IS_OFFERED` | BOOLEAN | | TRUE if customers can book this category at this branch. | Converted from `True`/`False` text. All 7 FALSE rows are Convertible (category 6), at branches 1, 2, 3, 4, 7, 8 and 10. |

---

## 5. Lineage and refresh

```
Stage @BRONZE.LANDING (7 CSV + 1 JSON)
        │  COPY INTO / INSERT (one-time load)
        ▼
BRONZE.* (8 tables: all-VARCHAR columns / raw VARIANT)
        │  Dynamic Tables, TARGET_LAG 1 minute
        ▼
SILVER.STG_* (8 tables: typed, trimmed, standardised)
        │  Dynamic Tables, TARGET_LAG 3 minutes
        ▼
GOLD (FACT_RESERVATIONS, 5 DIM_*, 1 BRIDGE_*)
```

| Gold table | Built from (Silver) |
|---|---|
| `FACT_RESERVATIONS` | `STG_BOOKWAVE_RESERVATIONS`, `STG_CURRENCIES` |
| `DIM_CUSTOMERS` | `STG_CUSTOMERS` |
| `DIM_CARS` | `STG_CARS`, `STG_CAR_CATEGORIES` |
| `DIM_BRANCHES` | `STG_BRANCHES`, `STG_COUNTRIES` |
| `DIM_COUNTRIES` | `STG_COUNTRIES` |
| `DIM_CURRENCIES` | `STG_CURRENCIES` |
| `BRIDGE_BRANCH_CATEGORY_AVAILABILITY` | `STG_BRANCH_CATEGORY_AVAILABILITY` |

**Freshness:** a change in Bronze should reach Gold within about 4 minutes (1 minute for Silver plus 3 for Gold). On 2026-12-01 all Gold tables were `ACTIVE` and their last refresh had succeeded. Where Snowflake had measured lag, it was 90 seconds against the 180-second target.

---

## 6. Data quality (verified 2026-12-01)

| Check | Result |
|---|---|
| Each Gold table's row count equals its number of distinct keys | Pass, all 7 |
| Gold row counts equal Bronze and source-file counts | Pass (2,000 / 500 / 210 / 10 / 7 / 6 / 60) |
| Every `PICKUP_BRANCH_ID` and `RETURN_BRANCH_ID` exists in `DIM_BRANCHES` | Pass, 0 orphans |
| Every `CUSTOMER_ID`, `CAR_ID` and `CURRENCY_CODE` in the fact exists in its dimension | Pass, 0 orphans |
| `TOTAL_AMOUNT_USD` populated | Pass, 0 empty |
| Local-amount total in Gold equals Silver | Pass (25,288,736.72) |
| Reservation currency equals pickup branch's local currency | Pass, 0 mismatches |
| Rental start ≥ booking date, and rental end ≥ rental start | Pass |
| Every booked car's category is offered at its pickup branch | Pass |
| Every branch has a country, and every country has a currency | Pass |

### Known data issues (in the source data, kept unfiltered)

| Issue | Rows | Impact |
|---|---|---|
| The same car is booked for overlapping dates | 174 reservation pairs | Utilisation and revenue per car may be overstated |
| Renter was under 21 on the pickup date (policy minimum is 21) | 33 reservations | Policy-compliance reporting |
| Branch 3 holds more cars than its capacity | 22 cars vs capacity 21 | Capacity reporting |

---

## 7. Known limitations

- **One payment per reservation:** only the first element of the source `paymentDetails` array is kept. Today every reservation has exactly one payment; a reservation with several payments would under-report revenue.
- **Current exchange rates:** USD conversion uses the current rate, not the payment-date rate.
- **Type 1 dimensions:** no history of changes to customers, cars or branches (for example a car moving branch).
- **No date dimension:** dates are `DATE` columns; there is no calendar table for fiscal periods or holidays.
- **Unmasked PII** in `DIM_CUSTOMERS`.
- **Unenforced keys:** primary and foreign keys are documented here but not declared in Snowflake.
- **Data issues are not flagged in Gold:** the issues in section 6 can only be found by query.

---

## 8. Example queries

**Monthly USD revenue by pickup region**

```sql
SELECT DATE_TRUNC('month', f.rental_start_date) AS month,
       b.region,
       COUNT(*)                AS reservations,
       SUM(f.total_amount_usd) AS revenue_usd
FROM AVELTO_RENTALS.GOLD.FACT_RESERVATIONS f
JOIN AVELTO_RENTALS.GOLD.DIM_BRANCHES b ON b.branch_id = f.pickup_branch_id
GROUP BY 1, 2
ORDER BY 1, 2;
```

**Revenue and average rental length by car category**

```sql
SELECT c.category_name,
       COUNT(*)                AS reservations,
       AVG(f.rental_days)      AS avg_rental_days,
       SUM(f.total_amount_usd) AS revenue_usd
FROM AVELTO_RENTALS.GOLD.FACT_RESERVATIONS f
JOIN AVELTO_RENTALS.GOLD.DIM_CARS c ON c.car_id = f.car_id
GROUP BY 1
ORDER BY revenue_usd DESC;
```

**Categories each branch does not offer**

```sql
SELECT b.branch_name, k.category_name
FROM AVELTO_RENTALS.GOLD.BRIDGE_BRANCH_CATEGORY_AVAILABILITY a
JOIN AVELTO_RENTALS.GOLD.DIM_BRANCHES b ON b.branch_id = a.branch_id
JOIN (SELECT DISTINCT category_id, category_name FROM AVELTO_RENTALS.GOLD.DIM_CARS) k
  ON k.category_id = a.category_id
WHERE NOT a.is_offered
ORDER BY 1;
```

**Top 10 customers by USD spend**

```sql
SELECT cu.customer_id, cu.customer_name,
       COUNT(*)                AS reservations,
       SUM(f.total_amount_usd) AS revenue_usd
FROM AVELTO_RENTALS.GOLD.FACT_RESERVATIONS f
JOIN AVELTO_RENTALS.GOLD.DIM_CUSTOMERS cu ON cu.customer_id = f.customer_id
GROUP BY 1, 2
ORDER BY revenue_usd DESC
LIMIT 10;
```
