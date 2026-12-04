-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : tests/02_test_procedures.sql
-- Purpose    : Test sp_record_price, sp_correct_observation, sp_resolve_alert,
--              and sp_generate_alerts_bulk across normal, edge, and invalid
--              inputs, then ROLLBACK so test rows stay out of production data.
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  v_market_id      market.market_id%TYPE;
  v_comm_id        commodity.commodity_id%TYPE;
  v_ptype_id       price_type.price_type_id%TYPE;
  v_test_month     price_observation.obs_month%TYPE := DATE '2098-06-01';
  v_counter        PLS_INTEGER := 0;
  v_obs_id         price_observation.observation_id%TYPE;
  v_mode           VARCHAR2(30);
  v_prev_rwf       price_observation.price_rwf%TYPE;
  v_alerts_created PLS_INTEGER := 0;
  v_status_msg     VARCHAR2(4000);
  v_alert_id       price_alert.alert_id%TYPE;
BEGIN
  SELECT MIN(market_id)    INTO v_market_id FROM market;
  SELECT MIN(commodity_id) INTO v_comm_id   FROM commodity;
  SELECT MIN(price_type_id) INTO v_ptype_id FROM price_type;

  -- 1. Normal: insert via sp_record_price (IN, OUT, IN OUT)
  sp_record_price(
    p_market_id       => v_market_id,
    p_commodity_id    => v_comm_id,
    p_price_type_id   => v_ptype_id,
    p_obs_month       => v_test_month,
    p_price_rwf       => 1000,
    io_recorded_count => v_counter,
    o_observation_id  => v_obs_id,
    o_operation_mode  => v_mode
  );
  DBMS_OUTPUT.PUT_LINE('PASS sp_record_price insert: id=' || v_obs_id ||
                       ', mode=' || v_mode || ', count=' || v_counter);

  -- 2. Edge: update same grain via sp_record_price to simulate a spike
  sp_record_price(
    p_market_id       => v_market_id,
    p_commodity_id    => v_comm_id,
    p_price_type_id   => v_ptype_id,
    p_obs_month       => DATE '2098-05-01',
    p_price_rwf       => 500,
    io_recorded_count => v_counter,
    o_observation_id  => v_obs_id,
    o_operation_mode  => v_mode
  );
  -- Re-record June 2098 at 1200 (140% jump over 500)
  sp_record_price(
    p_market_id       => v_market_id,
    p_commodity_id    => v_comm_id,
    p_price_type_id   => v_ptype_id,
    p_obs_month       => v_test_month,
    p_price_rwf       => 1200,
    io_recorded_count => v_counter,
    o_observation_id  => v_obs_id,
    o_operation_mode  => v_mode
  );
  DBMS_OUTPUT.PUT_LINE('PASS sp_record_price update: id=' || v_obs_id ||
                       ', mode=' || v_mode || ', count=' || v_counter);

  -- 3. Normal: sp_correct_observation (IN, IN OUT)
  sp_correct_observation(
    p_observation_id => v_obs_id,
    p_new_price_rwf  => 1100,
    io_previous_rwf  => v_prev_rwf
  );
  DBMS_OUTPUT.PUT_LINE('PASS sp_correct_observation: prev=' || v_prev_rwf || ', new=1100');

  -- 4. Normal: sp_generate_alerts_bulk (explicit cursor + BULK COLLECT + FORALL)
  sp_generate_alerts_bulk(
    p_target_month    => v_test_month,
    p_batch_limit     => 100,
    io_alerts_created => v_alerts_created,
    o_status_msg      => v_status_msg
  );
  DBMS_OUTPUT.PUT_LINE('PASS sp_generate_alerts_bulk: ' || v_status_msg);

  -- 5. Normal: sp_resolve_alert if an alert was created
  BEGIN
    SELECT alert_id
    INTO   v_alert_id
    FROM   price_alert
    WHERE  observation_id = v_obs_id
      AND  ROWNUM = 1;

    sp_resolve_alert(
      p_alert_id     => v_alert_id,
      p_reviewed_by  => 'DISTRICT_AG_OFFICER',
      p_action_taken => 'Verified seasonal supply constraint with cooperative.',
      p_new_status   => 'CLOSED',
      o_summary_msg  => v_status_msg
    );
    DBMS_OUTPUT.PUT_LINE('PASS sp_resolve_alert: ' || v_status_msg);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('INFO: no alert generated for test observation.');
  END;

  -- 6. Invalid input: zero price
  BEGIN
    sp_record_price(
      p_market_id       => v_market_id,
      p_commodity_id    => v_comm_id,
      p_price_type_id   => v_ptype_id,
      p_obs_month       => DATE '2098-07-01',
      p_price_rwf       => 0,
      io_recorded_count => v_counter,
      o_observation_id  => v_obs_id,
      o_operation_mode  => v_mode
    );
    DBMS_OUTPUT.PUT_LINE('FAIL: zero price should have failed.');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('PASS invalid zero price caught: ' || SQLCODE || ' - ' || SQLERRM);
  END;

  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Test transaction rolled back cleanly.');
END;
/
