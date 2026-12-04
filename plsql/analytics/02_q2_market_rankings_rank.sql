-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/analytics/02_q2_market_rankings_rank.sql
-- Purpose    : Rank markets by price_rwf within each province and month for a
--              given commodity and price type using DENSE_RANK() and RANK().
-- Business Question: Within each province and month, which markets have the
--              highest prices for a commodity?
-- Business Decision: Direct cooperative linkages and food distribution toward
--              the highest-priced markets within each province.
-- =============================================================================
SELECT po.obs_month,
       p.province_name,
       d.district_name,
       m.market_name,
       c.commodity_name,
       pt.price_type_name,
       po.price_rwf,
       DENSE_RANK() OVER (
         PARTITION BY p.province_id, po.obs_month, po.commodity_id, po.price_type_id
         ORDER BY po.price_rwf DESC
       ) AS high_price_dense_rank,
       RANK() OVER (
         PARTITION BY p.province_id, po.obs_month, po.commodity_id, po.price_type_id
         ORDER BY po.price_rwf DESC
       ) AS high_price_rank
FROM   price_observation po
JOIN   market m        ON m.market_id = po.market_id
JOIN   district d      ON d.district_id = m.district_id
JOIN   province p      ON p.province_id = d.province_id
JOIN   commodity c     ON c.commodity_id = po.commodity_id
JOIN   price_type pt   ON pt.price_type_id = po.price_type_id
ORDER  BY po.obs_month DESC, p.province_name, high_price_dense_rank, m.market_name;
