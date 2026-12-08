-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/procedures/01_sp_record_price.sql
-- Purpose    : Validate and insert or update a monthly price observation in
--              PRICE_OBSERVATION using IN, OUT, and IN OUT parameters,
--              SAVEPOINT recovery, and exception handling.
-- =============================================================================
CREATE OR REPLACE PROCEDURE sp_record_price (
  p_market_id         IN     price_observation.market_id%TYPE,
  p_commodity_id      IN     price_observation.commodity_id%TYPE,
  p_price_type_id     IN     price_observation.price_type_id%TYPE,
  p_obs_month         IN     price_observation.obs_month%TYPE,
  p_price_rwf         IN     price_observation.price_rwf%TYPE,
  io_recorded_count   IN OUT NOCOPY PLS_INTEGER,
  o_observation_id    OUT    price_observation.observation_id%TYPE,
  o_operation_mode    OUT    VARCHAR2
) IS
  v_norm_month    price_observation.obs_month%TYPE;
  v_valid_status  VARCHAR2(20);
  v_existing_id   price_observation.observation_id%TYPE;
  e_null_counter  EXCEPTION;
BEGIN
  -- Savepoint first, so every error handler below can roll back to it
  -- (ROLLBACK TO an unset savepoint raises ORA-01086 and hides the message).
  SAVEPOINT sp_before_record_price;

  IF io_recorded_count IS NULL THEN
    RAISE e_null_counter;
  END IF;

  v_valid_status := fn_validate_observation(
    p_market_id     => p_market_id,
    p_commodity_id  => p_commodity_id,
    p_price_type_id => p_price_type_id,
    p_obs_month     => p_obs_month,
    p_price_rwf     => p_price_rwf
  );

  IF v_valid_status <> 'VALID' THEN
    RAISE_APPLICATION_ERROR(-20020, 'Observation validation failed.');
  END IF;

  v_norm_month := TRUNC(p_obs_month, 'MM');

  BEGIN
    SELECT observation_id
    INTO   v_existing_id
    FROM   price_observation
    WHERE  market_id     = p_market_id
      AND  commodity_id  = p_commodity_id
      AND  price_type_id = p_price_type_id
      AND  obs_month     = v_norm_month;

    UPDATE price_observation
    SET    price_rwf  = p_price_rwf,
           entered_by = USER,
           entered_at = SYSTIMESTAMP
    WHERE  observation_id = v_existing_id;

    o_observation_id := v_existing_id;
    o_operation_mode := 'UPDATED';
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      INSERT INTO price_observation (
        market_id,
        commodity_id,
        price_type_id,
        obs_month,
        price_rwf,
        entered_by,
        entered_at
      ) VALUES (
        p_market_id,
        p_commodity_id,
        p_price_type_id,
        v_norm_month,
        p_price_rwf,
        USER,
        SYSTIMESTAMP
      )
      RETURNING observation_id INTO o_observation_id;

      o_operation_mode := 'INSERTED';
  END;

  io_recorded_count := io_recorded_count + 1;
EXCEPTION
  WHEN e_null_counter THEN
    RAISE_APPLICATION_ERROR(-20021, 'Running recorded counter (io_recorded_count) cannot be NULL.');
  WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK TO sp_before_record_price;
    RAISE_APPLICATION_ERROR(-20022, 'Duplicate observation detected for market, commodity, price type, and month.');
  WHEN VALUE_ERROR THEN
    ROLLBACK TO sp_before_record_price;
    RAISE_APPLICATION_ERROR(-20023, 'Numeric or data type error while recording price.');
  WHEN OTHERS THEN
    ROLLBACK TO sp_before_record_price;
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      RAISE;
    END IF;
    RAISE_APPLICATION_ERROR(-20099, 'Failed to record price: ' || SUBSTR(SQLERRM, 1, 200));
END sp_record_price;
/
