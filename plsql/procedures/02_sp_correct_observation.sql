-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/procedures/02_sp_correct_observation.sql
-- Purpose    : Correct an erroneous PRICE_OBSERVATION price (e.g., false-alarm
--              spike), returning the previous price via an IN OUT parameter
--              with SAVEPOINT and exception handling.
-- =============================================================================
CREATE OR REPLACE PROCEDURE sp_correct_observation (
  p_observation_id IN     price_observation.observation_id%TYPE,
  p_new_price_rwf  IN     price_observation.price_rwf%TYPE,
  io_previous_rwf  IN OUT NOCOPY price_observation.price_rwf%TYPE
) IS
  v_current_rwf   price_observation.price_rwf%TYPE;
  e_null_input    EXCEPTION;
  e_invalid_price EXCEPTION;
BEGIN
  IF p_observation_id IS NULL OR p_new_price_rwf IS NULL THEN
    RAISE e_null_input;
  END IF;

  IF p_new_price_rwf <= 0 THEN
    RAISE e_invalid_price;
  END IF;

  SAVEPOINT sp_before_correct_obs;

  SELECT price_rwf
  INTO   v_current_rwf
  FROM   price_observation
  WHERE  observation_id = p_observation_id
  FOR    UPDATE;

  io_previous_rwf := v_current_rwf;

  UPDATE price_observation
  SET    price_rwf  = p_new_price_rwf,
         entered_by = USER,
         entered_at = SYSTIMESTAMP
  WHERE  observation_id = p_observation_id;
EXCEPTION
  WHEN e_null_input THEN
    RAISE_APPLICATION_ERROR(-20030, 'Observation ID and new price (RWF) are required for price correction.');
  WHEN e_invalid_price THEN
    RAISE_APPLICATION_ERROR(-20031, 'Corrected price (RWF) must be strictly greater than 0.');
  WHEN NO_DATA_FOUND THEN
    ROLLBACK TO sp_before_correct_obs;
    RAISE_APPLICATION_ERROR(-20032, 'Observation ID ' || p_observation_id || ' was not found.');
  WHEN TOO_MANY_ROWS THEN
    ROLLBACK TO sp_before_correct_obs;
    RAISE_APPLICATION_ERROR(-20033, 'Multiple rows matched observation ID ' || p_observation_id || '.');
  WHEN OTHERS THEN
    ROLLBACK TO sp_before_correct_obs;
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      RAISE;   -- keep business-rule messages (e.g. the Phase VI weekday rule)
    END IF;
    RAISE_APPLICATION_ERROR(-20099, 'Failed to correct observation: ' || SUBSTR(SQLERRM, 1, 200));
END sp_correct_observation;
/
