-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 05_create_indexes.sql
-- Purpose: Create conventional access path and foreign key indexes in TOR_INDEX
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
COLUMN TABLE_NAME FORMAT A32
COLUMN INDEX_TYPE FORMAT A24
COLUMN STATUS FORMAT A12
COLUMN TABLESPACE_NAME FORMAT A20
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'TOR'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
-- Create after the agreed baseline data volume is loaded.
DECLARE
  l_audit NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_audit FROM tor_audit_log WHERE event_type='ORDER_CREATED';
  IF l_audit <> 10000*&TOR_SCALE_PCT THEN
    RAISE_APPLICATION_ERROR(-20017,'Finish the selected baseline load before building indexes.');
  END IF;
END;
/
CREATE INDEX tor_products_cat_ix ON tor_products(category_id) TABLESPACE TOR_INDEX LOGGING;
CREATE INDEX tor_orders_cust_ix ON tor_orders(customer_id) TABLESPACE TOR_INDEX LOGGING;
CREATE INDEX tor_orders_dt_st_ix ON tor_orders(order_date,order_status) TABLESPACE TOR_INDEX LOGGING;
CREATE INDEX tor_items_product_ix ON tor_order_items(product_id) TABLESPACE TOR_INDEX LOGGING;
CREATE INDEX tor_payments_status_ix ON tor_payments(payment_status) TABLESPACE TOR_INDEX LOGGING;
CREATE INDEX tor_audit_order_ix ON tor_audit_log(order_id) TABLESPACE TOR_INDEX LOGGING;
CREATE INDEX tor_audit_date_ix ON tor_audit_log(event_date) TABLESPACE TOR_INDEX LOGGING;
CREATE INDEX tor_customers_risk_ix ON tor_customers(customer_category,risk_level) TABLESPACE TOR_INDEX LOGGING;
SELECT index_name,table_name,tablespace_name,index_type,status FROM user_indexes ORDER BY table_name,index_name;
