-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/functions/03_fn_pct_change.sql
-- Purpose    : Calculate month-over-month percentage price change for a given
--              market, commodity, price_type, and observation month.
-- Called from: sp_generate_alerts_bulk, pkg_price_watch, and test scripts.
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_pct_change (
  p_market_id     IN price_observation.market_id%TYPE,
  p_commodity_id  IN price_observation.commodity_id%TYPE,
  p_price_type_id IN price_observation.price_type_id%TYPE,
  p_obs_month     IN price_observation.obs_month%TYPE
) RETURN NUMBER IS
  v_curr_price price_observation.price_rwf%TYPE;
  v_prev_price price_observation.price_rwf%TYPE;
  v_prev_month price_observation.obs_month%TYPE;
  e_null_input EXCEPTION;
  e_no_history EXCEPTION;
BEGIN
  IF p_market_id IS NULL OR p_commodity_id IS NULL
     OR p_price_type_id IS NULL OR p_obs_month IS NULL THEN
    RAISE e_null_input;
  END IF;

  SELECT price_rwf
  INTO   v_curr_price
  FROM   price_observation
  WHERE  market_id     = p_market_id
    AND  commodity_id  = p_commodity_id
    AND  price_type_id = p_price_type_id
    AND  obs_month     = TRUNC(p_obs_month, 'MM');

  SELECT MAX(obs_month)
  INTO   v_prev_month
  FROM   price_observation
  WHERE  market_id     = p_market_id
    AND  commodity_id  = p_commodity_id
    AND  price_type_id = p_price_type_id
    AND  obs_month     < TRUNC(p_obs_month, 'MM');

  IF v_prev_month IS NULL THEN
    RAISE e_no_history;
  END IF;

  SELECT price_rwf
  INTO   v_prev_price
  FROM   price_observation
  WHERE  market_id     = p_market_id
    AND  commodity_id  = p_commodity_id
    AND  price_type_id = p_price_type_id
    AND  obs_month     = v_prev_month;

  IF v_prev_price = 0 THEN
    RAISE ZERO_DIVIDE;
  END IF;

  RETURN ROUND(((v_curr_price - v_prev_price) / v_prev_price) * 100, 2);
EXCEPTION
  WHEN e_null_input THEN
    RAISE_APPLICATION_ERROR(-20008, 'Market, commodity, price type, and observation month are all required.');
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20009, 'No price observation found for the requested market, commodity, type, and month.');
  WHEN e_no_history THEN
    RETURN NULL;
  WHEN ZERO_DIVIDE THEN
    RAISE_APPLICATION_ERROR(-20010, 'Previous price is zero; percentage change is undefined.');
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(-20099, 'Unexpected error in fn_pct_change: ' || SUBSTR(SQLERRM, 1, 200));
END fn_pct_change;
/
