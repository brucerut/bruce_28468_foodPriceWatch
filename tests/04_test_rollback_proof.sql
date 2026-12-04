-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : tests/04_test_rollback_proof.sql
-- Purpose    : Prove rollback behavior by capturing row counts before a test
--              insert/alert workflow, triggering an intentional error mid-way,
--              rolling back, and verifying row counts match the baseline.
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

VARIABLE v_obs_before   NUMBER
VARIABLE v_alert_before NUMBER
VARIABLE v_obs_after    NUMBER
VARIABLE v_alert_after  NUMBER

BEGIN
  SELECT COUNT(*) INTO :v_obs_before   FROM price_observation;
  SELECT COUNT(*) INTO :v_alert_before FROM price_alert;
END;
/

DECLARE
  v_market_id  market.market_id%TYPE;
  v_comm_id    commodity.commodity_id%TYPE;
  v_ptype_id   price_type.price_type_id%TYPE;
  v_counter    PLS_INTEGER := 0;
  v_obs_id     price_observation.observation_id%TYPE;
  v_mode       VARCHAR2(30);
BEGIN
  SELECT MIN(market_id)     INTO v_market_id FROM market;
  SELECT MIN(commodity_id)  INTO v_comm_id   FROM commodity;
  SELECT MIN(price_type_id) INTO v_ptype_id  FROM price_type;

  -- Step 1: Valid insert into transaction
  sp_record_price(
    p_market_id       => v_market_id,
    p_commodity_id    => v_comm_id,
    p_price_type_id   => v_ptype_id,
    p_obs_month       => DATE '2097-01-01',
    p_price_rwf       => 900,
    io_recorded_count => v_counter,
    o_observation_id  => v_obs_id,
    o_operation_mode  => v_mode
  );

  -- Step 2: Intentional invalid price triggers exception and full rollback
  sp_record_price(
    p_market_id       => v_market_id,
    p_commodity_id    => v_comm_id,
    p_price_type_id   => v_ptype_id,
    p_obs_month       => DATE '2097-02-01',
    p_price_rwf       => -10,
    io_recorded_count => v_counter,
    o_observation_id  => v_obs_id,
    o_operation_mode  => v_mode
  );
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Caught expected error: ' || SQLERRM);
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Executed ROLLBACK after error.');
END;
/

BEGIN
  SELECT COUNT(*) INTO :v_obs_after   FROM price_observation;
  SELECT COUNT(*) INTO :v_alert_after FROM price_alert;
END;
/

SELECT :v_obs_before   AS obs_before,
       :v_obs_after    AS obs_after,
       :v_alert_before AS alert_before,
       :v_alert_after  AS alert_after
FROM   dual;
