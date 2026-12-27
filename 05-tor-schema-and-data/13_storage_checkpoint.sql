-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 13_storage_checkpoint.sql
-- Purpose: Measure PDB datafile and TOR segment allocation before and after loading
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
COLUMN SEGMENT_TYPE FORMAT A25
COLUMN SEGMENT_NAME FORMAT A42
COLUMN ALLOCATED_MB FORMAT 9999999990.00
COLUMN SEGMENT_COUNT FORMAT 999999999990
COLUMN CHECKPOINT_TIME FORMAT A25
COLUMN PDB_DATAFILE_GB FORMAT 999999990.000
COLUMN PDB_TEMPFILE_GB FORMAT 999999990.000
COLUMN LIMIT_MB FORMAT 9999999990.00
COLUMN FREE_EXTENT_MB FORMAT 9999999990.00
COLUMN NOT_FREE_MB FORMAT 9999999990.00
COLUMN TOR_SEGMENT_GB FORMAT 999999990.000
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'SYS'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
-- Run before provisioning, after table creation, after smoke/full loads and after indexes.
-- Spool each checkpoint to a different local log using SQL*Plus in the dedicated lab session.
SHOW CON_NAME
SELECT TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') checkpoint_time FROM dual;
PROMPT === PDB permanent and temporary file allocation ===
SELECT ROUND(NVL(SUM(bytes),0)/POWER(1024,3),3) pdb_datafile_gb FROM dba_data_files;
SELECT ROUND(NVL(SUM(bytes),0)/POWER(1024,3),3) pdb_tempfile_gb FROM dba_temp_files;
PROMPT === TOR datafiles and provisioned capacity ===
SELECT tablespace_name,file_name,ROUND(bytes/1048576,2) allocated_mb,
       autoextensible,ROUND(CASE WHEN autoextensible='YES' THEN maxbytes ELSE bytes END/1048576,2) limit_mb
FROM dba_data_files WHERE tablespace_name IN ('TOR','TOR_INDEX')
ORDER BY tablespace_name,file_id;
PROMPT === TOR tablespace allocated size and free extents ===
WITH files AS (
  SELECT tablespace_name,SUM(bytes) bytes
  FROM dba_data_files WHERE tablespace_name IN ('TOR','TOR_INDEX') GROUP BY tablespace_name
), free_extents AS (
  SELECT tablespace_name,SUM(bytes) bytes
  FROM dba_free_space WHERE tablespace_name IN ('TOR','TOR_INDEX') GROUP BY tablespace_name
)
SELECT f.tablespace_name,ROUND(f.bytes/1048576,2) allocated_mb,
       ROUND(NVL(e.bytes,0)/1048576,2) free_extent_mb,
       ROUND((f.bytes-NVL(e.bytes,0))/1048576,2) not_free_mb
FROM files f LEFT JOIN free_extents e ON e.tablespace_name=f.tablespace_name
ORDER BY f.tablespace_name;
PROMPT === TOR owner segment footprint (zero before any segment is created) ===
SELECT ROUND(NVL(SUM(bytes),0)/POWER(1024,3),3) tor_segment_gb FROM dba_segments WHERE owner='TOR';
SELECT tablespace_name,segment_type,COUNT(*) segment_count,ROUND(SUM(bytes)/1048576,2) allocated_mb
FROM dba_segments WHERE owner='TOR' GROUP BY tablespace_name,segment_type ORDER BY tablespace_name,segment_type;
PROMPT === Largest TOR segments ===
SELECT segment_name,segment_type,tablespace_name,ROUND(bytes/1048576,2) allocated_mb FROM
  (SELECT segment_name,segment_type,tablespace_name,bytes FROM dba_segments
   WHERE owner='TOR' ORDER BY bytes DESC,segment_name)
WHERE ROWNUM<=15;
PROMPT File allocation, free extents and segment allocation are distinct measures.
PROMPT Also record df -hT /u01 /oradata /fra at each OS checkpoint.
