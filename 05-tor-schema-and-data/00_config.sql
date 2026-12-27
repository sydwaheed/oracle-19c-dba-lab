-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 00_config.sql
-- Purpose: Define lab identifiers and adjustable storage limits
-- Execute as: SQL*Plus, included by the other scripts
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
SET DEFINE ON
-- Reset inherited display attributes before each activity.
CLEAR COLUMNS
SET NUMWIDTH 20
SET TAB OFF
SET WRAP ON
SET TRIMSPOOL ON
DEFINE TOR_CDB = LABCDB
DEFINE TOR_PDB = LABPDB1
DEFINE TOR_DATA_INIT_MB = 512
DEFINE TOR_DATA_NEXT_MB = 256
DEFINE TOR_DATA_MAX_MB = 16384
DEFINE TOR_INDEX_INIT_MB = 256
DEFINE TOR_INDEX_NEXT_MB = 128
DEFINE TOR_INDEX_MAX_MB = 8192
DEFINE TOR_DATA_QUOTA_MB = 16384
DEFINE TOR_INDEX_QUOTA_MB = 8192
-- A 1 percent smoke test is the default. Change to 100 only after review.
DEFINE TOR_SCALE_PCT = 1
DEFINE TOR_BATCH_ROWS = 5000
