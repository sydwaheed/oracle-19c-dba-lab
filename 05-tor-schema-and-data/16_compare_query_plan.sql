-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 16_compare_query_plan.sql
-- Purpose: Run an identical customer lookup and capture its explained plan before and after indexing
-- Execute as: TOR in LABPDB1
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
COLUMN INDEX_NAME FORMAT A42
COLUMN COLUMN_NAME FORMAT A24
COLUMN COLUMN_POSITION FORMAT 9990
COLUMN STATUS FORMAT A12
COLUMN TABLE_NAME FORMAT A32
COLUMN NUM_ROWS FORMAT 999999999990
COLUMN BLOCKS FORMAT 999999999990
COLUMN LAST_ANALYZED FORMAT A20
COLUMN ORDER_ID FORMAT 999999999990
COLUMN ORDER_DATE FORMAT A20
COLUMN ORDER_STATUS FORMAT A14
COLUMN TOTAL_AMOUNT FORMAT 999999999990.00
COLUMN PLAN_TABLE_OUTPUT FORMAT A200
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'TOR'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
-- Run in a fresh TOR session with no pending transactions.
-- First run after the full baseline and table statistics, before script 05.
-- Repeat after script 05 and the final statistics gather using the same query and data.
-- EXPLAIN PLAN describes an optimizer estimate, not actual cursor row-source statistics.
COLUMN PLAN_TAG NEW_VALUE TOR_PLAN_TAG NOPRINT
SELECT 'TOR_'||TO_CHAR(SYSTIMESTAMP,'YYYYMMDDHH24MISSFF3') plan_tag FROM dual;
SELECT i.index_name,c.column_name,c.column_position,i.status
FROM user_indexes i JOIN user_ind_columns c ON c.index_name=i.index_name
WHERE i.table_name='TOR_ORDERS' ORDER BY i.index_name,c.column_position;
SELECT table_name,num_rows,blocks,TO_CHAR(last_analyzed,'YYYY-MM-DD HH24:MI:SS') last_analyzed FROM user_tables WHERE table_name='TOR_ORDERS';
PROMPT === Explained execution plan for customer 42 ===
EXPLAIN PLAN SET STATEMENT_ID='&TOR_PLAN_TAG' FOR
SELECT order_id,order_date,order_status,total_amount
FROM tor_orders WHERE customer_id=42 ORDER BY order_date,order_id;
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY('PLAN_TABLE','&TOR_PLAN_TAG','TYPICAL +PREDICATE'));
-- Execute the same lookup to demonstrate the result set, not to claim a speedup.
SELECT order_id,order_date,order_status,total_amount
FROM tor_orders WHERE customer_id=42 ORDER BY order_date,order_id;
ROLLBACK;
UNDEFINE TOR_PLAN_TAG
PROMPT Compare access path, predicate and estimated cost. No optimizer hints or AWR are required.
PROMPT An explained plan can differ from the actual runtime cursor and an index is not always chosen.
