-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 09_validate_schema.sql
-- Purpose: Verify baseline row counts, relational consistency, object status and storage placement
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
COLUMN USERNAME FORMAT A20
COLUMN ACCOUNT_STATUS FORMAT A20
COLUMN DEFAULT_TABLESPACE FORMAT A20
COLUMN TEMPORARY_TABLESPACE FORMAT A21
COLUMN COMMON FORMAT A6
COLUMN MVIEW_NAME FORMAT A32
COLUMN REFRESH_MODE FORMAT A14
COLUMN REFRESH_METHOD FORMAT A15
COLUMN STALENESS FORMAT A18
COLUMN COMPILE_STATE FORMAT A14
COLUMN LAST_REFRESH_DATE FORMAT A20
COLUMN OBJECT_NAME FORMAT A46
COLUMN OBJECT_TYPE FORMAT A23
COLUMN OBJECT_COUNT FORMAT 999999999990
COLUMN STATUS FORMAT A12
COLUMN SEGMENT_TYPE FORMAT A25
COLUMN SEGMENT_NAME FORMAT A42
COLUMN ALLOCATED_MB FORMAT 9999999990.00
COLUMN SEGMENT_COUNT FORMAT 999999999990
COLUMN TABLE_NAME FORMAT A32
COLUMN EXPECTED FORMAT 999999999990
COLUMN ACTUAL FORMAT 999999999990
COLUMN EVENT_TYPE FORMAT A24
COLUMN ROW_COUNT FORMAT 999999999990
COLUMN TABLESPACE_NAME FORMAT A20
COLUMN SEGMENTS FORMAT 999999999990
COLUMN TOR_ALLOCATED_GB FORMAT 999999990.000
COLUMN CONSTRAINT_TYPE FORMAT A15
COLUMN VALIDATED FORMAT A15
COLUMN CONSTRAINT_COUNT FORMAT 999999999990
COLUMN USED_MB FORMAT 9999999990.00
COLUMN QUOTA_MB FORMAT 9999999990.00
COLUMN DAILY_MV_ROWS FORMAT 999999999990
COLUMN CATEGORY_MV_ROWS FORMAT 999999999990
COLUMN LONG_BASELINE_LOBS FORMAT 999999999990
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'TOR'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
-- Exact counts, not dictionary estimates. Additional trigger audit events are tracked separately.
WITH counts AS (
  SELECT 'TOR_CATEGORIES' table_name,50 expected,COUNT(*) actual FROM tor_categories
  UNION ALL SELECT 'TOR_CUSTOMERS',1000*&TOR_SCALE_PCT,COUNT(*) FROM tor_customers
  UNION ALL SELECT 'TOR_CUSTOMER_PRIVATE',1000*&TOR_SCALE_PCT,COUNT(*) FROM tor_customer_private
  UNION ALL SELECT 'TOR_PRODUCTS',100*&TOR_SCALE_PCT,COUNT(*) FROM tor_products
  UNION ALL SELECT 'TOR_ORDERS',10000*&TOR_SCALE_PCT,COUNT(*) FROM tor_orders
  UNION ALL SELECT 'TOR_ORDER_ITEMS',40000*&TOR_SCALE_PCT,COUNT(*) FROM tor_order_items
  UNION ALL SELECT 'TOR_PAYMENTS',10000*&TOR_SCALE_PCT,COUNT(*) FROM tor_payments
  UNION ALL SELECT 'TOR_AUDIT_LOG (BASELINE)',10000*&TOR_SCALE_PCT,COUNT(*) FROM tor_audit_log WHERE event_type='ORDER_CREATED'
)
SELECT table_name,expected,actual,CASE WHEN expected=actual THEN 'PASS' ELSE 'FAIL' END status FROM counts;
SELECT event_type,COUNT(*) row_count FROM tor_audit_log GROUP BY event_type ORDER BY event_type;
SELECT tablespace_name,segment_type,COUNT(*) segments,ROUND(SUM(bytes)/1048576,2) allocated_mb
FROM user_segments GROUP BY tablespace_name,segment_type ORDER BY tablespace_name,segment_type;
SELECT ROUND(SUM(bytes)/POWER(1024,3),3) tor_allocated_gb FROM user_segments;
SELECT object_type,COUNT(*) object_count FROM user_objects GROUP BY object_type ORDER BY object_type;
SELECT object_name,object_type,status FROM user_objects WHERE status<>'VALID' ORDER BY object_type,object_name;
SELECT constraint_type,status,validated,COUNT(*) constraint_count FROM user_constraints GROUP BY constraint_type,status,validated;
SELECT username,default_tablespace,temporary_tablespace FROM user_users;
SELECT tablespace_name,ROUND(bytes/1048576,2) used_mb,ROUND(max_bytes/1048576,2) quota_mb FROM user_ts_quotas ORDER BY tablespace_name;
SELECT mview_name,refresh_method,staleness,compile_state,TO_CHAR(last_refresh_date,'YYYY-MM-DD HH24:MI:SS') last_refresh_date FROM user_mviews ORDER BY mview_name;
SELECT COUNT(*) daily_mv_rows FROM tor_mv_daily_sales;
SELECT COUNT(*) category_mv_rows FROM tor_mv_category_sales;
SELECT COUNT(*) long_baseline_lobs FROM tor_audit_log WHERE event_type='ORDER_CREATED' AND DBMS_LOB.GETLENGTH(detail_payload)=16000;
-- Reconcile exact expected counts and business invariants. These scans may take time.
DECLARE
  l_actual NUMBER;
  PROCEDURE check_count(p_name VARCHAR2,p_actual NUMBER,p_expected NUMBER) IS
  BEGIN
    IF p_actual<>p_expected THEN
      RAISE_APPLICATION_ERROR(-20021,p_name||': expected '||p_expected||', found '||p_actual);
    END IF;
    DBMS_OUTPUT.PUT_LINE('PASS: '||p_name||' = '||p_actual);
  END;
