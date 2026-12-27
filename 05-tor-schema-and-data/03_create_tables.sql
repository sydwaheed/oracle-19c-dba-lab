-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 03_create_tables.sql
-- Purpose: Create eight related business tables with explicit constraints and storage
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
COLUMN TABLE_NAME FORMAT A32
COLUMN TABLESPACE_NAME FORMAT A20
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'TOR'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
DECLARE
  l_count NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_count FROM user_objects WHERE SUBSTR(object_name,1,4)='TOR_';
  IF l_count > 0 THEN RAISE_APPLICATION_ERROR(-20010,'TOR objects already exist. Inspect before recreating.'); END IF;
END;
/
CREATE TABLE tor_categories (
  category_id NUMBER(10) NOT NULL,
  category_name VARCHAR2(80) NOT NULL,
  CONSTRAINT tor_categories_pk PRIMARY KEY (category_id) USING INDEX TABLESPACE TOR_INDEX,
  CONSTRAINT tor_categories_uk UNIQUE (category_name) USING INDEX TABLESPACE TOR_INDEX
) TABLESPACE TOR LOGGING;
CREATE TABLE tor_customers (
  customer_id NUMBER(10) NOT NULL,
  first_name VARCHAR2(60) NOT NULL,
  last_name VARCHAR2(60) NOT NULL,
  customer_category VARCHAR2(12) NOT NULL,
  risk_level VARCHAR2(10) NOT NULL,
  created_on DATE NOT NULL,
  CONSTRAINT tor_customers_pk PRIMARY KEY (customer_id) USING INDEX TABLESPACE TOR_INDEX,
  CONSTRAINT tor_cust_category_ck CHECK (customer_category IN ('RETAIL','BUSINESS')),
  CONSTRAINT tor_cust_risk_ck CHECK (risk_level IN ('LOW','MEDIUM','HIGH'))
) TABLESPACE TOR LOGGING;
CREATE TABLE tor_customer_private (
  customer_id NUMBER(10) NOT NULL,
  date_of_birth DATE NOT NULL,
  national_id VARCHAR2(40) NOT NULL,
  passport_number VARCHAR2(40) NOT NULL,
  email VARCHAR2(120) NOT NULL,
  mobile_number VARCHAR2(40) NOT NULL,
  address_line VARCHAR2(150) NOT NULL,
  city VARCHAR2(60) NOT NULL,
  country VARCHAR2(60) NOT NULL,
  annual_income NUMBER(12,2) NOT NULL,
  account_number VARCHAR2(40) NOT NULL,
  CONSTRAINT tor_private_pk PRIMARY KEY (customer_id) USING INDEX TABLESPACE TOR_INDEX,
  CONSTRAINT tor_private_cust_fk FOREIGN KEY (customer_id) REFERENCES tor_customers(customer_id),
  CONSTRAINT tor_private_nid_uk UNIQUE (national_id) USING INDEX TABLESPACE TOR_INDEX,
  CONSTRAINT tor_private_email_uk UNIQUE (email) USING INDEX TABLESPACE TOR_INDEX,
  CONSTRAINT tor_private_income_ck CHECK (annual_income >= 0)
) TABLESPACE TOR LOGGING;
CREATE TABLE tor_products (
  product_id NUMBER(10) NOT NULL,
  category_id NUMBER(10) NOT NULL,
  product_name VARCHAR2(100) NOT NULL,
  unit_price NUMBER(10,2) NOT NULL,
  active_flag CHAR(1) NOT NULL,
  CONSTRAINT tor_products_pk PRIMARY KEY (product_id) USING INDEX TABLESPACE TOR_INDEX,
  CONSTRAINT tor_product_cat_fk FOREIGN KEY (category_id) REFERENCES tor_categories(category_id),
  CONSTRAINT tor_product_price_ck CHECK (unit_price > 0),
  CONSTRAINT tor_product_active_ck CHECK (active_flag IN ('Y','N'))
) TABLESPACE TOR LOGGING;
CREATE TABLE tor_orders (
  order_id NUMBER(10) NOT NULL,
  customer_id NUMBER(10) NOT NULL,
  order_date DATE NOT NULL,
  order_status VARCHAR2(12) NOT NULL,
  total_amount NUMBER(14,2) DEFAULT 0 NOT NULL,
  CONSTRAINT tor_orders_pk PRIMARY KEY (order_id) USING INDEX TABLESPACE TOR_INDEX,
  CONSTRAINT tor_order_cust_fk FOREIGN KEY (customer_id) REFERENCES tor_customers(customer_id),
  CONSTRAINT tor_order_status_ck CHECK (order_status IN ('NEW','PAID','SHIPPED','COMPLETE')),
  CONSTRAINT tor_order_total_ck CHECK (total_amount >= 0)
) TABLESPACE TOR LOGGING;
CREATE TABLE tor_order_items (
  order_item_id NUMBER(10) NOT NULL,
  order_id NUMBER(10) NOT NULL,
  line_number NUMBER(4) NOT NULL,
  product_id NUMBER(10) NOT NULL,
  quantity NUMBER(6) NOT NULL,
  unit_price NUMBER(10,2) NOT NULL,
  line_amount NUMBER(14,2) GENERATED ALWAYS AS (quantity * unit_price) VIRTUAL,
  CONSTRAINT tor_items_pk PRIMARY KEY (order_item_id) USING INDEX TABLESPACE TOR_INDEX,
  CONSTRAINT tor_items_order_line_uk UNIQUE (order_id,line_number) USING INDEX TABLESPACE TOR_INDEX,
  CONSTRAINT tor_items_order_fk FOREIGN KEY (order_id) REFERENCES tor_orders(order_id),
  CONSTRAINT tor_items_product_fk FOREIGN KEY (product_id) REFERENCES tor_products(product_id),
  CONSTRAINT tor_items_qty_ck CHECK (quantity > 0 AND line_number > 0),
  CONSTRAINT tor_items_price_ck CHECK (unit_price > 0)
) TABLESPACE TOR LOGGING;
CREATE TABLE tor_payments (
  payment_id NUMBER(10) NOT NULL,
  order_id NUMBER(10) NOT NULL,
  payment_amount NUMBER(14,2) NOT NULL,
  payment_status VARCHAR2(12) NOT NULL,
  payment_date DATE NOT NULL,
  payment_token VARCHAR2(80) NOT NULL,
  card_last_four VARCHAR2(4) NOT NULL,
  CONSTRAINT tor_payments_pk PRIMARY KEY (payment_id) USING INDEX TABLESPACE TOR_INDEX,
  CONSTRAINT tor_payments_order_uk UNIQUE (order_id) USING INDEX TABLESPACE TOR_INDEX,
  CONSTRAINT tor_payments_order_fk FOREIGN KEY (order_id) REFERENCES tor_orders(order_id),
  CONSTRAINT tor_payments_amt_ck CHECK (payment_amount >= 0),
  CONSTRAINT tor_payments_status_ck CHECK (payment_status IN ('AUTHORIZED','SETTLED'))
) TABLESPACE TOR LOGGING;
CREATE TABLE tor_audit_log (
  audit_id NUMBER(10) NOT NULL,
  order_id NUMBER(10) NOT NULL,
  event_type VARCHAR2(30) NOT NULL,
  event_date DATE NOT NULL,
  old_status VARCHAR2(12),
  new_status VARCHAR2(12),
  detail_payload CLOB NOT NULL,
  CONSTRAINT tor_audit_pk PRIMARY KEY (audit_id) USING INDEX TABLESPACE TOR_INDEX,
  CONSTRAINT tor_audit_order_fk FOREIGN KEY (order_id) REFERENCES tor_orders(order_id)
) TABLESPACE TOR LOGGING
LOB (detail_payload) STORE AS SECUREFILE tor_audit_payload_lob
  (TABLESPACE TOR ENABLE STORAGE IN ROW NOCACHE LOGGING);
