-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 02_create_tor_schema.sql
-- Purpose: Create a local TOR account with dedicated default tablespace and finite quotas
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
COLUMN USERNAME FORMAT A20
COLUMN ACCOUNT_STATUS FORMAT A20
COLUMN DEFAULT_TABLESPACE FORMAT A20
COLUMN TEMPORARY_TABLESPACE FORMAT A21
COLUMN COMMON FORMAT A6
COLUMN TABLESPACE_NAME FORMAT A20
COLUMN QUOTA_MB FORMAT 9999999990.00
COLUMN PRIVILEGE FORMAT A35
COLUMN GRANTED_ROLE FORMAT A30
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'SYS'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
DECLARE
  l_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_count FROM dba_tablespaces WHERE tablespace_name IN ('TOR','TOR_INDEX') AND status='ONLINE';
  IF l_count <> 2 THEN RAISE_APPLICATION_ERROR(-20008,'Both TOR tablespaces must be online.'); END IF;
  SELECT COUNT(*) INTO l_count FROM dba_users WHERE username='TOR';
  IF l_count > 0 THEN RAISE_APPLICATION_ERROR(-20009,'TOR exists. Do not recreate.'); END IF;
END;
/
-- Do not spool, echo, share or paste your password into GitHub.
-- Use a strong local lab password without double quotes, ampersands or whitespace.
SPOOL OFF
ACCEPT TOR_PASSWORD CHAR PROMPT 'Enter the new TOR lab password: ' HIDE
CREATE USER TOR IDENTIFIED BY "&TOR_PASSWORD"
  DEFAULT TABLESPACE TOR TEMPORARY TABLESPACE TEMP
  QUOTA &TOR_DATA_QUOTA_MB.M ON TOR QUOTA &TOR_INDEX_QUOTA_MB.M ON TOR_INDEX;
UNDEFINE TOR_PASSWORD
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE MATERIALIZED VIEW,
      CREATE SEQUENCE, CREATE PROCEDURE, CREATE TRIGGER TO TOR;
SELECT username,account_status,default_tablespace,temporary_tablespace,common FROM dba_users WHERE username='TOR';
SELECT tablespace_name,ROUND(max_bytes/1048576) quota_mb FROM dba_ts_quotas WHERE username='TOR' ORDER BY tablespace_name;
SELECT privilege FROM dba_sys_privs WHERE grantee='TOR' ORDER BY privilege;
SELECT granted_role FROM dba_role_privs WHERE grantee='TOR' ORDER BY granted_role;
