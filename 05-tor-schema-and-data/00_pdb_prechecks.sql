-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 00_pdb_prechecks.sql
-- Purpose: Review PDB storage, users, privileges and existing TOR objects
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
COLUMN FILE_NAME FORMAT A105
COLUMN AUTOEXTENSIBLE FORMAT A14
COLUMN SIZE_MB FORMAT 9999999990.00
COLUMN MAX_MB FORMAT 9999999990.00
COLUMN FREE_MB FORMAT 9999999990.00
COLUMN NAME FORMAT A32
COLUMN VALUE FORMAT A70
COLUMN OPEN_MODE FORMAT A15
COLUMN STATUS FORMAT A12
COLUMN CONTENTS FORMAT A12
COLUMN EXTENT_MANAGEMENT FORMAT A17
COLUMN SEGMENT_SPACE_MANAGEMENT FORMAT A24
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'SYS'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
SHOW CON_NAME
SELECT name,open_mode FROM v$pdbs;
SELECT name,value FROM v$parameter WHERE name='db_create_file_dest';
SELECT tablespace_name, status, contents, extent_management, segment_space_management FROM dba_tablespaces ORDER BY tablespace_name;
SELECT tablespace_name, file_name, ROUND(bytes/1048576) size_mb, autoextensible, ROUND(maxbytes/1048576) max_mb FROM dba_data_files ORDER BY tablespace_name,file_name;
SELECT username, account_status, default_tablespace, temporary_tablespace, common FROM dba_users WHERE username='TOR';
SELECT tablespace_name, ROUND(SUM(bytes)/1048576,2) free_mb FROM dba_free_space GROUP BY tablespace_name ORDER BY tablespace_name;
