-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : C
-- Project    : Rwanda Food Price Watch
-- Script     : database/tests/08_constraint_tests.sql  (Phase IV - Task 3)
-- Purpose    : Prove that every constraint type works: each statement marked
--              "MUST FAIL" is rejected with the Oracle error shown in the
--              spool file. DEFAULT values are shown being applied. Nothing is
--              kept: the script ends with ROLLBACK.
-- Run as     : bruce_admin:  sqlplus /nolog @database/tests/08_constraint_tests.sql
-- =============================================================================

SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET ECHO ON
SET LINESIZE 200 PAGESIZE 200
ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD';
SPOOL screenshots/p4_08_constraint_tests_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

WHENEVER SQLERROR CONTINUE

-- ===========================================================================
-- 1. PRIMARY KEY  (MUST FAIL: ORA-00001 ... PK_PROVINCE)
--    province_id 1 already belongs to Eastern Province.
-- ===========================================================================
INSERT INTO province (province_id, province_name) VALUES (1, 'Test Province');

-- ===========================================================================
-- 2. UNIQUE  (MUST FAIL: ORA-00001 ... UQ_PROVINCE_PROVINCE_NAME)
--    A second province called "Eastern Province".
-- ===========================================================================
INSERT INTO province (province_name) VALUES ('Eastern Province');

--    Composite unique key (MUST FAIL: ORA-00001 ... UQ_PRICE_OBSERVATION_...)
--    A second retail Maize price for Mugera in January 2025.
INSERT INTO price_observation (market_id, commodity_id, price_type_id, obs_month, price_rwf)
VALUES (2374, 51, 1, DATE '2025-01-01', 500);

-- ===========================================================================
-- 3. FOREIGN KEY  (MUST FAIL: ORA-02291 ... FK_PRICE_OBSERVATION_MARKET)
--    Market 999999 does not exist.
-- ===========================================================================
INSERT INTO price_observation (market_id, commodity_id, price_type_id, obs_month, price_rwf)
VALUES (999999, 51, 1, DATE '2026-09-01', 500);

--    (MUST FAIL: ORA-02291 ... FK_COMMODITY_CATEGORY) category 99 does not exist.
INSERT INTO commodity (commodity_id, commodity_name, category_id, unit_id)
VALUES (99999, 'Test commodity', 99, 1);

-- ===========================================================================
-- 4. NOT NULL  (MUST FAIL: ORA-01400 cannot insert NULL into MARKET.MARKET_NAME)
-- ===========================================================================
INSERT INTO market (market_id, market_name, district_id, latitude, longitude)
VALUES (99999, NULL, 5, -1.6, 30.28);

-- ===========================================================================
-- 5. CHECK constraints (each MUST FAIL: ORA-02290 check constraint violated)
-- ===========================================================================
-- price must be greater than 0               -> CK_PRICE_OBSERVATION_PRICE_RWF
INSERT INTO price_observation (market_id, commodity_id, price_type_id, obs_month, price_rwf)
VALUES (2374, 51, 1, DATE '2026-09-01', 0);

-- a month is stored as its first day         -> CK_PRICE_OBSERVATION_OBS_MONTH
INSERT INTO price_observation (market_id, commodity_id, price_type_id, obs_month, price_rwf)
VALUES (2374, 51, 1, DATE '2026-09-15', 450);

-- coordinates must be inside Rwanda (latitude 0.35 is north of the equator) -> CK_MARKET_LATITUDE
INSERT INTO market (market_id, market_name, district_id, latitude, longitude)
VALUES (99999, 'Outside test', 5, 0.35, 30.28);

-- only known price types                     -> CK_PRICE_TYPE_PRICE_TYPE_NAME
INSERT INTO price_type (price_type_name) VALUES ('Farmgate');

-- threshold between 1 and 500 %              -> CK_PRICE_THRESHOLD_MAX_INCREASE_PCT
UPDATE price_threshold SET max_increase_pct = 0 WHERE commodity_id = 51;

-- alert status must be a known value         -> CK_PRICE_ALERT_STATUS
INSERT INTO price_alert (observation_id, previous_price_rwf, pct_change, threshold_pct, status)
VALUES (152725, 571.25, -24.14, 20, 'DONE');

-- a CLOSED alert needs a closing time        -> CK_PRICE_ALERT_CLOSED_AT
INSERT INTO price_alert (observation_id, previous_price_rwf, pct_change, threshold_pct, status, closed_at)
VALUES (152725, 571.25, -24.14, 20, 'CLOSED', NULL);

