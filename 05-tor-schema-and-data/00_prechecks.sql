-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 00_prechecks.sql
-- Purpose: Read-only CDB, patch, PDB and recovery area checkpoint
-- Execute as: SYS in CDB$ROOT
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

-- SQL*Plus output formats for this activity.
COLUMN NAME FORMAT A32
COLUMN OPEN_MODE FORMAT A15
COLUMN DATABASE_ROLE FORMAT A17
COLUMN LOG_MODE FORMAT A12
COLUMN FORCE_LOGGING FORMAT A13
COLUMN INSTANCE_NAME FORMAT A16
COLUMN VERSION_FULL FORMAT A22
COLUMN STATUS FORMAT A12
COLUMN RESTRICTED FORMAT A10
COLUMN VALUE FORMAT A70
COLUMN LIMIT_GB FORMAT 999999990.000
COLUMN USED_GB FORMAT 999999990.000
COLUMN RECLAIMABLE_GB FORMAT 999999990.000
COLUMN NUMBER_OF_FILES FORMAT 999999999990
COLUMN FILE_TYPE FORMAT A25
COLUMN PERCENT_SPACE_USED FORMAT 990.00
COLUMN PERCENT_SPACE_RECLAIMABLE FORMAT 990.00
COLUMN CON_ID FORMAT 9990
COLUMN PATCH_ID FORMAT 9999999990
COLUMN ACTION FORMAT A10
COLUMN ACTION_TIME FORMAT A27
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'SYS'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('CDB$ROOT') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
SHOW CON_NAME
SELECT name, open_mode, database_role, log_mode, force_logging FROM v$database;
SELECT instance_name, version_full, status FROM v$instance;
SELECT name, open_mode, restricted FROM v$pdbs ORDER BY con_id;
SELECT name,value FROM v$parameter WHERE name IN ('db_create_file_dest','db_recovery_file_dest','db_recovery_file_dest_size','undo_tablespace') ORDER BY name;
SELECT name, ROUND(space_limit/POWER(1024,3),2) limit_gb,
       ROUND(space_used/POWER(1024,3),2) used_gb,
       ROUND(space_reclaimable/POWER(1024,3),2) reclaimable_gb,
       number_of_files FROM v$recovery_file_dest;
SELECT file_type, percent_space_used, percent_space_reclaimable, number_of_files FROM v$recovery_area_usage;
SELECT con_id, patch_id, action, status, TO_CHAR(action_time,'YYYY-MM-DD HH24:MI:SS.FF6') action_time FROM cdb_registry_sqlpatch ORDER BY con_id, action_time;
