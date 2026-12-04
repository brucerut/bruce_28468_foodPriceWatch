-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/analytics/01_q1_mom_spikes_lag.sql
-- Purpose    : Compare each observation's price_rwf to the prior month's
--              price using LAG() to detect month-over-month spikes.
-- Business Question: Which market-commodity observations experienced sudden
--              month-over-month price jumps above their threshold?
-- Business Decision: Prioritize field verification and supply interventions in
--              markets/commodities with sharp month-over-month jumps.
-- =============================================================================
WITH priced_obs AS (
  SELECT po.observation_id,
         po.obs_month,
         p.province_name,
         d.district_name,
         m.market_name,
         c.commodity_name,
         u.unit_name,
         pt.price_type_name,
         po.price_rwf,
         LAG(po.price_rwf) OVER (
           PARTITION BY po.market_id, po.commodity_id, po.price_type_id
           ORDER BY po.obs_month
         ) AS prev_month_price_rwf,
         LAG(po.obs_month) OVER (
           PARTITION BY po.market_id, po.commodity_id, po.price_type_id
           ORDER BY po.obs_month
         ) AS prev_obs_month,
         fn_get_threshold_pct(po.commodity_id) AS threshold_pct
  FROM   price_observation po
  JOIN   market m        ON m.market_id = po.market_id
  LEFT   JOIN district d ON d.district_id = m.district_id
  LEFT   JOIN province p ON p.province_id = d.province_id
  JOIN   commodity c     ON c.commodity_id = po.commodity_id
  JOIN   unit u          ON u.unit_id = c.unit_id
  JOIN   price_type pt   ON pt.price_type_id = po.price_type_id
)
SELECT obs_month,
       prev_obs_month,
       province_name,
       district_name,
       market_name,
       commodity_name,
       unit_name,
       price_type_name,
       prev_month_price_rwf,
       price_rwf,
       ROUND(((price_rwf - prev_month_price_rwf) / NULLIF(prev_month_price_rwf, 0)) * 100, 2) AS mom_pct_change,
       threshold_pct,
       fn_price_usd(price_rwf, obs_month) AS price_usd
FROM   priced_obs
WHERE  prev_month_price_rwf IS NOT NULL
  AND  prev_month_price_rwf > 0
  AND  ((price_rwf - prev_month_price_rwf) / prev_month_price_rwf) * 100 > threshold_pct
ORDER  BY obs_month DESC, mom_pct_change DESC;