-- audit actions are a fixed list             -> CK_AUDIT_LOG_ACTION
INSERT INTO audit_log (table_name, record_id, action) VALUES ('PRICE_OBSERVATION', '1', 'TRUNCATE');

-- ===========================================================================
-- 6. DEFAULT  (MUST SUCCEED: the defaults fill the columns we leave out)
-- ===========================================================================
INSERT INTO price_observation (market_id, commodity_id, price_type_id, obs_month, price_rwf)
VALUES (2374, 51, 1, DATE '2026-09-01', 450);

COLUMN entered_by FORMAT A12
SELECT observation_id, obs_month, price_rwf, entered_by,
       TO_CHAR(entered_at, 'YYYY-MM-DD HH24:MI:SS') AS entered_at
FROM   price_observation
WHERE  market_id = 2374 AND commodity_id = 51 AND obs_month = DATE '2026-09-01';

INSERT INTO price_alert (observation_id, previous_price_rwf, pct_change, threshold_pct)
VALUES (152725, 571.25, -24.14, 20);

SELECT alert_id, status, TO_CHAR(created_at, 'YYYY-MM-DD HH24:MI:SS') AS created_at
FROM   price_alert;

ROLLBACK;

-- ===========================================================================
-- Status of all table constraints (name, type, table, status, validated)
-- ===========================================================================
COLUMN table_name      FORMAT A22
COLUMN constraint_name FORMAT A50
COLUMN type            FORMAT A4
SELECT table_name, constraint_name,
       DECODE(constraint_type, 'P', 'PK', 'U', 'UQ', 'R', 'FK',
              'C', CASE WHEN search_condition_vc LIKE '%IS NOT NULL' THEN 'NN' ELSE 'CK' END) AS type,
       status, validated
FROM   user_constraints
WHERE  table_name NOT LIKE 'STG%' AND constraint_type IN ('P', 'U', 'R', 'C')
ORDER  BY table_name, DECODE(constraint_type, 'P', 1, 'U', 2, 'R', 3, 4), constraint_name;

-- Summary: every table constraint is ENABLED and VALIDATED
SELECT DECODE(constraint_type, 'P', 'PRIMARY KEY', 'U', 'UNIQUE', 'R', 'FOREIGN KEY',
              'C', CASE WHEN search_condition_vc LIKE '%IS NOT NULL' THEN 'NOT NULL' ELSE 'CHECK' END) AS constraint_type,
       COUNT(*) AS total,
       SUM(CASE WHEN status = 'ENABLED' THEN 1 ELSE 0 END)     AS enabled,
       SUM(CASE WHEN validated = 'VALIDATED' THEN 1 ELSE 0 END) AS validated
FROM   user_constraints
WHERE  table_name NOT LIKE 'STG%' AND constraint_type IN ('P', 'U', 'R', 'C')
GROUP  BY DECODE(constraint_type, 'P', 'PRIMARY KEY', 'U', 'UNIQUE', 'R', 'FOREIGN KEY',
              'C', CASE WHEN search_condition_vc LIKE '%IS NOT NULL' THEN 'NOT NULL' ELSE 'CHECK' END)
ORDER  BY 1;

-- View constraints (WITH CHECK OPTION / WITH READ ONLY) are named too. Oracle
-- always shows them as NOT VALIDATED because a view stores no rows to check;
-- they are enforced on every DML through the view (see 04_views output).
COLUMN view_name FORMAT A22
COLUMN view_constraint FORMAT A12
SELECT table_name AS view_name, constraint_name,
       DECODE(constraint_type, 'V', 'CHECK OPTION', 'O', 'READ ONLY') AS view_constraint, status
FROM   user_constraints
WHERE  constraint_type IN ('V', 'O')
ORDER  BY 1;

-- Must return no rows: no system-generated constraint names anywhere
SELECT table_name, constraint_name FROM user_constraints WHERE constraint_name LIKE 'SYS%';

-- Columns with a DEFAULT value
COLUMN column_name  FORMAT A20
COLUMN data_default FORMAT A15
SELECT table_name, column_name, data_default
FROM   user_tab_columns
WHERE  data_default IS NOT NULL AND table_name NOT LIKE 'STG%' AND identity_column = 'NO'
ORDER  BY table_name, column_name;

SPOOL OFF
EXIT
