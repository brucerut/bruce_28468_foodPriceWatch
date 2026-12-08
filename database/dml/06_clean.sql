-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : C
-- Project    : Rwanda Food Price Watch
-- Script     : database/dml/06_clean.sql  (Phase IV - Task 8)
-- Purpose    : Clean the staged data and record how many rows each step
--              changed (table STG_CLEAN_LOG). The raw staging tables stay
--              untouched; cleaning works on copies (STG_PRICES_CLEAN,
--              STG_MARKETS_CLEAN) so row counts can be compared later.
-- Run as     : bruce_admin, after 05_staging_load.sql:
--                sqlplus /nolog @database/dml/06_clean.sql
-- =============================================================================
-- Steps (from the Phase II data quality report):
--   1 trim spaces                       5 convert text -> DATE / NUMBER
--   2 fix the placeholder district      6 remove duplicates
--   3 merge spelling variants           7 remove invalid prices
--   4 drop constant columns             8 count two-value flags (split in 07)
-- =============================================================================

SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET ECHO ON
SET LINESIZE 200 PAGESIZE 100
SET SERVEROUTPUT ON
SPOOL screenshots/p4_06_clean_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- The raw numbers use '.' as the decimal separator.
ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,';

-- Re-runnable
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE  table_name IN ('STG_PRICES_CLEAN', 'STG_MARKETS_CLEAN', 'STG_CLEAN_LOG')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
  END LOOP;
END;
/

WHENEVER SQLERROR EXIT FAILURE

CREATE TABLE stg_clean_log (
  step_no      NUMBER,
  step         VARCHAR2(120),
  table_name   VARCHAR2(30),
  rows_changed NUMBER,
  logged_at    TIMESTAMP DEFAULT SYSTIMESTAMP
) TABLESPACE pricewatch_data;

-- Working copies with typed columns added (filled in step 5)
CREATE TABLE stg_prices_clean TABLESPACE pricewatch_data AS
  SELECT s.*, CAST(NULL AS DATE)   AS obs_month,
              CAST(NULL AS NUMBER) AS market_id_n,
              CAST(NULL AS NUMBER) AS commodity_id_n,
              CAST(NULL AS NUMBER) AS latitude_n,
              CAST(NULL AS NUMBER) AS longitude_n,
              CAST(NULL AS NUMBER) AS price_n,
              CAST(NULL AS NUMBER) AS usdprice_n
  FROM   stg_prices s;

CREATE TABLE stg_markets_clean TABLESPACE pricewatch_data AS
  SELECT s.*, CAST(NULL AS NUMBER) AS market_id_n,
              CAST(NULL AS NUMBER) AS latitude_n,
              CAST(NULL AS NUMBER) AS longitude_n
  FROM   stg_markets s;

