-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 17_classification_inventory.sql
-- Purpose: Inventory synthetic sensitive-column candidates without reading any business values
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
COLUMN TABLE_NAME FORMAT A24
COLUMN COLUMN_NAME FORMAT A23
COLUMN CLASSIFICATION FORMAT A28
COLUMN DATA_TYPE FORMAT A15
COLUMN DATA_LENGTH FORMAT 999999990
COLUMN NULLABLE FORMAT A8
COLUMN COMMENTS FORMAT A65
COLUMN CHECK_STATUS FORMAT A12
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'TOR'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
-- A proposed lab classification register, not an applied Oracle security policy.
WITH candidates (table_name,column_name,classification) AS (
  SELECT 'TOR_CUSTOMERS','CUSTOMER_ID','LINKABLE IDENTIFIER' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMERS','FIRST_NAME','PERSONAL IDENTIFIER' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMERS','LAST_NAME','PERSONAL IDENTIFIER' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMERS','CUSTOMER_CATEGORY','CUSTOMER PROFILE' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMERS','RISK_LEVEL','CUSTOMER PROFILE' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMER_PRIVATE','CUSTOMER_ID','LINKABLE IDENTIFIER' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMER_PRIVATE','DATE_OF_BIRTH','PERSONAL ATTRIBUTE' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMER_PRIVATE','NATIONAL_ID','GOVERNMENT IDENTIFIER' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMER_PRIVATE','PASSPORT_NUMBER','GOVERNMENT IDENTIFIER' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMER_PRIVATE','EMAIL','CONTACT INFORMATION' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMER_PRIVATE','MOBILE_NUMBER','CONTACT INFORMATION' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMER_PRIVATE','ADDRESS_LINE','ADDRESS INFORMATION' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMER_PRIVATE','CITY','ADDRESS INFORMATION' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMER_PRIVATE','COUNTRY','ADDRESS INFORMATION' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMER_PRIVATE','ANNUAL_INCOME','FINANCIAL INFORMATION' FROM dual UNION ALL
  SELECT 'TOR_CUSTOMER_PRIVATE','ACCOUNT_NUMBER','FINANCIAL IDENTIFIER' FROM dual UNION ALL
  SELECT 'TOR_PAYMENTS','PAYMENT_TOKEN','PAYMENT TOKEN' FROM dual UNION ALL
  SELECT 'TOR_PAYMENTS','CARD_LAST_FOUR','PARTIAL CARD REFERENCE' FROM dual
)
SELECT c.table_name,c.column_name,c.classification,t.data_type,t.data_length,t.nullable,
       CASE WHEN t.column_name IS NULL THEN 'MISSING' ELSE 'PRESENT' END check_status,
       m.comments
FROM candidates c
LEFT JOIN user_tab_columns t ON t.table_name=c.table_name AND t.column_name=c.column_name
LEFT JOIN user_col_comments m ON m.table_name=c.table_name AND m.column_name=c.column_name
ORDER BY c.table_name,c.column_name;
PROMPT Candidate categories are illustrative and all generated values are synthetic.
PROMPT Missing dictionary comments are shown blank. No data is read or modified.
PROMPT TSDP, redaction, masking and TDE policies are not configured in this activity.
