-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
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

-- SQL*Plus output formats for this activity.
COLUMN SID FORMAT 9999990
COLUMN SERIAL# FORMAT 9999990
COLUMN STATUS FORMAT A12
COLUMN MODULE FORMAT A24
COLUMN ACTION FORMAT A32
COLUMN EVENT FORMAT A42
COLUMN SECONDS_IN_WAIT FORMAT 999999999990
COLUMN SESSION_REDO_MB FORMAT 9999999990.00
COLUMN TABLESPACE_NAME FORMAT A20
COLUMN SEGMENT_TYPE FORMAT A25
COLUMN ALLOCATED_MB FORMAT 9999999990.00
COLUMN FREE_MB FORMAT 9999999990.00
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'SYS'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
-- Run from a separate SYS session while the TOR loader is running.
SELECT sid,serial#,status,module,action,event,seconds_in_wait FROM v$session WHERE username='TOR' ORDER BY sid;
SELECT s.sid,s.serial#,ROUND(st.value/1048576,2) session_redo_mb
FROM v$session s JOIN v$sesstat st ON st.sid=s.sid JOIN v$statname n ON n.statistic#=st.statistic#
WHERE s.username='TOR' AND n.name='redo size';
SELECT tablespace_name,segment_type,ROUND(SUM(bytes)/1048576,2) allocated_mb
FROM dba_segments WHERE owner='TOR' GROUP BY tablespace_name,segment_type ORDER BY tablespace_name,segment_type;
SELECT tablespace_name,ROUND(SUM(bytes)/1048576,2) free_mb FROM dba_free_space
WHERE tablespace_name IN ('TOR','TOR_INDEX') GROUP BY tablespace_name;
PROMPT Redo is cumulative for the session. Review CDB FRA using 00_prechecks.sql separately.
