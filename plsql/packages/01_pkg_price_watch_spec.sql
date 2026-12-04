-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/packages/01_pkg_price_watch_spec.sql
-- Purpose    : Package specification for PKG_PRICE_WATCH grouping core lookup,
--              conversion, validation, price entry, correction, alert
--              resolution, and bulk alert generation subprograms.
-- =============================================================================
CREATE OR REPLACE PACKAGE pkg_price_watch AS
  c_default_threshold_pct CONSTANT price_threshold.max_increase_pct%TYPE := 25;

  FUNCTION get_threshold_pct (
    p_commodity_id IN commodity.commodity_id%TYPE
  ) RETURN price_threshold.max_increase_pct%TYPE;

  FUNCTION convert_to_usd (
    p_price_rwf IN price_observation.price_rwf%TYPE,
    p_obs_month IN price_observation.obs_month%TYPE
  ) RETURN NUMBER;

  FUNCTION calc_mom_pct_change (
    p_market_id     IN price_observation.market_id%TYPE,
    p_commodity_id  IN price_observation.commodity_id%TYPE,
    p_price_type_id IN price_observation.price_type_id%TYPE,
    p_obs_month     IN price_observation.obs_month%TYPE
  ) RETURN NUMBER;

  FUNCTION validate_observation (
    p_market_id     IN price_observation.market_id%TYPE,
    p_commodity_id  IN price_observation.commodity_id%TYPE,
    p_price_type_id IN price_observation.price_type_id%TYPE,
    p_obs_month     IN price_observation.obs_month%TYPE,
    p_price_rwf     IN price_observation.price_rwf%TYPE
  ) RETURN VARCHAR2;

  PROCEDURE record_price (
    p_market_id       IN     price_observation.market_id%TYPE,
    p_commodity_id    IN     price_observation.commodity_id%TYPE,
    p_price_type_id   IN     price_observation.price_type_id%TYPE,
    p_obs_month       IN     price_observation.obs_month%TYPE,
    p_price_rwf       IN     price_observation.price_rwf%TYPE,
    io_recorded_count IN OUT NOCOPY PLS_INTEGER,
    o_observation_id  OUT    price_observation.observation_id%TYPE,
    o_operation_mode  OUT    VARCHAR2
  );

  PROCEDURE correct_observation (
    p_observation_id IN     price_observation.observation_id%TYPE,
    p_new_price_rwf  IN     price_observation.price_rwf%TYPE,
    io_previous_rwf  IN OUT NOCOPY price_observation.price_rwf%TYPE
  );

  PROCEDURE resolve_alert (
    p_alert_id     IN  price_alert.alert_id%TYPE,
    p_reviewed_by  IN  price_alert.reviewed_by%TYPE,
    p_action_taken IN  price_alert.action_taken%TYPE,
    p_new_status   IN  price_alert.status%TYPE,
    o_summary_msg  OUT VARCHAR2
  );

  PROCEDURE generate_alerts_bulk (
    p_target_month    IN     price_observation.obs_month%TYPE,
    p_batch_limit     IN     PLS_INTEGER DEFAULT 500,
    io_alerts_created IN OUT NOCOPY PLS_INTEGER,
    o_status_msg      OUT    VARCHAR2
  );
END pkg_price_watch;
/
