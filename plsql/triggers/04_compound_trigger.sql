-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/triggers/04_compound_trigger.sql  (Phase VI - Task 3)
-- Purpose    : Compound trigger on PRICE_OBSERVATION (157,793 rows):
--                BEFORE STATEMENT - check the weekday/holiday rule ONCE per
--                                   statement, log the attempt, block if denied
--                AFTER EACH ROW   - remember each changed row's old/new values
--                                   in a collection (no SQL per row)
--                AFTER STATEMENT  - write the remembered changes to AUDIT_LOG
--                                   with one FORALL (the Phase 0 trg_price_audit)
-- Why compound: the three timing points share the collection. With simple
--   triggers only, a row trigger would have to check the rule and insert an
--   audit row for every row (157,793 times for a full update), a statement
--   trigger cannot see :OLD/:NEW, and a row trigger that reads
--   PRICE_OBSERVATION itself fails with ORA-04091 (mutating table).
-- Run as     : bruce_admin (via run_phase6.sql)
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_price_observation_compound
FOR INSERT OR UPDATE OR DELETE ON price_observation
COMPOUND TRIGGER

  c_flush_at CONSTANT PLS_INTEGER := 1000;   -- write history in batches of 1000

  TYPE t_record_ids IS TABLE OF audit_log.record_id%TYPE  INDEX BY PLS_INTEGER;
  TYPE t_actions    IS TABLE OF audit_log.action%TYPE     INDEX BY PLS_INTEGER;
  TYPE t_values     IS TABLE OF audit_log.old_values%TYPE INDEX BY PLS_INTEGER;

  v_record_ids t_record_ids;
  v_actions    t_actions;
  v_old        t_values;
  v_new        t_values;

  FUNCTION describe (p_market NUMBER, p_commodity NUMBER, p_type NUMBER,
                     p_month DATE, p_price NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN 'market=' || p_market || '; commodity=' || p_commodity || '; type=' || p_type
           || '; month=' || TO_CHAR(p_month, 'YYYY-MM') || '; price_rwf=' || p_price;
  END describe;

  PROCEDURE flush IS
  BEGIN
    IF v_record_ids.COUNT > 0 THEN
      FORALL i IN 1 .. v_record_ids.COUNT
        INSERT INTO audit_log (table_name, record_id, action, old_values, new_values)
        VALUES ('PRICE_OBSERVATION', v_record_ids(i), v_actions(i), v_old(i), v_new(i));
      v_record_ids.DELETE; v_actions.DELETE; v_old.DELETE; v_new.DELETE;
    END IF;
  END flush;

  BEFORE STATEMENT IS
  BEGIN
    sp_log_attempt('PRICE_OBSERVATION', CASE WHEN INSERTING THEN 'INSERT'
                                             WHEN UPDATING  THEN 'UPDATE'
                                             ELSE 'DELETE' END);
  END BEFORE STATEMENT;

  AFTER EACH ROW IS
    i PLS_INTEGER := v_record_ids.COUNT + 1;
  BEGIN
    v_record_ids(i) := TO_CHAR(NVL(:NEW.observation_id, :OLD.observation_id));
    v_actions(i)    := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_old(i)        := CASE WHEN NOT INSERTING THEN
                         describe(:OLD.market_id, :OLD.commodity_id, :OLD.price_type_id, :OLD.obs_month, :OLD.price_rwf) END;
    v_new(i)        := CASE WHEN NOT DELETING THEN
                         describe(:NEW.market_id, :NEW.commodity_id, :NEW.price_type_id, :NEW.obs_month, :NEW.price_rwf) END;
    IF v_record_ids.COUNT >= c_flush_at THEN
      flush;
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    flush;
  END AFTER STATEMENT;

END trg_price_observation_compound;
/
