-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/analytics/03_q3_cumulative_alerts_sum.sql
-- Purpose    : Compute cumulative alert counts and average spike percentage by
--              district over time using SUM() OVER and AVG() OVER.
-- Business Question: How are price-spike alerts accumulating over time in each
--              district?
-- Business Decision: Identify districts with compounding multi-month alert
--              streaks for targeted agricultural officer follow-up.
-- =============================================================================
WITH monthly_district_alerts AS (
  SELECT TRUNC(po.obs_month, 'MM') AS obs_month,
         d.district_id,
         d.district_name,
         COUNT(pa.alert_id) AS alerts_in_month,
         ROUND(AVG(pa.pct_change), 2) AS avg_spike_pct
  FROM   price_alert pa
  JOIN   price_observation po ON po.observation_id = pa.observation_id
  JOIN   market m             ON m.market_id = po.market_id
  LEFT   JOIN district d      ON d.district_id = m.district_id
  GROUP  BY TRUNC(po.obs_month, 'MM'), d.district_id, d.district_name
)
SELECT obs_month,
       district_name,
       alerts_in_month,
       SUM(alerts_in_month) OVER (
         PARTITION BY district_id
         ORDER BY obs_month
         ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS cumulative_alerts,
       avg_spike_pct
FROM   monthly_district_alerts
ORDER  BY obs_month DESC, cumulative_alerts DESC, district_name;
