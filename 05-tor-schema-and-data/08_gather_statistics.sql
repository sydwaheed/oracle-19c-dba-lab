-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.1 (lab validation pending)
-- Script: 08_gather_statistics.sql
-- Purpose: Gather schema and index optimizer statistics after the baseline load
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
-- Conservative degree of parallelism for this four-vCPU VM.
BEGIN
  DBMS_STATS.GATHER_SCHEMA_STATS(ownname=>'TOR',estimate_percent=>DBMS_STATS.AUTO_SAMPLE_SIZE,
    method_opt=>'FOR ALL COLUMNS SIZE AUTO',degree=>1,cascade=>TRUE,options=>'GATHER');
END;
/
COLUMN TABLE_NAME FORMAT A35
SELECT table_name,num_rows,blocks,last_analyzed FROM user_tables ORDER BY table_name;
