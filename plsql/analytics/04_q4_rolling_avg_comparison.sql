-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/analytics/04_q4_rolling_avg_comparison.sql
-- Purpose    : Compare current observation price against a 3-month rolling
--              average (AVG() OVER) and prior month price (LAG()) to separate
--              sustained price shifts from one-off noise.
-- Business Question: Is a commodity's current price elevated relative to its
--              recent 3-month moving average as well as the previous month?
-- Business Decision: Distinguish temporary monthly bounce-backs from sustained
--              price trends before adjusting market guidance or alerts.
-- =============================================================================
SELECT po.obs_month,
       d.district_name,
       m.market_name,
       c.commodity_name,
       pt.price_type_name,
       po.price_rwf,
       LAG(po.price_rwf) OVER (
         PARTITION BY po.market_id, po.commodity_id, po.price_type_id
         ORDER BY po.obs_month
       ) AS prev_month_rwf,
       ROUND(
         AVG(po.price_rwf) OVER (
           PARTITION BY po.market_id, po.commodity_id, po.price_type_id
           ORDER BY po.obs_month
           ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
         ),
         2
       ) AS rolling_3m_avg_rwf,
       ROUND(
         po.price_rwf - AVG(po.price_rwf) OVER (
           PARTITION BY po.market_id, po.commodity_id, po.price_type_id
           ORDER BY po.obs_month
           ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
         ),
         2
       ) AS diff_vs_3m_avg_rwf
FROM   price_observation po
JOIN   market m      ON m.market_id = po.market_id
LEFT   JOIN district d ON d.district_id = m.district_id
JOIN   commodity c   ON c.commodity_id = po.commodity_id
JOIN   price_type pt ON pt.price_type_id = po.price_type_id
ORDER  BY po.obs_month DESC, diff_vs_3m_avg_rwf DESC;
