-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/packages/02_pkg_price_watch_body.sql
-- Purpose    : Package body for PKG_PRICE_WATCH including a private helper
--              function (priv_compute_pct_delta) hidden from external callers.
-- =============================================================================
CREATE OR REPLACE PACKAGE BODY pkg_price_watch AS

  -- ---------------------------------------------------------------------------
  -- Private helper (not in package spec): computes rounded % delta between a
  -- current price and a prior price, raising ZERO_DIVIDE if prior price is 0.
  -- ---------------------------------------------------------------------------
  FUNCTION priv_compute_pct_delta (
    p_curr_price IN price_observation.price_rwf%TYPE,
    p_prev_price IN price_observation.price_rwf%TYPE
  ) RETURN NUMBER IS
  BEGIN
    IF p_prev_price IS NULL THEN
      RETURN NULL;
    END IF;

    IF p_prev_price = 0 THEN
      RAISE ZERO_DIVIDE;
    END IF;

    RETURN ROUND(((p_curr_price - p_prev_price) / p_prev_price) * 100, 2);
  END priv_compute_pct_delta;

  -- ---------------------------------------------------------------------------
  -- Public subprograms
  -- ---------------------------------------------------------------------------
  FUNCTION get_threshold_pct (
    p_commodity_id IN commodity.commodity_id%TYPE
  ) RETURN price_threshold.max_increase_pct%TYPE IS
  BEGIN
    RETURN fn_get_threshold_pct(p_commodity_id);
  END get_threshold_pct;

  FUNCTION convert_to_usd (
    p_price_rwf IN price_observation.price_rwf%TYPE,
    p_obs_month IN price_observation.obs_month%TYPE
  ) RETURN NUMBER IS
  BEGIN
    RETURN fn_price_usd(p_price_rwf, p_obs_month);
  END convert_to_usd;

  FUNCTION calc_mom_pct_change (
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

    RETURN priv_compute_pct_delta(v_curr_price, v_prev_price);
  EXCEPTION
    WHEN e_null_input THEN
      RAISE_APPLICATION_ERROR(-20060, 'Market, commodity, price type, and observation month are required.');
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20061, 'No price observation found for the requested parameters.');
    WHEN e_no_history THEN
      RETURN NULL;
    WHEN ZERO_DIVIDE THEN
      RAISE_APPLICATION_ERROR(-20062, 'Previous price is zero; percentage change is undefined.');
    WHEN OTHERS THEN
      RAISE_APPLICATION_ERROR(-20099, 'Unexpected error in calc_mom_pct_change: ' || SUBSTR(SQLERRM, 1, 200));
  END calc_mom_pct_change;

  FUNCTION validate_observation (
    p_market_id     IN price_observation.market_id%TYPE,
    p_commodity_id  IN price_observation.commodity_id%TYPE,
    p_price_type_id IN price_observation.price_type_id%TYPE,
    p_obs_month     IN price_observation.obs_month%TYPE,
    p_price_rwf     IN price_observation.price_rwf%TYPE
  ) RETURN VARCHAR2 IS
  BEGIN
    RETURN fn_validate_observation(
      p_market_id     => p_market_id,
      p_commodity_id  => p_commodity_id,
      p_price_type_id => p_price_type_id,
      p_obs_month     => p_obs_month,
      p_price_rwf     => p_price_rwf
    );
  END validate_observation;

  PROCEDURE record_price (
    p_market_id       IN     price_observation.market_id%TYPE,
    p_commodity_id    IN     price_observation.commodity_id%TYPE,
    p_price_type_id   IN     price_observation.price_type_id%TYPE,
    p_obs_month       IN     price_observation.obs_month%TYPE,
    p_price_rwf       IN     price_observation.price_rwf%TYPE,
    io_recorded_count IN OUT NOCOPY PLS_INTEGER,
    o_observation_id  OUT    price_observation.observation_id%TYPE,
    o_operation_mode  OUT    VARCHAR2
  ) IS
  BEGIN
    sp_record_price(
      p_market_id       => p_market_id,
      p_commodity_id    => p_commodity_id,
      p_price_type_id   => p_price_type_id,
      p_obs_month       => p_obs_month,
      p_price_rwf       => p_price_rwf,
      io_recorded_count => io_recorded_count,
      o_observation_id  => o_observation_id,
      o_operation_mode  => o_operation_mode
    );
  END record_price;

  PROCEDURE correct_observation (
    p_observation_id IN     price_observation.observation_id%TYPE,
    p_new_price_rwf  IN     price_observation.price_rwf%TYPE,
    io_previous_rwf  IN OUT NOCOPY price_observation.price_rwf%TYPE
  ) IS
  BEGIN
    sp_correct_observation(
      p_observation_id => p_observation_id,
      p_new_price_rwf  => p_new_price_rwf,
      io_previous_rwf  => io_previous_rwf
    );
  END correct_observation;

  PROCEDURE resolve_alert (
    p_alert_id     IN  price_alert.alert_id%TYPE,
    p_reviewed_by  IN  price_alert.reviewed_by%TYPE,
    p_action_taken IN  price_alert.action_taken%TYPE,
    p_new_status   IN  price_alert.status%TYPE,
    o_summary_msg  OUT VARCHAR2
  ) IS
  BEGIN
    sp_resolve_alert(
      p_alert_id     => p_alert_id,
      p_reviewed_by  => p_reviewed_by,
      p_action_taken => p_action_taken,
      p_new_status   => p_new_status,
      o_summary_msg  => o_summary_msg
    );
  END resolve_alert;

  PROCEDURE generate_alerts_bulk (
    p_target_month    IN     price_observation.obs_month%TYPE,
    p_batch_limit     IN     PLS_INTEGER DEFAULT 500,
    io_alerts_created IN OUT NOCOPY PLS_INTEGER,
    o_status_msg      OUT    VARCHAR2
  ) IS
  BEGIN
    sp_generate_alerts_bulk(
      p_target_month    => p_target_month,
      p_batch_limit     => p_batch_limit,
      io_alerts_created => io_alerts_created,
      o_status_msg      => o_status_msg
    );
  END generate_alerts_bulk;

END pkg_price_watch;
/
