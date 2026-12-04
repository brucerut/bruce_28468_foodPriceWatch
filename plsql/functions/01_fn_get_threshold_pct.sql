-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/functions/01_fn_get_threshold_pct.sql
-- Purpose    : Lookup maximum allowed month-over-month price increase (%)
--              for a commodity from PRICE_THRESHOLD, falling back to the
--              system default (25%) if no custom threshold row exists.
-- Called from: sp_generate_alerts_bulk, pkg_price_watch, and SQL queries.
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_get_threshold_pct (
  p_commodity_id IN commodity.commodity_id%TYPE
) RETURN price_threshold.max_increase_pct%TYPE IS
  c_default_threshold_pct CONSTANT price_threshold.max_increase_pct%TYPE := 25;
  v_threshold_pct         price_threshold.max_increase_pct%TYPE;
  v_commodity_exists      PLS_INTEGER;
  e_null_input            EXCEPTION;
  e_unknown_reference     EXCEPTION;
BEGIN
  IF p_commodity_id IS NULL THEN
    RAISE e_null_input;
  END IF;

  SELECT COUNT(*)
  INTO   v_commodity_exists
  FROM   commodity
  WHERE  commodity_id = p_commodity_id;

  IF v_commodity_exists = 0 THEN
    RAISE e_unknown_reference;
  END IF;

  SELECT max_increase_pct
  INTO   v_threshold_pct
  FROM   price_threshold
  WHERE  commodity_id = p_commodity_id;

  RETURN v_threshold_pct;
EXCEPTION
  WHEN e_null_input THEN
    RAISE_APPLICATION_ERROR(-20001, 'Commodity ID cannot be NULL when looking up price threshold.');
  WHEN e_unknown_reference THEN
    RAISE_APPLICATION_ERROR(-20002, 'Commodity ID ' || p_commodity_id || ' does not exist in COMMODITY.');
  WHEN NO_DATA_FOUND THEN
    RETURN c_default_threshold_pct;
  WHEN TOO_MANY_ROWS THEN
    RAISE_APPLICATION_ERROR(-20003, 'Multiple threshold rules found for commodity ID ' || p_commodity_id || '.');
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(-20099, 'Unexpected error in fn_get_threshold_pct: ' || SUBSTR(SQLERRM, 1, 200));
END fn_get_threshold_pct;
/
