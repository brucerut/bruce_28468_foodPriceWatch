-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/functions/04_fn_validate_observation.sql
-- Purpose    : Validate that a price observation has positive price_rwf,
--              non-null month, and valid foreign keys in MARKET, COMMODITY,
--              and PRICE_TYPE. Returns 'VALID' or raises a clear error.
-- Called from: sp_record_price, pkg_price_watch, and pre-entry validation tests.
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_validate_observation (
  p_market_id     IN price_observation.market_id%TYPE,
  p_commodity_id  IN price_observation.commodity_id%TYPE,
  p_price_type_id IN price_observation.price_type_id%TYPE,
  p_obs_month     IN price_observation.obs_month%TYPE,
  p_price_rwf     IN price_observation.price_rwf%TYPE
) RETURN VARCHAR2 IS
  v_count             PLS_INTEGER;
  e_null_input        EXCEPTION;
  e_invalid_price     EXCEPTION;
  e_unknown_reference EXCEPTION;
BEGIN
  IF p_market_id IS NULL OR p_commodity_id IS NULL
     OR p_price_type_id IS NULL OR p_obs_month IS NULL OR p_price_rwf IS NULL THEN
    RAISE e_null_input;
  END IF;

  IF p_price_rwf <= 0 THEN
    RAISE e_invalid_price;
  END IF;

  SELECT COUNT(*) INTO v_count FROM market WHERE market_id = p_market_id;
  IF v_count = 0 THEN
    RAISE e_unknown_reference;
  END IF;

  SELECT COUNT(*) INTO v_count FROM commodity WHERE commodity_id = p_commodity_id;
  IF v_count = 0 THEN
    RAISE e_unknown_reference;
  END IF;

  SELECT COUNT(*) INTO v_count FROM price_type WHERE price_type_id = p_price_type_id;
  IF v_count = 0 THEN
    RAISE e_unknown_reference;
  END IF;

  RETURN 'VALID';
EXCEPTION
  WHEN e_null_input THEN
    RAISE_APPLICATION_ERROR(-20011, 'All observation fields (market, commodity, price type, month, price) are required.');
  WHEN e_invalid_price THEN
    RAISE_APPLICATION_ERROR(-20012, 'Price (RWF) must be strictly greater than 0.');
  WHEN e_unknown_reference THEN
    RAISE_APPLICATION_ERROR(-20013, 'Invalid reference: market_id, commodity_id, or price_type_id does not exist.');
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(-20099, 'Unexpected error in fn_validate_observation: ' || SUBSTR(SQLERRM, 1, 200));
END fn_validate_observation;
/