-- These comments document candidates for a future classification exercise.
-- They do not configure TDE, redaction, or TSDP policies.
COMMENT ON TABLE tor_customer_private IS 'Synthetic personal and financial attributes for lab security exercises';
COMMENT ON COLUMN tor_customer_private.date_of_birth IS 'Synthetic date of birth';
COMMENT ON COLUMN tor_customer_private.national_id IS 'Synthetic national identifier';
COMMENT ON COLUMN tor_customer_private.passport_number IS 'Synthetic passport identifier';
COMMENT ON COLUMN tor_customer_private.email IS 'Synthetic email address';
COMMENT ON COLUMN tor_customer_private.mobile_number IS 'Synthetic mobile identifier';
COMMENT ON COLUMN tor_customer_private.address_line IS 'Synthetic address';
COMMENT ON COLUMN tor_customer_private.annual_income IS 'Synthetic income amount';
COMMENT ON COLUMN tor_customer_private.account_number IS 'Synthetic bank account identifier';
COMMENT ON COLUMN tor_payments.payment_token IS 'Synthetic token, not valid payment card data';
COMMENT ON COLUMN tor_payments.card_last_four IS 'Synthetic four digit suffix, not a complete card number';
SELECT table_name,tablespace_name FROM user_tables ORDER BY table_name;
