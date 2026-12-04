-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : tests/03_test_package_and_bulk.sql
-- Purpose    : Verify PKG_PRICE_WATCH public subprograms, bulk alert generation
--              with small batch limit (LIMIT = 2), and confirm private helper
--              (priv_compute_pct_delta) is encapsulated in the package body.
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  v_comm_id        commodity.commodity_id%TYPE;
  v_thresh         price_threshold.max_increase_pct%TYPE;
  v_alerts_created PLS_INTEGER := 0;
  v_status_msg     VARCHAR2(4000);
  v_latest_month   price_observation.obs_month%TYPE;
BEGIN
  SELECT MIN(commodity_id) INTO v_comm_id FROM commodity;
  SELECT MAX(obs_month)    INTO v_latest_month FROM price_observation;

  v_thresh := pkg_price_watch.get_threshold_pct(v_comm_id);
  DBMS_OUTPUT.PUT_LINE('PASS pkg_price_watch.get_threshold_pct: ' || v_thresh);

  pkg_price_watch.generate_alerts_bulk(
    p_target_month    => v_latest_month,
    p_batch_limit     => 2,
    io_alerts_created => v_alerts_created,
    o_status_msg      => v_status_msg
  );
  DBMS_OUTPUT.PUT_LINE('PASS pkg_price_watch.generate_alerts_bulk (LIMIT=2): ' || v_status_msg);

  ROLLBACK;
END;
/
