-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.1 (lab validation pending)
-- Script: 11_admin_validation.sql
-- Purpose: Review privileges, quotas, files, segment footprint and final object status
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
COLUMN GRANTED_ROLE FORMAT A30
COLUMN PRIVILEGE FORMAT A30
COLUMN TABLESPACE_NAME FORMAT A20
COLUMN FILE_NAME FORMAT A90
SELECT username,account_status,default_tablespace,temporary_tablespace,common FROM dba_users WHERE username='TOR';
SELECT privilege,admin_option FROM dba_sys_privs WHERE grantee='TOR' ORDER BY privilege;
SELECT granted_role,admin_option FROM dba_role_privs WHERE grantee='TOR' ORDER BY granted_role;
SELECT tablespace_name,ROUND(bytes/1048576,2) used_mb,ROUND(max_bytes/1048576,2) quota_mb FROM dba_ts_quotas WHERE username='TOR';
SELECT tablespace_name,file_name,ROUND(bytes/1048576,2) size_mb,autoextensible,ROUND(maxbytes/1048576,2) max_mb
FROM dba_data_files WHERE tablespace_name IN ('TOR','TOR_INDEX') ORDER BY tablespace_name;
SELECT tablespace_name,ROUND(SUM(bytes)/1048576,2) free_mb FROM dba_free_space
WHERE tablespace_name IN ('TOR','TOR_INDEX') GROUP BY tablespace_name;
SELECT tablespace_name,segment_type,ROUND(SUM(bytes)/1048576,2) allocated_mb FROM dba_segments
WHERE owner='TOR' GROUP BY tablespace_name,segment_type ORDER BY tablespace_name,segment_type;
SELECT owner,object_name,object_type,status FROM dba_objects WHERE owner='TOR' AND status<>'VALID';
SELECT owner,index_name,index_type,tablespace_name,status FROM dba_indexes
WHERE owner='TOR' AND index_type<>'LOB' AND (NVL(tablespace_name,'?')<>'TOR_INDEX' OR status<>'VALID');
SELECT owner,segment_name,segment_type,tablespace_name FROM dba_segments
WHERE owner='TOR' AND tablespace_name NOT IN ('TOR','TOR_INDEX');
