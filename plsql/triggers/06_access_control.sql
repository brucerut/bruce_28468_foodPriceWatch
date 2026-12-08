-- =============================================================================
-- Name       : Bruce RUTAGENGWA
-- Student ID : 28468
-- Group      : Wednesday Grp C
-- Project    : Rwanda Food Price Watch
-- Script     : plsql/triggers/06_access_control.sql  (Phase VI - Task 6, access control)
-- Purpose    : Least privilege, following the Phase I actors:
--                PW_CLERK_ROLE   (Data Entry Officer)   - may only CALL
--                                  sp_record_price and read lookup data
--                PW_ANALYST_ROLE (Food Security Analyst) - may read prices,
--                                  alerts and reports, and resolve alerts or
--                                  correct prices through procedures
--              Nobody but the owner (bruce_admin) has INSERT/UPDATE/DELETE on
--              any table, or EXECUTE on pkg_rule_clock. The procedures run with
--              the owner's rights, so the triggers and the rule still apply to
--              every call, and the audit log records the caller's own name.
-- Run as     : bruce_admin (via run_phase6.sql). The two test users' password
--              is asked for at run time (&&user_pw); it is never stored here.
-- =============================================================================

-- Re-runnable
BEGIN
  FOR u IN (SELECT username FROM all_users WHERE username IN ('PW_CLERK', 'PW_ANALYST')) LOOP
    EXECUTE IMMEDIATE 'DROP USER ' || u.username || ' CASCADE';
  END LOOP;
  FOR r IN (SELECT role FROM dba_roles WHERE role IN ('PW_CLERK_ROLE', 'PW_ANALYST_ROLE')) LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || r.role;
  END LOOP;
END;
/

CREATE ROLE pw_clerk_role;
GRANT CREATE SESSION           TO pw_clerk_role;
GRANT EXECUTE ON sp_record_price TO pw_clerk_role;
GRANT SELECT ON market           TO pw_clerk_role;
GRANT SELECT ON commodity        TO pw_clerk_role;
GRANT SELECT ON price_type       TO pw_clerk_role;
GRANT SELECT ON vw_retail_price_entry TO pw_clerk_role;

CREATE ROLE pw_analyst_role;
GRANT CREATE SESSION                    TO pw_analyst_role;
GRANT SELECT ON vw_price_report         TO pw_analyst_role;
GRANT SELECT ON vw_monthly_commodity_summary TO pw_analyst_role;
GRANT SELECT ON price_observation       TO pw_analyst_role;
GRANT SELECT ON price_alert             TO pw_analyst_role;
GRANT EXECUTE ON sp_resolve_alert       TO pw_analyst_role;
GRANT EXECUTE ON sp_correct_observation TO pw_analyst_role;
GRANT EXECUTE ON fn_search_market_prices TO pw_analyst_role;

CREATE USER pw_clerk   IDENTIFIED BY "&&user_pw" DEFAULT TABLESPACE pricewatch_data QUOTA 0 ON pricewatch_data;
CREATE USER pw_analyst IDENTIFIED BY "&&user_pw" DEFAULT TABLESPACE pricewatch_data QUOTA 0 ON pricewatch_data;
GRANT pw_clerk_role   TO pw_clerk;
GRANT pw_analyst_role TO pw_analyst;

-- Who can do what (privileges granted by bruce_admin)
COLUMN grantee    FORMAT A16
COLUMN privilege  FORMAT A10
COLUMN table_name FORMAT A30
SELECT grantee, privilege, table_name
FROM   user_tab_privs_made
WHERE  grantee IN ('PW_CLERK_ROLE', 'PW_ANALYST_ROLE')
ORDER  BY grantee, privilege, table_name;
