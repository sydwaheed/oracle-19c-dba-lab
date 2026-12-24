-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.1 (lab validation pending)
-- Script: 06_create_views_and_mv.sql
-- Purpose: Create reporting views and complete-refresh materialized views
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
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'TOR'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
CREATE OR REPLACE VIEW tor_v_customer_orders AS
SELECT c.customer_id,c.first_name,c.last_name,c.customer_category,o.order_id,o.order_date,o.order_status,o.total_amount
FROM tor_customers c JOIN tor_orders o ON o.customer_id=c.customer_id;
CREATE OR REPLACE VIEW tor_v_category_sales AS
SELECT c.category_id,c.category_name,COUNT(*) line_count,SUM(i.quantity) total_quantity,SUM(i.line_amount) sales_amount
FROM tor_categories c JOIN tor_products p ON p.category_id=c.category_id
JOIN tor_order_items i ON i.product_id=p.product_id
GROUP BY c.category_id,c.category_name;
-- Complete refresh is intentional. No query rewrite or materialized view logs are required.
CREATE MATERIALIZED VIEW tor_mv_daily_sales
  TABLESPACE TOR BUILD IMMEDIATE USING NO INDEX REFRESH COMPLETE ON DEMAND
  DISABLE QUERY REWRITE
AS SELECT TRUNC(order_date) sales_date,COUNT(*) order_count,SUM(total_amount) sales_amount
   FROM tor_orders GROUP BY TRUNC(order_date);
CREATE MATERIALIZED VIEW tor_mv_category_sales
  TABLESPACE TOR BUILD IMMEDIATE USING NO INDEX REFRESH COMPLETE ON DEMAND
  DISABLE QUERY REWRITE
AS SELECT c.category_id,c.category_name,COUNT(*) line_count,SUM(i.quantity) total_quantity,SUM(i.line_amount) sales_amount
   FROM tor_categories c JOIN tor_products p ON p.category_id=c.category_id
   JOIN tor_order_items i ON i.product_id=p.product_id
   GROUP BY c.category_id,c.category_name;
CREATE UNIQUE INDEX tor_mv_daily_sales_ix ON tor_mv_daily_sales(sales_date) TABLESPACE TOR_INDEX LOGGING;
CREATE UNIQUE INDEX tor_mv_category_sales_ix ON tor_mv_category_sales(category_id) TABLESPACE TOR_INDEX LOGGING;
COLUMN MVIEW_NAME FORMAT A32
SELECT mview_name,refresh_mode,refresh_method,staleness,compile_state,last_refresh_date FROM user_mviews ORDER BY mview_name;
