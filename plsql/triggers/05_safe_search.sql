-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/triggers/05_safe_search.sql  (Phase VI - Task 6, SQL injection)
-- Purpose    : The one place where user text reaches dynamic SQL: the
--              analyst's market search (used by the dashboard / app).
--              Protection:
--                1. the market name is passed as a BIND VARIABLE (:name), so
--                   it is always data, never SQL;
--                2. the sort column is not taken from the user as text: it
--                   must be one of a fixed list (whitelist), checked with
--                   DBMS_ASSERT.SIMPLE_SQL_NAME before it is used;
--                3. input length is limited and the function returns a count
--                   or a cursor, never a dynamic statement built from input.
-- Run as     : bruce_admin (via run_phase6.sql), before 06 (which grants it).
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_search_market_prices (
  p_market_name IN market.market_name%TYPE,
  p_order_by    IN VARCHAR2 DEFAULT 'OBS_MONTH'
) RETURN SYS_REFCURSOR IS
  v_cursor   SYS_REFCURSOR;
  v_order_by VARCHAR2(30);
BEGIN
  IF p_market_name IS NULL OR LENGTH(p_market_name) > 80 THEN
    RAISE_APPLICATION_ERROR(-20110, 'Give a market name of 1 to 80 characters.');
  END IF;

  -- Whitelist: only these columns may be used to sort.
  v_order_by := UPPER(TRIM(p_order_by));
  IF v_order_by NOT IN ('OBS_MONTH', 'PRICE_RWF', 'COMMODITY_NAME') THEN
    RAISE_APPLICATION_ERROR(-20111, 'Sort by OBS_MONTH, PRICE_RWF or COMMODITY_NAME only.');
  END IF;
  v_order_by := DBMS_ASSERT.SIMPLE_SQL_NAME(v_order_by);

  OPEN v_cursor FOR
    'SELECT o.obs_month, m.market_name, c.commodity_name, o.price_rwf
     FROM   price_observation o
     JOIN   market m    ON m.market_id = o.market_id
     JOIN   commodity c ON c.commodity_id = o.commodity_id
     WHERE  UPPER(m.market_name) = UPPER(:name)
     ORDER  BY ' || v_order_by || ' DESC'
    USING p_market_name;
  RETURN v_cursor;
END fn_search_market_prices;
/
