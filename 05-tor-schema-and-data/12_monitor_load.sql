-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.1 (lab validation pending)
-- Script: 12_monitor_load.sql
-- Purpose: Read-only monitoring of load sessions, allocated space and current session redo
-- Execute as: SYS in LABPDB1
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
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'SYS'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
-- Run from a separate SYS session while the TOR loader is running.
COLUMN MODULE FORMAT A24
COLUMN ACTION FORMAT A32
COLUMN EVENT FORMAT A40
SELECT sid,serial#,status,module,action,event,seconds_in_wait FROM v$session WHERE username='TOR' ORDER BY sid;
SELECT s.sid,s.serial#,ROUND(st.value/1048576,2) session_redo_mb
FROM v$session s JOIN v$sesstat st ON st.sid=s.sid JOIN v$statname n ON n.statistic#=st.statistic#
WHERE s.username='TOR' AND n.name='redo size';
SELECT tablespace_name,segment_type,ROUND(SUM(bytes)/1048576,2) allocated_mb
FROM dba_segments WHERE owner='TOR' GROUP BY tablespace_name,segment_type ORDER BY tablespace_name,segment_type;
SELECT tablespace_name,ROUND(SUM(bytes)/1048576,2) free_mb FROM dba_free_space
WHERE tablespace_name IN ('TOR','TOR_INDEX') GROUP BY tablespace_name;
PROMPT Redo is cumulative for the session. Review CDB FRA using 00_prechecks.sql separately.
