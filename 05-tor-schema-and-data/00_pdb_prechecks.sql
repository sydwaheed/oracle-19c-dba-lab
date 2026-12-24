-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.1 (lab validation pending)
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
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'SYS'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
SHOW CON_NAME
COLUMN TABLESPACE_NAME FORMAT A20
COLUMN FILE_NAME FORMAT A95
COLUMN USERNAME FORMAT A20
COLUMN VALUE FORMAT A80
SELECT name,open_mode FROM v$pdbs;
SELECT name,value FROM v$parameter WHERE name='db_create_file_dest';
SELECT tablespace_name, status, contents, extent_management, segment_space_management FROM dba_tablespaces ORDER BY tablespace_name;
SELECT tablespace_name, file_name, ROUND(bytes/1048576) size_mb, autoextensible, ROUND(maxbytes/1048576) max_mb FROM dba_data_files ORDER BY tablespace_name,file_name;
SELECT username, account_status, default_tablespace, temporary_tablespace, common FROM dba_users WHERE username='TOR';
SELECT tablespace_name, ROUND(SUM(bytes)/1048576,2) free_mb FROM dba_free_space GROUP BY tablespace_name ORDER BY tablespace_name;
