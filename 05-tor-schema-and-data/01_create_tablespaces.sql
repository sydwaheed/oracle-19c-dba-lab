-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 01_create_tablespaces.sql
-- Purpose: Create dedicated OMF data and index tablespaces with bounded autoextend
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
COLUMN TABLESPACE_NAME FORMAT A20
COLUMN FILE_NAME FORMAT A105
COLUMN AUTOEXTENSIBLE FORMAT A14
COLUMN SIZE_MB FORMAT 9999999990.00
COLUMN MAX_MB FORMAT 9999999990.00
COLUMN FREE_MB FORMAT 9999999990.00
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'SYS'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
-- Review OS free space and the PDB OMF destination before accepting.
ACCEPT TOR_STORAGE_CONFIRM CHAR PROMPT 'After checking capacity, type CREATE_TOR_STORAGE: '
DECLARE
  l_count NUMBER;
  l_dest VARCHAR2(4000);
  l_mode VARCHAR2(20);
BEGIN
  IF '&TOR_STORAGE_CONFIRM' <> 'CREATE_TOR_STORAGE' THEN
    RAISE_APPLICATION_ERROR(-20002,'Storage creation not confirmed.');
  END IF;
  SELECT COUNT(*) INTO l_count FROM dba_tablespaces WHERE tablespace_name IN ('TOR','TOR_INDEX');
  IF l_count > 0 THEN RAISE_APPLICATION_ERROR(-20003,'TOR tablespace already exists. Inspect before continuing.'); END IF;
  SELECT COUNT(*) INTO l_count FROM dba_users WHERE username='TOR';
  IF l_count > 0 THEN RAISE_APPLICATION_ERROR(-20004,'TOR user already exists. Inspect before continuing.'); END IF;
  SELECT value INTO l_dest FROM v$parameter WHERE name='db_create_file_dest';
  IF l_dest IS NULL OR (l_dest <> '/oradata' AND l_dest NOT LIKE '/oradata/%') THEN
    RAISE_APPLICATION_ERROR(-20005,'Unexpected OMF destination. Verify /oradata.');
  END IF;
  SELECT open_mode INTO l_mode FROM v$pdbs WHERE con_id=TO_NUMBER(SYS_CONTEXT('USERENV','CON_ID'));
  IF l_mode <> 'READ WRITE' THEN RAISE_APPLICATION_ERROR(-20006,'PDB is not READ WRITE.'); END IF;
  IF &TOR_DATA_INIT_MB > &TOR_DATA_MAX_MB OR &TOR_INDEX_INIT_MB > &TOR_INDEX_MAX_MB
     OR &TOR_DATA_QUOTA_MB > &TOR_DATA_MAX_MB OR &TOR_INDEX_QUOTA_MB > &TOR_INDEX_MAX_MB THEN
    RAISE_APPLICATION_ERROR(-20007,'Review storage limits in 00_config.sql.');
  END IF;
END;
/
UNDEFINE TOR_STORAGE_CONFIRM
CREATE TABLESPACE TOR DATAFILE SIZE &TOR_DATA_INIT_MB.M
  AUTOEXTEND ON NEXT &TOR_DATA_NEXT_MB.M MAXSIZE &TOR_DATA_MAX_MB.M
  LOGGING EXTENT MANAGEMENT LOCAL SEGMENT SPACE MANAGEMENT AUTO;
CREATE TABLESPACE TOR_INDEX DATAFILE SIZE &TOR_INDEX_INIT_MB.M
  AUTOEXTEND ON NEXT &TOR_INDEX_NEXT_MB.M MAXSIZE &TOR_INDEX_MAX_MB.M
  LOGGING EXTENT MANAGEMENT LOCAL SEGMENT SPACE MANAGEMENT AUTO;
SELECT tablespace_name,file_name,ROUND(bytes/1048576) size_mb,autoextensible,
       ROUND(maxbytes/1048576) max_mb FROM dba_data_files
WHERE tablespace_name IN ('TOR','TOR_INDEX') ORDER BY tablespace_name;
