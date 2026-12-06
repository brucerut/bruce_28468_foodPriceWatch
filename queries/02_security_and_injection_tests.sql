-- ============================================================================
-- Phase VI: Trigger Enforcement, Audit Verification & SQL Injection Defense
-- ============================================================================
SET SERVEROUTPUT ON
SHOW USER
SHOW CON_NAME

-- 1. Verify DML guard trigger blocks update and writes autonomous audit record
BEGIN
    UPDATE price_observation
    SET    price_rwf = price_rwf + 10
    WHERE  ROWNUM = 1;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Blocked as expected: ' || SQLERRM);
END;
/

SELECT audit_id, username, action_date, table_name, operation, result, message
FROM   operation_audit_log
ORDER  BY audit_id DESC
FETCH  FIRST 10 ROWS ONLY;

-- 2. SQL Injection Defense: Bind Variables vs. Dynamic String Concatenation
DECLARE
    v_payload    VARCHAR2(100) := ''' OR ''1''=''1';
    v_safe_count NUMBER := 0;
    v_vuln_count NUMBER := 0;
    v_safe_sql   VARCHAR2(4000) := 'SELECT COUNT(*) FROM price_observation WHERE entered_by = :b_user';
    v_vuln_sql   VARCHAR2(4000) := 'SELECT COUNT(*) FROM price_observation WHERE entered_by = ''' || v_payload || '''';
BEGIN
    EXECUTE IMMEDIATE v_safe_sql INTO v_safe_count USING v_payload;
    DBMS_OUTPUT.PUT_LINE('Safe bind-variable count: ' || v_safe_count);

    EXECUTE IMMEDIATE v_vuln_sql INTO v_vuln_count;
    DBMS_OUTPUT.PUT_LINE('Vulnerable concatenated query count: ' || v_vuln_count);
END;
/
