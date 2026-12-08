-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : C
-- Project    : Rwanda Food Price Watch
-- Script     : database/dml/05_staging_load.sql  (Phase IV - Task 7)
-- Purpose    : Create text-only staging tables and load both raw CSV files
--              into them with SQL*Loader (control files stg_prices.ctl and
--              stg_markets.ctl in this folder).
-- Run as     : bruce_admin, from the repository root (SQL*Loader reads the
--              files from data/raw/ on this machine):
--                sqlplus /nolog @database/dml/05_staging_load.sql
-- =============================================================================
-- All staging columns are VARCHAR2 so that no row can be rejected for a type
-- error. Types are converted in 06_clean.sql. The staging tables have no
-- constraints on purpose: they hold the data exactly as it arrived.
-- =============================================================================

SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET ECHO ON
SET LINESIZE 200 PAGESIZE 100
SPOOL screenshots/p4_05_staging_load_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- Re-runnable: drop old staging tables if they exist.
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE  table_name IN ('STG_PRICES', 'STG_MARKETS')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
  END LOOP;
END;
/

WHENEVER SQLERROR EXIT FAILURE

CREATE TABLE stg_prices (
  line_no       NUMBER,
  raw_date      VARCHAR2(40),
  admin1        VARCHAR2(100),
  admin2        VARCHAR2(100),
  market        VARCHAR2(100),
  market_id     VARCHAR2(40),
  latitude      VARCHAR2(40),
  longitude     VARCHAR2(40),
  category      VARCHAR2(100),
  commodity     VARCHAR2(100),
  commodity_id  VARCHAR2(40),
  unit          VARCHAR2(40),
  priceflag     VARCHAR2(40),
  pricetype     VARCHAR2(40),
  currency      VARCHAR2(40),
  price         VARCHAR2(40),
  usdprice      VARCHAR2(40)
) TABLESPACE pricewatch_data;

CREATE TABLE stg_markets (
  line_no      NUMBER,
  market_id    VARCHAR2(40),
  market       VARCHAR2(100),
  countryiso3  VARCHAR2(40),
  admin1       VARCHAR2(100),
  admin2       VARCHAR2(100),
  latitude     VARCHAR2(40),
  longitude    VARCHAR2(40)
) TABLESPACE pricewatch_data;

WHENEVER SQLERROR CONTINUE

-- Load with SQL*Loader. The .log files are kept in screenshots/ as evidence.
HOST sqlldr userid=bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db control=database/dml/stg_prices.ctl log=screenshots/p4_05_sqlldr_prices.log bad=database/dml/stg_prices.bad silent=header,feedback
HOST sqlldr userid=bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db control=database/dml/stg_markets.ctl log=screenshots/p4_05_sqlldr_markets.log bad=database/dml/stg_markets.bad silent=header,feedback

-- Expected: 157,793 price rows and 320 market rows (raw file line count - 1).
SELECT 'STG_PRICES'  AS staging_table, COUNT(*) AS rows_loaded, MIN(line_no) AS first_line, MAX(line_no) AS last_line FROM stg_prices
UNION ALL
SELECT 'STG_MARKETS', COUNT(*), MIN(line_no), MAX(line_no) FROM stg_markets;

-- Spot check: raw line 152726 (Maize at Mugera, January 2025) arrived unchanged,
-- including the quoted two-value flag.
COLUMN market    FORMAT A10
COLUMN commodity FORMAT A10
COLUMN priceflag FORMAT A18
COLUMN category  FORMAT A20
SELECT line_no, raw_date, market, category, commodity, priceflag, price, usdprice
FROM   stg_prices
WHERE  line_no = 152726;

SPOOL OFF
EXIT
