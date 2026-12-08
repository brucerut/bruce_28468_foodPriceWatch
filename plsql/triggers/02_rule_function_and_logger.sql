-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/triggers/02_rule_function_and_logger.sql  (Phase VI - Tasks 2 and 4)
-- Purpose    : The mandatory rule: no INSERT, UPDATE or DELETE on weekdays
--              (Mon-Fri) or on a public holiday of the current/upcoming month.
--                pkg_rule_clock          - "today" for the rule; a test date can
--                                          be set (owner only) to test weekends
--                                          and holidays on a normal weekday
--                fn_rule_reason          - why a date is blocked (or ALLOWED)
--                fn_is_operation_allowed - ALLOWED / DENIED
--                sp_log_attempt          - writes every attempt to
--                                          OPERATION_AUDIT_LOG in an autonomous
--                                          transaction, then blocks if DENIED
-- Run as     : bruce_admin (via run_phase6.sql)
-- =============================================================================

-- ---------------------------------------------------------------------------
-- The rule's clock. Normally SYSDATE; tests set a fixed date for their own
-- session only. EXECUTE is never granted to anyone, so only the schema owner
-- can move the clock (clerks and analysts cannot bypass the rule with it).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_rule_clock AS
  PROCEDURE set_test_date (p_date IN DATE);
  PROCEDURE clear_test_date;
  FUNCTION  rule_date RETURN DATE;
END pkg_rule_clock;
/

CREATE OR REPLACE PACKAGE BODY pkg_rule_clock AS
  g_test_date DATE;   -- package state lives only in the current session

  PROCEDURE set_test_date (p_date IN DATE) IS
  BEGIN
    g_test_date := TRUNC(p_date);
  END set_test_date;

  PROCEDURE clear_test_date IS
  BEGIN
    g_test_date := NULL;
  END clear_test_date;

  FUNCTION rule_date RETURN DATE IS
  BEGIN
    RETURN NVL(g_test_date, SYSDATE);
  END rule_date;
END pkg_rule_clock;
/

-- ---------------------------------------------------------------------------
-- Which holidays belong to "the upcoming month": the month after the given
-- date, from ADD_MONTHS(TRUNC(d,'MM'),1) up to ADD_MONTHS(TRUNC(d,'MM'),2).
-- ADD_MONTHS handles month and year ends (for any day in December 2026 the
-- upcoming month is January 2027). The administrator loads those holidays
-- before the month starts; vw_upcoming_month_holidays shows them, and the
-- Phase VI tests check that the upcoming month is loaded.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_upcoming_month_holidays AS
SELECT holiday_date, holiday_name,
       TO_CHAR(holiday_date, 'Dy', 'NLS_DATE_LANGUAGE=ENGLISH') AS day_name
FROM   holidays
WHERE  holiday_date >= ADD_MONTHS(TRUNC(SYSDATE, 'MM'), 1)
AND    holiday_date <  ADD_MONTHS(TRUNC(SYSDATE, 'MM'), 2);

-- ---------------------------------------------------------------------------
-- Why a date is blocked: 'WEEKDAY', 'HOLIDAY: <name>' (the date is a loaded
-- public holiday), or 'ALLOWED' (a weekend day that is not a holiday).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_rule_reason (
  p_check_date IN DATE
) RETURN VARCHAR2 IS
  v_day     DATE := TRUNC(p_check_date);
  v_holiday holidays.holiday_name%TYPE;
BEGIN
  IF p_check_date IS NULL THEN
    RAISE_APPLICATION_ERROR(-20070, 'A date is required to check the weekday/holiday rule.');
  END IF;

  -- 'D' depends on NLS_TERRITORY; the day name with a fixed language does not.
  IF TO_CHAR(v_day, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') IN ('MON', 'TUE', 'WED', 'THU', 'FRI') THEN
    RETURN 'WEEKDAY';
  END IF;

  BEGIN
    SELECT holiday_name
    INTO   v_holiday
    FROM   holidays
    WHERE  holiday_date = v_day;   -- primary key lookup (pk_holidays)
    RETURN 'HOLIDAY: ' || v_holiday;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'ALLOWED';
  END;
END fn_rule_reason;
/

CREATE OR REPLACE FUNCTION fn_is_operation_allowed (
  p_check_date IN DATE DEFAULT NULL
) RETURN VARCHAR2 IS
BEGIN
  RETURN CASE fn_rule_reason(NVL(p_check_date, pkg_rule_clock.rule_date))
           WHEN 'ALLOWED' THEN 'ALLOWED'
           ELSE 'DENIED'
         END;
END fn_is_operation_allowed;
/

-- ---------------------------------------------------------------------------
-- Logs one attempt and blocks it if the rule says no.
-- AUTONOMOUS_TRANSACTION: the audit row is committed on its own, so it stays
-- even though RAISE_APPLICATION_ERROR rolls back the user's change.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_log_attempt (
  p_table_name IN operation_audit_log.table_name%TYPE,
  p_operation  IN operation_audit_log.operation%TYPE
) IS
  PRAGMA AUTONOMOUS_TRANSACTION;
  v_rule_date DATE := pkg_rule_clock.rule_date;
  v_reason    VARCHAR2(100) := fn_rule_reason(v_rule_date);
  v_result    operation_audit_log.result%TYPE;
  v_message   operation_audit_log.message%TYPE;
BEGIN
  IF v_reason = 'ALLOWED' THEN
    v_result  := 'ALLOWED';
    v_message := p_operation || ' on ' || p_table_name || ' allowed (weekend, not a holiday).';
  ELSE
    v_result  := 'DENIED';
    v_message := p_operation || ' on ' || p_table_name || ' denied for ' || USER || ' on '
                 || TO_CHAR(v_rule_date, 'fmDay DD Mon YYYY', 'NLS_DATE_LANGUAGE=ENGLISH') || ': '
                 || CASE WHEN v_reason = 'WEEKDAY'
                         THEN 'price data cannot be changed on weekdays (Monday-Friday).'
                         ELSE 'price data cannot be changed on a public holiday (' || SUBSTR(v_reason, 10) || ').'
                    END;
  END IF;

  INSERT INTO operation_audit_log (username, action_date, rule_date, table_name, operation, result, message)
  VALUES (USER, SYSTIMESTAMP, TRUNC(v_rule_date), p_table_name, p_operation, v_result, v_message);
  COMMIT;   -- ends the autonomous transaction only

  IF v_result = 'DENIED' THEN
    RAISE_APPLICATION_ERROR(-20100, v_message);
  END IF;
END sp_log_attempt;
/
