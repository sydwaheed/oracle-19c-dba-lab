-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 15_archive_interval.sql
-- Purpose: Report recorded local archived redo for an explicit measurement interval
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
COLUMN FIRST_ARCHIVE FORMAT A25
COLUMN LAST_ARCHIVE FORMAT A25
COLUMN INTERVAL_START FORMAT A25
COLUMN INTERVAL_END FORMAT A25
COLUMN THREAD# FORMAT 9990
COLUMN ARCHIVED_SEQUENCES FORMAT 999999999990
COLUMN LOGICAL_MB FORMAT 9999999990.00
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'SYS'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('CDB$ROOT') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
-- Use the database server local times captured by script 14.
-- This reports retained control-file history, deduplicated by incarnation/thread/sequence.
-- It performs no log switch, backup or deletion.
ACCEPT TOR_ARCH_FROM CHAR PROMPT 'Interval start (YYYY-MM-DD HH24:MI:SS): '
ACCEPT TOR_ARCH_TO CHAR PROMPT 'Interval end   (YYYY-MM-DD HH24:MI:SS): '
DECLARE
  l_from DATE:=TO_DATE('&TOR_ARCH_FROM','FXYYYY-MM-DD HH24:MI:SS');
  l_to DATE:=TO_DATE('&TOR_ARCH_TO','FXYYYY-MM-DD HH24:MI:SS');
BEGIN
  IF l_from>=l_to OR l_to>SYSDATE THEN
    RAISE_APPLICATION_ERROR(-20024,'Use a completed interval with start earlier than end.');
  END IF;
END;
/
SELECT '&TOR_ARCH_FROM' interval_start,'&TOR_ARCH_TO' interval_end FROM dual;
WITH archive_history AS (
  SELECT resetlogs_change#,thread#,sequence#,MIN(completion_time) completed_on,
         MAX(blocks*block_size) archive_bytes
  FROM v$archived_log
  WHERE resetlogs_change#=(SELECT resetlogs_change# FROM v$database)
    AND archived='YES' AND standby_dest='NO' AND dest_id>0 AND name IS NOT NULL
  GROUP BY resetlogs_change#,thread#,sequence#
)
SELECT thread#,COUNT(*) archived_sequences,ROUND(SUM(archive_bytes)/1048576,2) logical_mb,
       TO_CHAR(MIN(completed_on),'YYYY-MM-DD HH24:MI:SS') first_archive,
       TO_CHAR(MAX(completed_on),'YYYY-MM-DD HH24:MI:SS') last_archive
FROM archive_history
WHERE completed_on>=TO_DATE('&TOR_ARCH_FROM','FXYYYY-MM-DD HH24:MI:SS')
  AND completed_on<TO_DATE('&TOR_ARCH_TO','FXYYYY-MM-DD HH24:MI:SS')
GROUP BY thread# ORDER BY thread#;
UNDEFINE TOR_ARCH_FROM
UNDEFINE TOR_ARCH_TO
PROMPT The interval is start-inclusive and end-exclusive.
PROMPT Online redo not yet archived is excluded. Later completion appears in a later interval.
PROMPT Logical archived redo volume is not physical FRA usage or exclusively TOR-generated redo.
