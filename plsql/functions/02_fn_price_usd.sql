-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/functions/02_fn_price_usd.sql
-- Purpose    : Convert an RWF food price into USD using EXCHANGE_RATE for the
--              observation month (or most recent prior rate month).
-- Called from: Analytics queries, reporting views, and pkg_price_watch.
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_price_usd (
  p_price_rwf IN price_observation.price_rwf%TYPE,
  p_obs_month IN price_observation.obs_month%TYPE
) RETURN NUMBER IS
  v_rate_month   exchange_rate.rate_month%TYPE;
  v_rwf_per_usd  exchange_rate.rwf_per_usd%TYPE;
  e_null_input   EXCEPTION;
  e_invalid_price EXCEPTION;
  e_missing_rate EXCEPTION;
BEGIN
  IF p_price_rwf IS NULL OR p_obs_month IS NULL THEN
    RAISE e_null_input;
  END IF;

  IF p_price_rwf < 0 THEN
    RAISE e_invalid_price;
  END IF;

  SELECT MAX(rate_month)
  INTO   v_rate_month
  FROM   exchange_rate
  WHERE  rate_month <= TRUNC(p_obs_month, 'MM');

  IF v_rate_month IS NULL THEN
    RAISE e_missing_rate;
  END IF;

  SELECT rwf_per_usd
  INTO   v_rwf_per_usd
  FROM   exchange_rate
  WHERE  rate_month = v_rate_month;

  IF v_rwf_per_usd <= 0 THEN
    RAISE ZERO_DIVIDE;
  END IF;

  RETURN ROUND(p_price_rwf / v_rwf_per_usd, 4);
EXCEPTION
  WHEN e_null_input THEN
    RAISE_APPLICATION_ERROR(-20004, 'Price (RWF) and observation month are required for USD conversion.');
  WHEN e_invalid_price THEN
    RAISE_APPLICATION_ERROR(-20005, 'Price (RWF) cannot be negative for USD conversion.');
  WHEN e_missing_rate OR NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20006, 'No exchange rate available on or before ' || TO_CHAR(p_obs_month, 'YYYY-MM') || '.');
  WHEN ZERO_DIVIDE THEN
    RAISE_APPLICATION_ERROR(-20007, 'Exchange rate must be greater than zero.');
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(-20099, 'Unexpected error in fn_price_usd: ' || SUBSTR(SQLERRM, 1, 200));
END fn_price_usd;
/
