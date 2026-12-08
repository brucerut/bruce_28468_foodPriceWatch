-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/procedures/03_sp_resolve_alert.sql
-- Purpose    : Move a PRICE_ALERT through the Phase I life cycle and record the
--              analyst's review and the district's action, returning a summary
--              message via an OUT parameter.
--              OPEN -> CONFIRMED (genuine spike, district notified)
--              OPEN -> FALSE_ALARM (data error, price to be corrected)
--              CONFIRMED / FALSE_ALARM -> CLOSED (action recorded)
--              The allowed values match the table's CHECK ck_price_alert_status.
-- =============================================================================
CREATE OR REPLACE PROCEDURE sp_resolve_alert (
  p_alert_id     IN  price_alert.alert_id%TYPE,
  p_reviewed_by  IN  price_alert.reviewed_by%TYPE,
  p_action_taken IN  price_alert.action_taken%TYPE,
  p_new_status   IN  price_alert.status%TYPE,
  o_summary_msg  OUT VARCHAR2
) IS
  v_curr_status      price_alert.status%TYPE;
  v_new_status       price_alert.status%TYPE := UPPER(TRIM(p_new_status));
  e_null_input       EXCEPTION;
  e_bad_status       EXCEPTION;
  e_bad_transition   EXCEPTION;
BEGIN
  -- Savepoint first: every handler below rolls back to it (no ORA-01086).
  SAVEPOINT sp_before_resolve_alert;

  IF p_alert_id IS NULL OR v_new_status IS NULL THEN
    RAISE e_null_input;
  END IF;

  IF v_new_status NOT IN ('CONFIRMED', 'FALSE_ALARM', 'CLOSED') THEN
    RAISE e_bad_status;
  END IF;

  IF v_new_status = 'CLOSED' AND TRIM(p_action_taken) IS NULL THEN
    RAISE e_null_input;
  END IF;

  SELECT status
  INTO   v_curr_status
  FROM   price_alert
  WHERE  alert_id = p_alert_id
  FOR    UPDATE;

  -- Only the transitions of the Phase I process are allowed.
  IF NOT (   (v_curr_status = 'OPEN' AND v_new_status IN ('CONFIRMED', 'FALSE_ALARM'))
          OR (v_curr_status IN ('CONFIRMED', 'FALSE_ALARM') AND v_new_status = 'CLOSED')) THEN
    RAISE e_bad_transition;
  END IF;

  UPDATE price_alert
  SET    reviewed_by  = NVL(TRIM(p_reviewed_by), USER),
         notified_at  = CASE WHEN v_new_status = 'CONFIRMED' THEN SYSTIMESTAMP ELSE notified_at END,
         action_taken = NVL(TRIM(p_action_taken), action_taken),
         status       = v_new_status,
         closed_at    = CASE WHEN v_new_status = 'CLOSED' THEN SYSTIMESTAMP ELSE closed_at END
  WHERE  alert_id = p_alert_id;

  o_summary_msg := 'Alert ' || p_alert_id || ' moved from ' ||
                   v_curr_status || ' to ' || v_new_status || '.';
EXCEPTION
  WHEN e_null_input THEN
    ROLLBACK TO sp_before_resolve_alert;
    RAISE_APPLICATION_ERROR(-20040, 'Alert ID and new status are required (and action_taken is required when closing an alert).');
  WHEN e_bad_status THEN
    ROLLBACK TO sp_before_resolve_alert;
    RAISE_APPLICATION_ERROR(-20041, 'Invalid status "' || p_new_status || '". Allowed: CONFIRMED, FALSE_ALARM, CLOSED.');
  WHEN e_bad_transition THEN
    ROLLBACK TO sp_before_resolve_alert;
    RAISE_APPLICATION_ERROR(-20043, 'Alert ' || p_alert_id || ' cannot move from ' || v_curr_status ||
                                    ' to ' || v_new_status || '. Allowed: OPEN -> CONFIRMED/FALSE_ALARM -> CLOSED.');
  WHEN NO_DATA_FOUND THEN
    ROLLBACK TO sp_before_resolve_alert;
    RAISE_APPLICATION_ERROR(-20042, 'Alert ID ' || p_alert_id || ' was not found.');
  WHEN OTHERS THEN
    ROLLBACK TO sp_before_resolve_alert;
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      RAISE;   -- keep business-rule messages (e.g. the Phase VI weekday rule)
    END IF;
    RAISE_APPLICATION_ERROR(-20099, 'Failed to resolve alert: ' || SUBSTR(SQLERRM, 1, 200));
END sp_resolve_alert;
/