BEGIN
  SELECT COUNT(*) INTO l_actual FROM tor_categories;
  check_count('Categories',l_actual,50);
  SELECT COUNT(*) INTO l_actual FROM tor_customers;
  check_count('Customers',l_actual,1000*&TOR_SCALE_PCT);
  SELECT COUNT(*) INTO l_actual FROM tor_customer_private;
  check_count('Private customer rows',l_actual,1000*&TOR_SCALE_PCT);
  SELECT COUNT(*) INTO l_actual FROM tor_products;
  check_count('Products',l_actual,100*&TOR_SCALE_PCT);
  SELECT COUNT(*) INTO l_actual FROM tor_orders;
  check_count('Orders',l_actual,10000*&TOR_SCALE_PCT);
  SELECT COUNT(*) INTO l_actual FROM tor_order_items;
  check_count('Order items',l_actual,40000*&TOR_SCALE_PCT);
  SELECT COUNT(*) INTO l_actual FROM tor_payments;
  check_count('Payments',l_actual,10000*&TOR_SCALE_PCT);
  SELECT COUNT(*) INTO l_actual FROM tor_audit_log WHERE event_type='ORDER_CREATED';
  check_count('Baseline audit events',l_actual,10000*&TOR_SCALE_PCT);
  SELECT COUNT(*) INTO l_actual FROM tor_orders o LEFT JOIN
    (SELECT order_id,COUNT(*) item_count,SUM(line_amount) amount FROM tor_order_items GROUP BY order_id) i
    ON i.order_id=o.order_id
    WHERE NVL(i.item_count,0)<>4 OR NVL(i.amount,-1)<>o.total_amount;
  check_count('Orders with incorrect item count or total',l_actual,0);
  SELECT COUNT(*) INTO l_actual FROM tor_orders o LEFT JOIN tor_payments p ON p.order_id=o.order_id
    WHERE p.payment_id IS NULL OR p.payment_amount<>o.total_amount
    OR (o.order_status='NEW' AND p.payment_status<>'AUTHORIZED')
    OR (o.order_status<>'NEW' AND p.payment_status<>'SETTLED');
  check_count('Orders with missing or inconsistent payments',l_actual,0);
  SELECT COUNT(*) INTO l_actual FROM user_objects WHERE status<>'VALID';
  check_count('Invalid objects',l_actual,0);
  SELECT COUNT(*) INTO l_actual FROM user_constraints WHERE status<>'ENABLED' OR validated<>'VALIDATED';
  check_count('Disabled or unvalidated constraints',l_actual,0);
  SELECT COUNT(*) INTO l_actual FROM user_indexes WHERE index_type<>'LOB'
    AND (NVL(tablespace_name,'?')<>'TOR_INDEX' OR status<>'VALID');
  check_count('Conventional indexes outside TOR_INDEX or unusable',l_actual,0);
  SELECT COUNT(*) INTO l_actual FROM user_segments WHERE tablespace_name NOT IN ('TOR','TOR_INDEX');
  check_count('Segments outside dedicated tablespaces',l_actual,0);
  SELECT COUNT(*) INTO l_actual FROM user_users WHERE default_tablespace='TOR' AND temporary_tablespace='TEMP';
  check_count('Correct default and temporary tablespaces',l_actual,1);
  SELECT COUNT(*) INTO l_actual FROM user_mviews WHERE mview_name IN ('TOR_MV_DAILY_SALES','TOR_MV_CATEGORY_SALES')
    AND compile_state='VALID' AND staleness='FRESH';
  check_count('Fresh, valid reporting MVs',l_actual,2);
  SELECT COUNT(*) INTO l_actual FROM tor_audit_log WHERE event_type='ORDER_CREATED' AND DBMS_LOB.GETLENGTH(detail_payload)=16000;
  check_count('Long baseline audit payloads',l_actual,2500*&TOR_SCALE_PCT);
END;
/