DECLARE
  n NUMBER;
  PROCEDURE log_step(p_no NUMBER, p_step VARCHAR2, p_table VARCHAR2, p_rows NUMBER) IS
  BEGIN
    INSERT INTO stg_clean_log (step_no, step, table_name, rows_changed)
    VALUES (p_no, p_step, p_table, p_rows);
    DBMS_OUTPUT.PUT_LINE(RPAD(p_no || ' ' || p_step, 70) || RPAD(p_table, 20) || p_rows);
  END;

  -- Step 3 helper: set every spelling of a name to its most frequent spelling.
  -- Two spellings are "the same" when they match after lower-casing and
  -- removing everything except letters and digits.
  FUNCTION merge_variants(p_table VARCHAR2, p_col VARCHAR2) RETURN NUMBER IS
  BEGIN
    EXECUTE IMMEDIATE
      'UPDATE ' || p_table || ' t SET ' || p_col || ' = (
         SELECT canon FROM (
           SELECT v, FIRST_VALUE(v) OVER (PARTITION BY k ORDER BY cnt DESC, v) AS canon
           FROM  (SELECT ' || p_col || ' AS v,
                         LOWER(REGEXP_REPLACE(' || p_col || ', ''[^[:alnum:]]'', '''')) AS k,
                         COUNT(*) AS cnt
                  FROM ' || p_table || ' WHERE ' || p_col || ' IS NOT NULL
                  GROUP BY ' || p_col || ')) m
         WHERE m.v = t.' || p_col || ')
       WHERE ' || p_col || ' IN (
         SELECT v FROM (
           SELECT v, FIRST_VALUE(v) OVER (PARTITION BY k ORDER BY cnt DESC, v) AS canon
           FROM  (SELECT ' || p_col || ' AS v,
                         LOWER(REGEXP_REPLACE(' || p_col || ', ''[^[:alnum:]]'', '''')) AS k,
                         COUNT(*) AS cnt
                  FROM ' || p_table || ' WHERE ' || p_col || ' IS NOT NULL
                  GROUP BY ' || p_col || '))
         WHERE v <> canon)';
    RETURN SQL%ROWCOUNT;
  END;
BEGIN
  -- 1. Trim leading/trailing spaces in every text column --------------------
  UPDATE stg_prices_clean
  SET    raw_date = TRIM(raw_date), admin1 = TRIM(admin1), admin2 = TRIM(admin2),
         market = TRIM(market), market_id = TRIM(market_id), latitude = TRIM(latitude),
         longitude = TRIM(longitude), category = TRIM(category), commodity = TRIM(commodity),
         commodity_id = TRIM(commodity_id), unit = TRIM(unit), priceflag = TRIM(priceflag),
         pricetype = TRIM(pricetype), currency = TRIM(currency), price = TRIM(price),
         usdprice = TRIM(usdprice)
  WHERE  raw_date <> TRIM(raw_date) OR admin1 <> TRIM(admin1) OR admin2 <> TRIM(admin2)
      OR market <> TRIM(market) OR market_id <> TRIM(market_id) OR latitude <> TRIM(latitude)
      OR longitude <> TRIM(longitude) OR category <> TRIM(category) OR commodity <> TRIM(commodity)
      OR commodity_id <> TRIM(commodity_id) OR unit <> TRIM(unit) OR priceflag <> TRIM(priceflag)
      OR pricetype <> TRIM(pricetype) OR currency <> TRIM(currency) OR price <> TRIM(price)
      OR usdprice <> TRIM(usdprice);
  log_step(1, 'Trim spaces', 'STG_PRICES_CLEAN', SQL%ROWCOUNT);

  UPDATE stg_markets_clean
  SET    market_id = TRIM(market_id), market = TRIM(market), countryiso3 = TRIM(countryiso3),
         admin1 = TRIM(admin1), admin2 = TRIM(admin2), latitude = TRIM(latitude), longitude = TRIM(longitude)
  WHERE  market_id <> TRIM(market_id) OR market <> TRIM(market) OR countryiso3 <> TRIM(countryiso3)
      OR admin1 <> TRIM(admin1) OR admin2 <> TRIM(admin2) OR latitude <> TRIM(latitude)
      OR longitude <> TRIM(longitude);
  log_step(1, 'Trim spaces', 'STG_MARKETS_CLEAN', SQL%ROWCOUNT);

  -- 2. Placeholder district "Administrative unit not available" ---------------
  -- Gisenyi market (1063) is in Rubavu district. Hepfu (7285) has no prices and
  -- no district we can confirm, so its district becomes NULL (MARKET.district_id
  -- is nullable for exactly this case).
  UPDATE stg_prices_clean SET admin2 = 'Rubavu'
  WHERE  admin2 = 'Administrative unit not available' AND market_id = '1063';
  log_step(2, 'Placeholder district -> Rubavu (Gisenyi)', 'STG_PRICES_CLEAN', SQL%ROWCOUNT);

  UPDATE stg_markets_clean SET admin2 = 'Rubavu'
  WHERE  admin2 = 'Administrative unit not available' AND market_id = '1063';
  log_step(2, 'Placeholder district -> Rubavu (Gisenyi)', 'STG_MARKETS_CLEAN', SQL%ROWCOUNT);

  UPDATE stg_markets_clean SET admin2 = NULL
  WHERE  admin2 = 'Administrative unit not available';
  log_step(2, 'Placeholder district -> NULL (unknown)', 'STG_MARKETS_CLEAN', SQL%ROWCOUNT);

  -- 3. Merge spelling variants of the same name -------------------------------
  n := merge_variants('stg_prices_clean', 'admin1')
     + merge_variants('stg_prices_clean', 'admin2')
     + merge_variants('stg_prices_clean', 'market')
     + merge_variants('stg_prices_clean', 'category')
     + merge_variants('stg_prices_clean', 'commodity')
     + merge_variants('stg_prices_clean', 'unit')
     + merge_variants('stg_prices_clean', 'pricetype');
  log_step(3, 'Merge spelling variants (7 name columns)', 'STG_PRICES_CLEAN', n);

  n := merge_variants('stg_markets_clean', 'admin1')
     + merge_variants('stg_markets_clean', 'admin2')
     + merge_variants('stg_markets_clean', 'market');
  log_step(3, 'Merge spelling variants (3 name columns)', 'STG_MARKETS_CLEAN', n);

  -- 4. Constant columns are not loaded (checked here, dropped in 07) ----------
  SELECT COUNT(*) INTO n FROM stg_prices_clean WHERE currency <> 'RWF';
  log_step(4, 'Rows where currency is not RWF (column dropped)', 'STG_PRICES_CLEAN', n);
  SELECT COUNT(*) INTO n FROM stg_markets_clean WHERE countryiso3 <> 'RWA';
  log_step(4, 'Rows where countryiso3 is not RWA (column dropped)', 'STG_MARKETS_CLEAN', n);

  -- 5. Convert text to DATE and NUMBER ----------------------------------------
  SELECT COUNT(*) INTO n FROM stg_prices_clean
  WHERE  VALIDATE_CONVERSION(raw_date AS DATE, 'YYYY-MM-DD') = 0
      OR VALIDATE_CONVERSION(market_id AS NUMBER) = 0 OR VALIDATE_CONVERSION(commodity_id AS NUMBER) = 0
      OR VALIDATE_CONVERSION(latitude AS NUMBER) = 0  OR VALIDATE_CONVERSION(longitude AS NUMBER) = 0
      OR VALIDATE_CONVERSION(price AS NUMBER) = 0     OR VALIDATE_CONVERSION(usdprice AS NUMBER) = 0;
  log_step(5, 'Rows that would fail type conversion', 'STG_PRICES_CLEAN', n);

  UPDATE stg_prices_clean
  SET    obs_month      = TRUNC(TO_DATE(raw_date, 'YYYY-MM-DD'), 'MM'),
         market_id_n    = TO_NUMBER(market_id),
         commodity_id_n = TO_NUMBER(commodity_id),
         latitude_n     = TO_NUMBER(latitude),
         longitude_n    = TO_NUMBER(longitude),
         price_n        = TO_NUMBER(price),
         usdprice_n     = TO_NUMBER(usdprice);
  log_step(5, 'Converted date (-> first of month) and numbers', 'STG_PRICES_CLEAN', SQL%ROWCOUNT);

  SELECT COUNT(*) INTO n FROM stg_markets_clean
  WHERE  VALIDATE_CONVERSION(market_id AS NUMBER) = 0
      OR VALIDATE_CONVERSION(latitude AS NUMBER) = 0 OR VALIDATE_CONVERSION(longitude AS NUMBER) = 0;
  log_step(5, 'Rows that would fail type conversion', 'STG_MARKETS_CLEAN', n);

  UPDATE stg_markets_clean
  SET    market_id_n = TO_NUMBER(market_id),
         latitude_n  = TO_NUMBER(latitude),
         longitude_n = TO_NUMBER(longitude);
  log_step(5, 'Converted numbers', 'STG_MARKETS_CLEAN', SQL%ROWCOUNT);

  -- 6. Remove duplicates (same market, commodity, price type and month) -------
  DELETE FROM stg_prices_clean
  WHERE  ROWID NOT IN (SELECT MIN(ROWID) FROM stg_prices_clean
                       GROUP BY market_id_n, commodity_id_n, pricetype, obs_month);
  log_step(6, 'Duplicate natural keys removed', 'STG_PRICES_CLEAN', SQL%ROWCOUNT);

  DELETE FROM stg_markets_clean
  WHERE  ROWID NOT IN (SELECT MIN(ROWID) FROM stg_markets_clean GROUP BY market_id_n);
  log_step(6, 'Duplicate market ids removed', 'STG_MARKETS_CLEAN', SQL%ROWCOUNT);

  -- 7. Remove rows with a missing or non-positive price -----------------------
  DELETE FROM stg_prices_clean WHERE price_n IS NULL OR price_n <= 0;
  log_step(7, 'Rows with missing or non-positive price removed', 'STG_PRICES_CLEAN', SQL%ROWCOUNT);

  -- 8. Two-value flags (not changed here; split into two rows in 07) ----------
  SELECT COUNT(*) INTO n FROM stg_prices_clean WHERE INSTR(priceflag, ',') > 0;
  log_step(8, 'Rows with two flags "actual,aggregate" (split in 07)', 'STG_PRICES_CLEAN', n);

  COMMIT;
END;
/

WHENEVER SQLERROR CONTINUE

-- The cleaning log
COLUMN step       FORMAT A55
COLUMN table_name FORMAT A18
SELECT step_no, step, table_name, rows_changed FROM stg_clean_log ORDER BY step_no, logged_at;

-- Rows before and after cleaning
SELECT 'prices'  AS data, (SELECT COUNT(*) FROM stg_prices)  AS staged, (SELECT COUNT(*) FROM stg_prices_clean)  AS cleaned FROM dual
UNION ALL
SELECT 'markets', (SELECT COUNT(*) FROM stg_markets), (SELECT COUNT(*) FROM stg_markets_clean) FROM dual;

-- No placeholder district left
SELECT COUNT(*) AS placeholder_rows_left FROM stg_prices_clean WHERE admin2 = 'Administrative unit not available';

SPOOL OFF
EXIT
