-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/procedures/04_sp_generate_alerts_bulk.sql
-- Purpose    : Scan target-month price observations against commodity spike
--              thresholds using an explicit cursor, BULK COLLECT (LIMIT),
--              and FORALL to insert new PRICE_ALERT rows.
-- =============================================================================
CREATE OR REPLACE PROCEDURE sp_generate_alerts_bulk (
  p_target_month    IN     price_observation.obs_month%TYPE,
  p_batch_limit     IN     PLS_INTEGER DEFAULT 500,
  io_alerts_created IN OUT NOCOPY PLS_INTEGER,
  o_status_msg      OUT    VARCHAR2
) IS
  -- LAG only needs rows up to the target month, and the threshold lookup only
  -- needs the target month's rows (a few thousand), not all 157,793 rows.
  CURSOR c_spikes IS
    WITH ordered_obs AS (
      SELECT po.observation_id,
             po.commodity_id,
             po.obs_month,
             po.price_rwf,
             LAG(po.price_rwf) OVER (
               PARTITION BY po.market_id, po.commodity_id, po.price_type_id
               ORDER BY po.obs_month
             ) AS prev_price
      FROM   price_observation po
      WHERE  po.obs_month <= TRUNC(p_target_month, 'MM')
    ),
    target_obs AS (
      SELECT o.observation_id,
             o.price_rwf,
             o.prev_price,
             fn_get_threshold_pct(o.commodity_id) AS threshold_pct
      FROM   ordered_obs o
      WHERE  o.obs_month = TRUNC(p_target_month, 'MM')
        AND  o.prev_price > 0
    )
    SELECT observation_id,
           prev_price,
           ROUND(((price_rwf - prev_price) / prev_price) * 100, 2) AS pct_change,
           threshold_pct
    FROM   target_obs t
    WHERE  ((price_rwf - prev_price) / prev_price) * 100 > threshold_pct
      AND  NOT EXISTS (
             SELECT 1
             FROM   price_alert pa
             WHERE  pa.observation_id = t.observation_id
           );

  TYPE t_obs_id_tab IS TABLE OF price_alert.observation_id%TYPE;
  TYPE t_prev_p_tab IS TABLE OF price_alert.previous_price_rwf%TYPE;
  TYPE t_pct_tab    IS TABLE OF price_alert.pct_change%TYPE;
  TYPE t_thresh_tab IS TABLE OF price_alert.threshold_pct%TYPE;

  v_obs_ids   t_obs_id_tab;
  v_prev_p    t_prev_p_tab;
  v_pcts      t_pct_tab;
  v_threshs   t_thresh_tab;
  v_limit     PLS_INTEGER := GREATEST(NVL(p_batch_limit, 500), 1);
  e_bad_month EXCEPTION;
BEGIN
  -- Savepoint first: every handler below rolls back to it (no ORA-01086).
  SAVEPOINT sp_before_bulk_alerts;

  IF p_target_month IS NULL THEN
    RAISE e_bad_month;
  END IF;

  io_alerts_created := NVL(io_alerts_created, 0);

  OPEN c_spikes;
  LOOP
    FETCH c_spikes
    BULK COLLECT INTO v_obs_ids, v_prev_p, v_pcts, v_threshs
    LIMIT v_limit;

    EXIT WHEN v_obs_ids.COUNT = 0;

    FORALL i IN 1 .. v_obs_ids.COUNT
      INSERT INTO price_alert (
        observation_id,
        previous_price_rwf,
        pct_change,
        threshold_pct,
        status
      ) VALUES (
        v_obs_ids(i),
        v_prev_p(i),
        v_pcts(i),
        v_threshs(i),
        'OPEN'
      );

    io_alerts_created := io_alerts_created + SQL%ROWCOUNT;
  END LOOP;
  CLOSE c_spikes;

  o_status_msg := 'Spike scan complete for ' || TO_CHAR(TRUNC(p_target_month, 'MM'), 'YYYY-MM') ||
                  '; total alerts created in run: ' || io_alerts_created;
EXCEPTION
  WHEN e_bad_month THEN
    ROLLBACK TO sp_before_bulk_alerts;
    IF c_spikes%ISOPEN THEN CLOSE c_spikes; END IF;
    RAISE_APPLICATION_ERROR(-20050, 'Target month cannot be NULL when generating alerts.');
  WHEN ZERO_DIVIDE THEN
    ROLLBACK TO sp_before_bulk_alerts;
    IF c_spikes%ISOPEN THEN CLOSE c_spikes; END IF;
    RAISE_APPLICATION_ERROR(-20051, 'Division by zero encountered while computing percentage spike.');
  WHEN OTHERS THEN
    ROLLBACK TO sp_before_bulk_alerts;
    IF c_spikes%ISOPEN THEN CLOSE c_spikes; END IF;
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      RAISE;   -- keep business-rule messages (e.g. the Phase VI weekday rule)
    END IF;
    RAISE_APPLICATION_ERROR(-20099, 'Failed to generate bulk alerts: ' || SUBSTR(SQLERRM, 1, 200));
END sp_generate_alerts_bulk;
/
