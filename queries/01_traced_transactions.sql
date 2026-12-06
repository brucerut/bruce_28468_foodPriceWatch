-- ============================================================================
-- Phase VI: SQL Trace & TKPROF Workload Comparison (XEPDB1)
-- ============================================================================

-- Transaction 1: Analytic rolling 3-month average query
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'tx1_analytic_obs';
ALTER SESSION SET SQL_TRACE = TRUE;

SELECT market_id,
       commodity_id,
       obs_month,
       price_rwf,
       AVG(price_rwf) OVER (
           PARTITION BY market_id, commodity_id
           ORDER BY obs_month
           ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
       ) AS rolling_3m_avg
FROM   price_observation
WHERE  ROWNUM <= 500;

ALTER SESSION SET SQL_TRACE = FALSE;

-- Transaction 2: PL/SQL business-rule evaluation + aggregate count
ALTER SESSION SET TRACEFILE_IDENTIFIER = 'tx2_plsql_agg';
ALTER SESSION SET SQL_TRACE = TRUE;

DECLARE
    v_status VARCHAR2(20);
    v_total  NUMBER := 0;
BEGIN
    v_status := fn_is_operation_allowed(DATE '2026-12-05');
    SELECT COUNT(*) INTO v_total FROM price_observation;
    DBMS_OUTPUT.PUT_LINE('Status=' || v_status || ', Total=' || v_total);
END;
/

ALTER SESSION SET SQL_TRACE = FALSE;
