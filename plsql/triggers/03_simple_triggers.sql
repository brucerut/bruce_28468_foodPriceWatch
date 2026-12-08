-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/triggers/03_simple_triggers.sql  (Phase VI - Task 3)
-- Purpose    : One simple STATEMENT-level trigger per protected table. Each
--              fires once per INSERT/UPDATE/DELETE statement (even if it
--              touches 0 rows, because the attempt itself must be logged),
--              logs the attempt through sp_log_attempt and blocks it with a
--              clear message on weekdays and holidays.
--              PRICE_OBSERVATION has the compound trigger instead (04).
--              Not protected on purpose: HOLIDAYS (the administrator must be
--              able to load next month's holidays on a weekday) and the two
--              log tables (logging must never be blocked).
-- Run as     : bruce_admin (via run_phase6.sql)
-- =============================================================================

CREATE OR REPLACE TRIGGER trg_price_alert_rule
BEFORE INSERT OR UPDATE OR DELETE ON price_alert
BEGIN
  sp_log_attempt('PRICE_ALERT', CASE WHEN INSERTING THEN 'INSERT'
                              WHEN UPDATING  THEN 'UPDATE'
                              ELSE 'DELETE' END);
END trg_price_alert_rule;
/

CREATE OR REPLACE TRIGGER trg_observation_flag_rule
BEFORE INSERT OR UPDATE OR DELETE ON observation_flag
BEGIN
  sp_log_attempt('OBSERVATION_FLAG', CASE WHEN INSERTING THEN 'INSERT'
                              WHEN UPDATING  THEN 'UPDATE'
                              ELSE 'DELETE' END);
END trg_observation_flag_rule;
/

CREATE OR REPLACE TRIGGER trg_price_threshold_rule
BEFORE INSERT OR UPDATE OR DELETE ON price_threshold
BEGIN
  sp_log_attempt('PRICE_THRESHOLD', CASE WHEN INSERTING THEN 'INSERT'
                              WHEN UPDATING  THEN 'UPDATE'
                              ELSE 'DELETE' END);
END trg_price_threshold_rule;
/

CREATE OR REPLACE TRIGGER trg_exchange_rate_rule
BEFORE INSERT OR UPDATE OR DELETE ON exchange_rate
BEGIN
  sp_log_attempt('EXCHANGE_RATE', CASE WHEN INSERTING THEN 'INSERT'
                              WHEN UPDATING  THEN 'UPDATE'
                              ELSE 'DELETE' END);
END trg_exchange_rate_rule;
/

CREATE OR REPLACE TRIGGER trg_market_rule
BEFORE INSERT OR UPDATE OR DELETE ON market
BEGIN
  sp_log_attempt('MARKET', CASE WHEN INSERTING THEN 'INSERT'
                              WHEN UPDATING  THEN 'UPDATE'
                              ELSE 'DELETE' END);
END trg_market_rule;
/

CREATE OR REPLACE TRIGGER trg_commodity_rule
BEFORE INSERT OR UPDATE OR DELETE ON commodity
BEGIN
  sp_log_attempt('COMMODITY', CASE WHEN INSERTING THEN 'INSERT'
                              WHEN UPDATING  THEN 'UPDATE'
                              ELSE 'DELETE' END);
END trg_commodity_rule;
/

CREATE OR REPLACE TRIGGER trg_district_rule
BEFORE INSERT OR UPDATE OR DELETE ON district
BEGIN
  sp_log_attempt('DISTRICT', CASE WHEN INSERTING THEN 'INSERT'
                              WHEN UPDATING  THEN 'UPDATE'
                              ELSE 'DELETE' END);
END trg_district_rule;
/

CREATE OR REPLACE TRIGGER trg_province_rule
BEFORE INSERT OR UPDATE OR DELETE ON province
BEGIN
  sp_log_attempt('PROVINCE', CASE WHEN INSERTING THEN 'INSERT'
                              WHEN UPDATING  THEN 'UPDATE'
                              ELSE 'DELETE' END);
END trg_province_rule;
/

CREATE OR REPLACE TRIGGER trg_category_rule
BEFORE INSERT OR UPDATE OR DELETE ON category
BEGIN
  sp_log_attempt('CATEGORY', CASE WHEN INSERTING THEN 'INSERT'
                              WHEN UPDATING  THEN 'UPDATE'
                              ELSE 'DELETE' END);
END trg_category_rule;
/

CREATE OR REPLACE TRIGGER trg_unit_rule
BEFORE INSERT OR UPDATE OR DELETE ON unit
BEGIN
  sp_log_attempt('UNIT', CASE WHEN INSERTING THEN 'INSERT'
                              WHEN UPDATING  THEN 'UPDATE'
                              ELSE 'DELETE' END);
END trg_unit_rule;
/

CREATE OR REPLACE TRIGGER trg_price_type_rule
BEFORE INSERT OR UPDATE OR DELETE ON price_type
BEGIN
  sp_log_attempt('PRICE_TYPE', CASE WHEN INSERTING THEN 'INSERT'
                              WHEN UPDATING  THEN 'UPDATE'
                              ELSE 'DELETE' END);
END trg_price_type_rule;
/

CREATE OR REPLACE TRIGGER trg_price_flag_rule
BEFORE INSERT OR UPDATE OR DELETE ON price_flag
BEGIN
  sp_log_attempt('PRICE_FLAG', CASE WHEN INSERTING THEN 'INSERT'
                              WHEN UPDATING  THEN 'UPDATE'
                              ELSE 'DELETE' END);
END trg_price_flag_rule;
/
