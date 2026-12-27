-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 14_redo_fra_checkpoint.sql
-- Purpose: Capture instance redo counters, online logs and recovery area usage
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
COLUMN CHECKPOINT_TIME FORMAT A25
COLUMN STARTUP_TIME FORMAT A25
COLUMN NAME FORMAT A42
COLUMN DBID FORMAT 9999999990
COLUMN CURRENT_SCN FORMAT 999999999999999999999
COLUMN LOG_MODE FORMAT A12
COLUMN INSTANCE_NAME FORMAT A16
COLUMN INSTANCE_NUMBER FORMAT 9990
COLUMN CON_ID FORMAT 9990
COLUMN VALUE FORMAT 999999999999999999999
COLUMN THREAD# FORMAT 9990
COLUMN GROUP# FORMAT 9990
COLUMN SEQUENCE# FORMAT 999999999990
COLUMN SIZE_MB FORMAT 9999999990.00
COLUMN STATUS FORMAT A12
COLUMN ARCHIVED FORMAT A8
COLUMN LIMIT_GB FORMAT 999999990.000
COLUMN USED_GB FORMAT 999999990.000
COLUMN CURRENT_UNUSED_GB FORMAT 999999990.000
COLUMN RECLAIMABLE_GB FORMAT 999999990.000
COLUMN NUMBER_OF_FILES FORMAT 999999999990
COLUMN FILE_TYPE FORMAT A25
COLUMN PERCENT_SPACE_USED FORMAT 990.00
COLUMN PERCENT_SPACE_RECLAIMABLE FORMAT 990.00
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'SYS'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('CDB$ROOT') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
-- Capture a before/after pair without restarting the instance or changing its log mode.
-- The instance redo counter includes all database activity, not only TOR.
SHOW CON_NAME
SELECT TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') checkpoint_time,dbid,name,current_scn,log_mode FROM v$database;
SELECT instance_name,instance_number,TO_CHAR(startup_time,'YYYY-MM-DD HH24:MI:SS') startup_time FROM v$instance;
PROMPT === Cumulative instance statistics in bytes or counts ===
SELECT con_id,name,value FROM v$sysstat
WHERE name IN ('redo size','redo entries','redo writes') ORDER BY con_id,name;
PROMPT === Online redo log state ===
SELECT thread#,group#,sequence#,ROUND(bytes/1048576,2) size_mb,status,archived
FROM v$log ORDER BY thread#,group#;
PROMPT === Recovery area capacity and current usage ===
SELECT name,ROUND(space_limit/POWER(1024,3),3) limit_gb,
       ROUND(space_used/POWER(1024,3),3) used_gb,
       ROUND((space_limit-space_used)/POWER(1024,3),3) current_unused_gb,
       ROUND(space_reclaimable/POWER(1024,3),3) reclaimable_gb,number_of_files
FROM v$recovery_file_dest;
SELECT file_type,percent_space_used,percent_space_reclaimable,number_of_files
FROM v$recovery_area_usage ORDER BY file_type;
PROMPT Compare matching redo size counters with the same DBID, instance, startup time and CON_ID.
PROMPT Redo generated (MiB) = (after value - before value) / 1048576.
PROMPT FRA usage is not equivalent to archive generation and can include non-archive files.
