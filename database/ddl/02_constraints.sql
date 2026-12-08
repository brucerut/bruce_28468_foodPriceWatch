-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : C
-- Project    : Rwanda Food Price Watch
-- Script     : database/ddl/02_constraints.sql  (Phase IV - Tasks 3 and 4)
-- Purpose    : Add the named PRIMARY KEY, UNIQUE, FOREIGN KEY and CHECK
--              constraints. PK and UNIQUE indexes go to PRICEWATCH_IDX.
--              Every FK has an explicit delete rule (Task 4).
-- Run as     : bruce_admin, after 01_create_tables.sql:
--                sqlplus /nolog @database/ddl/02_constraints.sql
-- =============================================================================
-- Naming: pk_<table> | uq_<table>_<column> | fk_<child>_<parent> |
--         ck_<table>_<column>
-- Delete rules: ON DELETE CASCADE, ON DELETE SET NULL, or NO ACTION
-- (Oracle's default, written as no clause). Oracle has no ON UPDATE CASCADE.
-- =============================================================================

SET VERIFY OFF
CONNECT bruce_admin/&&admin_pw@//localhost:1521/c_28468_bruce_pricewatch_db
SET ECHO ON
SET LINESIZE 200 PAGESIZE 200
SPOOL screenshots/p4_02_constraints_output.txt

COLUMN pdb      FORMAT A28
COLUMN username FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;

WHENEVER SQLERROR EXIT FAILURE

-- ===========================================================================
-- PRIMARY KEYS
-- ===========================================================================
ALTER TABLE province          ADD CONSTRAINT pk_province          PRIMARY KEY (province_id)    USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE district          ADD CONSTRAINT pk_district          PRIMARY KEY (district_id)    USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE market            ADD CONSTRAINT pk_market            PRIMARY KEY (market_id)      USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE category          ADD CONSTRAINT pk_category          PRIMARY KEY (category_id)    USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE unit              ADD CONSTRAINT pk_unit              PRIMARY KEY (unit_id)        USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE commodity         ADD CONSTRAINT pk_commodity         PRIMARY KEY (commodity_id)   USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE price_type        ADD CONSTRAINT pk_price_type        PRIMARY KEY (price_type_id)  USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE price_flag        ADD CONSTRAINT pk_price_flag        PRIMARY KEY (flag_id)        USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE exchange_rate     ADD CONSTRAINT pk_exchange_rate     PRIMARY KEY (rate_month)     USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE price_observation ADD CONSTRAINT pk_price_observation PRIMARY KEY (observation_id) USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE observation_flag  ADD CONSTRAINT pk_observation_flag  PRIMARY KEY (observation_id, flag_id) USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE price_threshold   ADD CONSTRAINT pk_price_threshold   PRIMARY KEY (commodity_id)   USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE price_alert       ADD CONSTRAINT pk_price_alert       PRIMARY KEY (alert_id)       USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE audit_log         ADD CONSTRAINT pk_audit_log         PRIMARY KEY (audit_id)       USING INDEX TABLESPACE pricewatch_idx;

-- ===========================================================================
-- UNIQUE  (natural names may not repeat; one price per market/product/type/month)
-- ===========================================================================
ALTER TABLE province   ADD CONSTRAINT uq_province_province_name     UNIQUE (province_name)   USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE district   ADD CONSTRAINT uq_district_district_name     UNIQUE (district_name)   USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE market     ADD CONSTRAINT uq_market_market_name         UNIQUE (market_name)     USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE category   ADD CONSTRAINT uq_category_category_name     UNIQUE (category_name)   USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE unit       ADD CONSTRAINT uq_unit_unit_name             UNIQUE (unit_name)       USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE commodity  ADD CONSTRAINT uq_commodity_commodity_name   UNIQUE (commodity_name)  USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE price_type ADD CONSTRAINT uq_price_type_price_type_name UNIQUE (price_type_name) USING INDEX TABLESPACE pricewatch_idx;
ALTER TABLE price_flag ADD CONSTRAINT uq_price_flag_flag_name       UNIQUE (flag_name)       USING INDEX TABLESPACE pricewatch_idx;
-- Composite natural key; its index also serves the FK on market_id (leading column).
ALTER TABLE price_observation ADD CONSTRAINT uq_price_observation_market_commodity_type_month
  UNIQUE (market_id, commodity_id, price_type_id, obs_month) USING INDEX TABLESPACE pricewatch_idx;

-- ===========================================================================
-- FOREIGN KEYS with delete rules (see the FK decision table in data_dictionary.md)
-- ===========================================================================
-- NO ACTION: a province with districts cannot be deleted.
ALTER TABLE district ADD CONSTRAINT fk_district_province
  FOREIGN KEY (province_id) REFERENCES province (province_id);

-- SET NULL: if a district is removed, its markets and their price history stay;
-- the market's district simply becomes unknown (as for Hepfu in the raw data).
ALTER TABLE market ADD CONSTRAINT fk_market_district
  FOREIGN KEY (district_id) REFERENCES district (district_id) ON DELETE SET NULL;

-- NO ACTION: categories and units in use by commodities cannot be deleted.
ALTER TABLE commodity ADD CONSTRAINT fk_commodity_category
  FOREIGN KEY (category_id) REFERENCES category (category_id);
ALTER TABLE commodity ADD CONSTRAINT fk_commodity_unit
  FOREIGN KEY (unit_id) REFERENCES unit (unit_id);

-- NO ACTION: price history must never disappear because a parent is deleted.
ALTER TABLE price_observation ADD CONSTRAINT fk_price_observation_market
  FOREIGN KEY (market_id) REFERENCES market (market_id);
ALTER TABLE price_observation ADD CONSTRAINT fk_price_observation_commodity
  FOREIGN KEY (commodity_id) REFERENCES commodity (commodity_id);
ALTER TABLE price_observation ADD CONSTRAINT fk_price_observation_price_type
  FOREIGN KEY (price_type_id) REFERENCES price_type (price_type_id);

-- CASCADE: a flag row means nothing without its observation.
ALTER TABLE observation_flag ADD CONSTRAINT fk_observation_flag_price_observation
  FOREIGN KEY (observation_id) REFERENCES price_observation (observation_id) ON DELETE CASCADE;
-- NO ACTION: a flag value in use cannot be deleted.
ALTER TABLE observation_flag ADD CONSTRAINT fk_observation_flag_price_flag
  FOREIGN KEY (flag_id) REFERENCES price_flag (flag_id);

-- CASCADE: a threshold belongs to exactly one commodity and is useless without it.
ALTER TABLE price_threshold ADD CONSTRAINT fk_price_threshold_commodity
  FOREIGN KEY (commodity_id) REFERENCES commodity (commodity_id) ON DELETE CASCADE;

-- NO ACTION: a price that raised an alert cannot be deleted until the alert is
-- handled, so alert history is never lost silently.
ALTER TABLE price_alert ADD CONSTRAINT fk_price_alert_price_observation
  FOREIGN KEY (observation_id) REFERENCES price_observation (observation_id);

-- ===========================================================================
-- CHECK constraints (project rules)
-- ===========================================================================
-- Coordinates must fall inside Rwanda (lat -2.84..-1.05, lon 28.86..30.90).
ALTER TABLE market ADD CONSTRAINT ck_market_latitude  CHECK (latitude  BETWEEN -2.9 AND -1.0);
ALTER TABLE market ADD CONSTRAINT ck_market_longitude CHECK (longitude BETWEEN 28.8 AND 31.0);

ALTER TABLE price_type ADD CONSTRAINT ck_price_type_price_type_name CHECK (price_type_name IN ('Retail', 'Wholesale'));
ALTER TABLE price_flag ADD CONSTRAINT ck_price_flag_flag_name       CHECK (flag_name IN ('actual', 'aggregate'));

-- A price must be positive, and a month is stored as its first day.
ALTER TABLE price_observation ADD CONSTRAINT ck_price_observation_price_rwf CHECK (price_rwf > 0);
ALTER TABLE price_observation ADD CONSTRAINT ck_price_observation_obs_month
  CHECK (obs_month = TRUNC(obs_month, 'MM') AND obs_month >= DATE '2000-01-01');

ALTER TABLE exchange_rate ADD CONSTRAINT ck_exchange_rate_rate_month  CHECK (rate_month = TRUNC(rate_month, 'MM'));
ALTER TABLE exchange_rate ADD CONSTRAINT ck_exchange_rate_rwf_per_usd CHECK (rwf_per_usd > 0);

ALTER TABLE price_threshold ADD CONSTRAINT ck_price_threshold_max_increase_pct CHECK (max_increase_pct BETWEEN 1 AND 500);

ALTER TABLE price_alert ADD CONSTRAINT ck_price_alert_status
  CHECK (status IN ('OPEN', 'CONFIRMED', 'FALSE_ALARM', 'CLOSED'));
ALTER TABLE price_alert ADD CONSTRAINT ck_price_alert_previous_price_rwf CHECK (previous_price_rwf > 0);
-- A closed alert must have a closing time, and it cannot close before it was created.
ALTER TABLE price_alert ADD CONSTRAINT ck_price_alert_closed_at
  CHECK ((status <> 'CLOSED' OR closed_at IS NOT NULL) AND (closed_at IS NULL OR closed_at >= created_at));

ALTER TABLE audit_log ADD CONSTRAINT ck_audit_log_action CHECK (action IN ('INSERT', 'UPDATE', 'DELETE', 'DENIED'));

WHENEVER SQLERROR CONTINUE

-- ===========================================================================
-- Result: every constraint, its type, status and validation
-- ===========================================================================
COLUMN table_name      FORMAT A18
COLUMN constraint_name FORMAT A50
COLUMN type            FORMAT A6
COLUMN delete_rule     FORMAT A11
SELECT table_name, constraint_name,
       DECODE(constraint_type, 'P', 'PK', 'U', 'UQ', 'R', 'FK',
              'C', CASE WHEN search_condition_vc LIKE '%IS NOT NULL' THEN 'NN' ELSE 'CK' END) AS type,
       delete_rule, status, validated
FROM   user_constraints
WHERE  table_name NOT LIKE 'STG%' AND table_name NOT LIKE 'EXT%'
ORDER  BY table_name, DECODE(constraint_type, 'P', 1, 'U', 2, 'R', 3, 4), constraint_name;

-- Must return no rows: no system-generated constraint names
SELECT table_name, constraint_name FROM user_constraints WHERE constraint_name LIKE 'SYS%';

SPOOL OFF
EXIT
