-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.1 (lab validation pending)
-- Script: run_all.sql
-- Purpose: Optional owner-only post-load driver for a fresh, fully loaded baseline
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
-- This deliberately excludes provisioning, bulk loading, and the optional demo.
-- Use only once, after all five data stages and capacity checks are complete.
ACCEPT TOR_BUILD_CONFIRM CHAR PROMPT 'Type BUILD_TOR_REPORTS to create post-load objects: '
BEGIN
  IF '&TOR_BUILD_CONFIRM' <> 'BUILD_TOR_REPORTS' THEN RAISE_APPLICATION_ERROR(-20023,'Build not confirmed.'); END IF;
END;
/
UNDEFINE TOR_BUILD_CONFIRM
@@05_create_indexes.sql
@@06_create_views_and_mv.sql
@@07_create_plsql_objects.sql
@@08_gather_statistics.sql
@@09_validate_schema.sql
