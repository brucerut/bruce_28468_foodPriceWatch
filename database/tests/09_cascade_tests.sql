-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : C
-- Project    : Rwanda Food Price Watch
-- Script     : database/tests/09_cascade_tests.sql  (Phase IV - Task 4)
-- Purpose    : Demonstrate each delete rule by deleting a parent row and
--              showing what happened to its child rows:
--                ON DELETE CASCADE  -> child rows deleted
--                ON DELETE SET NULL -> child FK set to NULL
--                NO ACTION          -> delete rejected (ORA-02292)
--              and show how a key update is done without ON UPDATE CASCADE.
--              Every test is rolled back; the data is unchanged at the end.
-- Run as     : bruce_admin:  sqlplus /nolog @database/tests/09_cascade_tests.sql
-- =============================================================================
-- KEY UPDATES IN ORACLE (ON UPDATE CASCADE does not exist)
--   1. Our primary keys are surrogate ids (or stable WFP ids) that carry no
--      meaning, so they never need to change: a rename changes the name column.
--   2. If a key really must change: insert the parent with the new key, update
--      the children to point to it, then delete the old parent - all in one
--      transaction, so no child is ever orphaned (demonstrated in test 4).
--   3. Updating the parent key directly while children exist fails with
--      ORA-02292, which protects the data.
-- =============================================================================

SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET ECHO ON
SET LINESIZE 200 PAGESIZE 100
ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD';
SPOOL screenshots/p4_09_cascade_tests_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

WHENEVER SQLERROR CONTINUE

-- The delete rule of every foreign key
COLUMN constraint_name FORMAT A40
COLUMN child_table     FORMAT A18
COLUMN parent_table    FORMAT A18
SELECT c.constraint_name, c.table_name AS child_table, p.table_name AS parent_table, c.delete_rule
FROM   user_constraints c
JOIN   user_constraints p ON p.constraint_name = c.r_constraint_name
WHERE  c.constraint_type = 'R'
ORDER  BY c.delete_rule, c.constraint_name;

-- ===========================================================================
-- TEST 1a - ON DELETE CASCADE  (fk_observation_flag_price_observation)
-- Observation 152725 (Maize, Mugera, Jan 2025) has two flag rows.
-- ===========================================================================
SELECT observation_id, COUNT(*) AS flag_rows_before
FROM   observation_flag WHERE observation_id = 152725 GROUP BY observation_id;

DELETE FROM price_observation WHERE observation_id = 152725;

SELECT COUNT(*) AS flag_rows_after FROM observation_flag WHERE observation_id = 152725;
-- -> 0: the flags were deleted together with their observation.
ROLLBACK;

-- ===========================================================================
-- TEST 1b - ON DELETE CASCADE  (fk_price_threshold_commodity)
-- A new commodity with a threshold and no prices: deleting it removes the
-- threshold automatically.
-- ===========================================================================
INSERT INTO commodity (commodity_id, commodity_name, category_id, unit_id) VALUES (99999, 'Test millet', 1, 1);
INSERT INTO price_threshold (commodity_id, max_increase_pct) VALUES (99999, 30);
SELECT COUNT(*) AS threshold_rows_before FROM price_threshold WHERE commodity_id = 99999;

DELETE FROM commodity WHERE commodity_id = 99999;

SELECT COUNT(*) AS threshold_rows_after FROM price_threshold WHERE commodity_id = 99999;
ROLLBACK;

-- ===========================================================================
-- TEST 2 - ON DELETE SET NULL  (fk_market_district)
-- District Rubavu (25) has markets. Deleting the district keeps the markets
-- and all their prices; their district_id becomes NULL.
-- ===========================================================================
COLUMN market_name FORMAT A20
SELECT market_id, market_name, district_id FROM market WHERE district_id = 25 ORDER BY market_id;

SELECT COUNT(*) AS prices_in_these_markets
FROM   price_observation WHERE market_id IN (SELECT market_id FROM market WHERE district_id = 25);

DELETE FROM district WHERE district_id = 25;

SELECT market_id, market_name, district_id
FROM   market WHERE market_id IN (1063, 1084) ORDER BY market_id;
-- -> the markets still exist with district_id NULL, and no price was lost:
SELECT COUNT(*) AS prices_still_there FROM price_observation WHERE market_id = 1063;
ROLLBACK;

-- ===========================================================================
-- TEST 3 - NO ACTION  (each DELETE below MUST FAIL with ORA-02292)
-- ===========================================================================
-- 3a. Maize (51) has thousands of prices      -> fk_price_observation_commodity
DELETE FROM commodity WHERE commodity_id = 51;

-- 3b. Eastern Province (1) has districts      -> fk_district_province
DELETE FROM province WHERE province_id = 1;

-- 3c. A price that raised an alert cannot be deleted while the alert exists
--     -> fk_price_alert_price_observation
INSERT INTO price_alert (observation_id, previous_price_rwf, pct_change, threshold_pct)
VALUES (152725, 571.25, -24.14, 20);
DELETE FROM price_observation WHERE observation_id = 152725;

-- The rows are all still there
SELECT (SELECT COUNT(*) FROM commodity WHERE commodity_id = 51)            AS maize_exists,
       (SELECT COUNT(*) FROM province  WHERE province_id = 1)              AS province_exists,
       (SELECT COUNT(*) FROM price_observation WHERE observation_id = 152725) AS observation_exists
FROM   dual;
ROLLBACK;

-- ===========================================================================
-- TEST 4 - Key update without ON UPDATE CASCADE
-- ===========================================================================
-- 4a. Changing a parent key that has children MUST FAIL (ORA-02292)
UPDATE unit SET unit_id = 9 WHERE unit_name = 'L';

-- 4b. The safe way, in one transaction: new parent -> move children -> old parent
INSERT INTO unit (unit_id, unit_name) VALUES (9, 'L_NEW');
UPDATE commodity SET unit_id = 9 WHERE unit_id = (SELECT unit_id FROM unit WHERE unit_name = 'L');
DELETE FROM unit WHERE unit_name = 'L';
UPDATE unit SET unit_name = 'L' WHERE unit_id = 9;

COLUMN commodity_name FORMAT A12
SELECT k.commodity_name, k.unit_id, u.unit_name
FROM   commodity k JOIN unit u ON u.unit_id = k.unit_id
WHERE  u.unit_name = 'L' ORDER BY k.commodity_name;
-- -> the three litre products now point to unit 9, with no orphan at any moment.
ROLLBACK;

-- After all tests: nothing changed
SELECT (SELECT COUNT(*) FROM price_observation) AS observations,
       (SELECT COUNT(*) FROM observation_flag)  AS flags,
       (SELECT COUNT(*) FROM district)          AS districts,
       (SELECT COUNT(*) FROM price_alert)       AS alerts,
       (SELECT unit_id FROM unit WHERE unit_name = 'L') AS litre_unit_id
FROM   dual;

SPOOL OFF
EXIT
