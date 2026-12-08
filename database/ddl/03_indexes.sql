-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : C
-- Project    : Rwanda Food Price Watch
-- Script     : database/ddl/03_indexes.sql  (Phase IV - Task 5)
-- Purpose    : Index every foreign key column and the columns used most in
--              WHERE / JOIN / ORDER BY, in the PRICEWATCH_IDX tablespace, and
--              compare one execution plan before and after its index.
-- Run as     : bruce_admin, after the data is loaded (07_load_tables.sql), so
--              the optimizer sees the real 157,793 rows:
--                sqlplus /nolog @database/ddl/03_indexes.sql
-- =============================================================================
-- FK columns already covered by the leading column of a PK/UQ index:
--   price_observation.market_id   -> uq_price_observation_market_commodity_type_month
--   observation_flag.observation_id -> pk_observation_flag
--   price_threshold.commodity_id  -> pk_price_threshold
-- =============================================================================

SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET ECHO ON
SET LINESIZE 230 PAGESIZE 200
SPOOL screenshots/p4_03_indexes_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

-- Re-runnable: drop the indexes this script creates.
BEGIN
  FOR i IN (SELECT index_name FROM user_indexes WHERE index_name LIKE 'IDX\_%' ESCAPE '\') LOOP
    EXECUTE IMMEDIATE 'DROP INDEX ' || i.index_name;
  END LOOP;
END;
/

-- ===========================================================================
-- EXECUTION PLAN BEFORE: monthly average Maize price since January 2025
-- ===========================================================================
EXPLAIN PLAN SET STATEMENT_ID = 'BEFORE' FOR
SELECT obs_month, ROUND(AVG(price_rwf), 2) AS avg_price_rwf
FROM   price_observation
WHERE  commodity_id = 51
AND    obs_month >= DATE '2025-01-01'
GROUP  BY obs_month
ORDER  BY obs_month;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'BEFORE', 'BASIC +ROWS +COST +PREDICATE'));

WHENEVER SQLERROR EXIT FAILURE

-- ===========================================================================
-- FOREIGN KEY INDEXES (speed up joins; stop full-table locks on parent delete)
-- ===========================================================================
CREATE INDEX idx_district_province_id           ON district (province_id)            TABLESPACE pricewatch_idx;
CREATE INDEX idx_market_district_id             ON market (district_id)              TABLESPACE pricewatch_idx;
CREATE INDEX idx_commodity_category_id          ON commodity (category_id)           TABLESPACE pricewatch_idx;
CREATE INDEX idx_commodity_unit_id              ON commodity (unit_id)               TABLESPACE pricewatch_idx;
CREATE INDEX idx_price_observation_price_type_id ON price_observation (price_type_id) TABLESPACE pricewatch_idx;
CREATE INDEX idx_observation_flag_flag_id       ON observation_flag (flag_id)        TABLESPACE pricewatch_idx;
CREATE INDEX idx_price_alert_observation_id     ON price_alert (observation_id)      TABLESPACE pricewatch_idx;

-- ===========================================================================
-- SEARCH INDEXES
-- ===========================================================================
-- Composite: the spike check and the dashboard read one commodity across
-- months; it also covers the FK on commodity_id (leading column).
CREATE INDEX idx_price_observation_commodity_id_obs_month
  ON price_observation (commodity_id, obs_month) TABLESPACE pricewatch_idx;

-- The nightly job reads the latest month of all prices.
CREATE INDEX idx_price_observation_obs_month ON price_observation (obs_month) TABLESPACE pricewatch_idx;

-- Function-based: case-insensitive market search (WHERE UPPER(market_name) = ...).
CREATE INDEX idx_market_market_name_upper ON market (UPPER(market_name)) TABLESPACE pricewatch_idx;

-- The analyst's screen lists alerts by status (OPEN first).
CREATE INDEX idx_price_alert_status ON price_alert (status) TABLESPACE pricewatch_idx;

WHENEVER SQLERROR CONTINUE

-- ===========================================================================
-- EXECUTION PLAN AFTER: the same query now uses the composite index
-- ===========================================================================
EXPLAIN PLAN SET STATEMENT_ID = 'AFTER' FOR
SELECT obs_month, ROUND(AVG(price_rwf), 2) AS avg_price_rwf
FROM   price_observation
WHERE  commodity_id = 51
AND    obs_month >= DATE '2025-01-01'
GROUP  BY obs_month
ORDER  BY obs_month;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'AFTER', 'BASIC +ROWS +COST +PREDICATE'));

-- The query result itself
SELECT obs_month, ROUND(AVG(price_rwf), 2) AS avg_price_rwf
FROM   price_observation
WHERE  commodity_id = 51
AND    obs_month >= DATE '2025-01-01'
GROUP  BY obs_month
ORDER  BY obs_month;

-- Function-based index in use
EXPLAIN PLAN SET STATEMENT_ID = 'FBI' FOR
SELECT market_id, market_name FROM market WHERE UPPER(market_name) = 'MUGERA';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'FBI', 'BASIC +PREDICATE'));

-- ===========================================================================
-- Every index, its columns and tablespace
-- ===========================================================================
COLUMN index_name      FORMAT A50
COLUMN table_name      FORMAT A18
COLUMN columns         FORMAT A45
COLUMN tablespace_name FORMAT A15
COLUMN uniqueness      FORMAT A9
SELECT i.table_name, i.index_name, i.uniqueness, i.tablespace_name,
       LISTAGG(c.column_name, ', ') WITHIN GROUP (ORDER BY c.column_position) AS columns
FROM   user_indexes i
JOIN   user_ind_columns c ON c.index_name = i.index_name
WHERE  i.table_name NOT LIKE 'STG%'
GROUP  BY i.table_name, i.index_name, i.uniqueness, i.tablespace_name
ORDER  BY i.table_name, i.index_name;

-- The expression behind the function-based index (shown above as SYS_NC... column)
COLUMN column_expression FORMAT A30
SELECT index_name, column_expression FROM user_ind_expressions;

SPOOL OFF
EXIT
