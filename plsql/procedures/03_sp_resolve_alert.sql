-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/procedures/03_sp_resolve_alert.sql
-- Purpose    : Record review and field action on a PRICE_ALERT row, updating
--              status ('OPEN', 'REVIEWED', or 'CLOSED') and returning a
--              summary message via OUT parameter.
-- =============================================================================
CREATE OR REPLACE PROCEDURE sp_resolve_alert (
  p_alert_id     IN  price_alert.alert_id%TYPE,
  p_reviewed_by  IN  price_alert.reviewed_by%TYPE,
  p_action_taken IN  price_alert.action_taken%TYPE,
  p_new_status   IN  price_alert.status%TYPE,
  o_summary_msg  OUT VARCHAR2
) IS
  v_curr_status  price_alert.status%TYPE;
  e_null_input   EXCEPTION;
  e_bad_status   EXCEPTION;
BEGIN
  IF p_alert_id IS NULL OR p_new_status IS NULL THEN
    RAISE e_null_input;
  END IF;

  IF p_new_status NOT IN ('OPEN', 'REVIEWED', 'CLOSED') THEN
    RAISE e_bad_status;
  END IF;

  IF p_new_status = 'CLOSED' AND TRIM(p_action_taken) IS NULL THEN
    RAISE e_null_input;
  END IF;

  SAVEPOINT sp_before_resolve_alert;

  SELECT status
  INTO   v_curr_status
  FROM   price_alert
  WHERE  alert_id = p_alert_id
  FOR    UPDATE;

  UPDATE price_alert
  SET    reviewed_by  = NVL(TRIM(p_reviewed_by), USER),
         notified_at  = NVL(notified_at, SYSTIMESTAMP),
         action_taken = NVL(TRIM(p_action_taken), action_taken),
         status       = p_new_status,
         closed_at    = CASE
                          WHEN p_new_status = 'CLOSED' THEN NVL(closed_at, SYSTIMESTAMP)
                          ELSE NULL
                        END
  WHERE  alert_id = p_alert_id;

  o_summary_msg := 'Alert ' || p_alert_id || ' transitioned from ' ||
                   v_curr_status || ' to ' || p_new_status || '.';
EXCEPTION
  WHEN e_null_input THEN
    RAISE_APPLICATION_ERROR(-20040, 'Alert ID and target status are required (and action_taken is required when closing an alert).');
  WHEN e_bad_status THEN
    RAISE_APPLICATION_ERROR(-20041, 'Invalid status "' || p_new_status || '". Allowed values: OPEN, REVIEWED, CLOSED.');
  WHEN NO_DATA_FOUND THEN
    ROLLBACK TO sp_before_resolve_alert;
    RAISE_APPLICATION_ERROR(-20042, 'Alert ID ' || p_alert_id || ' was not found.');
  WHEN OTHERS THEN
    ROLLBACK TO sp_before_resolve_alert;
    RAISE_APPLICATION_ERROR(-20099, 'Failed to resolve alert: ' || SUBSTR(SQLERRM, 1, 200));
END sp_resolve_alert;
/
