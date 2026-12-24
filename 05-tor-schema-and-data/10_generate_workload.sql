-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.1 (lab validation pending)
-- Script: 10_generate_workload.sql
-- Purpose: Demonstrate bounded DML, trigger-generated audit events and MV refresh
-- Execute as: TOR in LABPDB1
-- Repository: https://github.com/sydwaheed/oracle-19c-dba-lab
-- ============================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 220
SET PAGESIZE 100
SET SQLBLANKLINES ON
WHENEVER OSERROR EXIT FAILURE ROLLBACK
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
@@00_config.sql
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'TOR'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
-- The DML is intentionally bounded. Repeated runs add audit events and update further NEW orders.
ACCEPT TOR_DEMO_CONFIRM CHAR PROMPT 'Type RUN_TOR_DEMO to execute the optional DML demonstration: '
BEGIN
  IF '&TOR_DEMO_CONFIRM' <> 'RUN_TOR_DEMO' THEN RAISE_APPLICATION_ERROR(-20022,'Demo not confirmed.'); END IF;
  tor_workload_pkg.run_demo(p_update_rows=>100,p_insert_rows=>10);
  COMMIT;
END;
/
UNDEFINE TOR_DEMO_CONFIRM
-- Refresh after committing the business transaction. If this fails, only refresh needs retrying.
EXEC tor_refresh_reports
COMMIT;
SELECT event_type,COUNT(*) row_count FROM tor_audit_log GROUP BY event_type ORDER BY event_type;
SELECT tor_customer_total(1) customer_1_total FROM dual;
SELECT mview_name,staleness,last_refresh_date FROM user_mviews ORDER BY mview_name;
