-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : tests/01_test_functions.sql
-- Purpose    : Test standalone functions (fn_get_threshold_pct, fn_price_usd,
--              fn_pct_change, fn_validate_observation) across normal, edge,
--              and invalid inputs.
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200 PAGESIZE 100

COLUMN pdb FORMAT A28
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb, USER AS username FROM dual;

DECLARE
  v_comm_id      commodity.commodity_id%TYPE;
  v_market_id    market.market_id%TYPE;
  v_ptype_id     price_type.price_type_id%TYPE;
  v_obs_month    price_observation.obs_month%TYPE;
  v_price_rwf    price_observation.price_rwf%TYPE;
  v_thresh       price_threshold.max_increase_pct%TYPE;
  v_usd          NUMBER;
  v_pct          NUMBER;
  v_val_status   VARCHAR2(30);
BEGIN
  SELECT MIN(commodity_id) INTO v_comm_id FROM commodity;
  SELECT MIN(market_id)    INTO v_market_id FROM market;
  SELECT MIN(price_type_id) INTO v_ptype_id FROM price_type;

  SELECT MIN(obs_month), MIN(price_rwf)
  INTO   v_obs_month, v_price_rwf
  FROM   price_observation
  WHERE  market_id     = v_market_id
    AND  commodity_id  = v_comm_id
    AND  price_type_id = v_ptype_id;

  -- 1. Normal: fn_get_threshold_pct
  v_thresh := fn_get_threshold_pct(v_comm_id);
  DBMS_OUTPUT.PUT_LINE('PASS fn_get_threshold_pct (normal): ' || v_thresh);

  -- 2. Normal: fn_price_usd
  v_usd := fn_price_usd(NVL(v_price_rwf, 1000), NVL(v_obs_month, DATE '2024-01-01'));
  DBMS_OUTPUT.PUT_LINE('PASS fn_price_usd (normal): ' || v_usd);

  -- 3. Edge: fn_price_usd with 0 RWF
  v_usd := fn_price_usd(0, NVL(v_obs_month, DATE '2024-01-01'));
  DBMS_OUTPUT.PUT_LINE('PASS fn_price_usd (0 RWF edge): ' || v_usd);

  -- 4. Normal / Edge: fn_pct_change (returns % or NULL if earliest month)
  IF v_obs_month IS NOT NULL THEN
    v_pct := fn_pct_change(v_market_id, v_comm_id, v_ptype_id, v_obs_month);
    DBMS_OUTPUT.PUT_LINE('PASS fn_pct_change: ' || NVL(TO_CHAR(v_pct), 'NULL (no prior month)'));
  END IF;

  -- 5. Normal: fn_validate_observation
  v_val_status := fn_validate_observation(
    v_market_id, v_comm_id, v_ptype_id, DATE '2099-01-01', 1500
  );
  DBMS_OUTPUT.PUT_LINE('PASS fn_validate_observation (normal): ' || v_val_status);

  -- 6. Invalid input: negative price
  BEGIN
    v_val_status := fn_validate_observation(
      v_market_id, v_comm_id, v_ptype_id, DATE '2099-01-01', -500
    );
    DBMS_OUTPUT.PUT_LINE('FAIL: negative price should have raised an error.');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('PASS invalid negative price caught: ' || SQLCODE || ' - ' || SQLERRM);
  END;

  -- 7. Invalid input: unknown commodity_id
  BEGIN
    v_thresh := fn_get_threshold_pct(-999999);
    DBMS_OUTPUT.PUT_LINE('FAIL: unknown commodity should have raised an error.');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('PASS invalid commodity caught: ' || SQLCODE || ' - ' || SQLERRM);
  END;
END;
/
