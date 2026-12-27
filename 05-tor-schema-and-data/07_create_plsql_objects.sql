-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.3 (lab validation pending)
-- Script: 07_create_plsql_objects.sql
-- Purpose: Create sequences, reporting routines, a status trigger and bounded workload package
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
COLUMN OBJECT_TYPE FORMAT A23
COLUMN OBJECT_COUNT FORMAT 999999999990
BEGIN
  IF UPPER(SYS_CONTEXT('USERENV','SESSION_USER')) <> 'TOR'
     OR UPPER(NVL(SYS_CONTEXT('USERENV','CDB_NAME'),'?')) <> UPPER('&TOR_CDB')
     OR UPPER(SYS_CONTEXT('USERENV','CON_NAME')) <> UPPER('&TOR_PDB') THEN
    RAISE_APPLICATION_ERROR(-20001,'Wrong user, CDB or container. Check the lab connection.');
  END IF;
END;
/
-- Reserve identifiers above the largest supported baseline (100 percent).
DECLARE
  l_audit NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_audit FROM tor_audit_log WHERE event_type='ORDER_CREATED';
  IF l_audit <> 10000*&TOR_SCALE_PCT THEN RAISE_APPLICATION_ERROR(-20018,'Complete baseline load first.'); END IF;
END;
/
CREATE SEQUENCE tor_order_seq START WITH 1000001 INCREMENT BY 1 CACHE 100 NOCYCLE;
CREATE SEQUENCE tor_item_seq START WITH 4000001 INCREMENT BY 1 CACHE 100 NOCYCLE;
CREATE SEQUENCE tor_payment_seq START WITH 1000001 INCREMENT BY 1 CACHE 100 NOCYCLE;
CREATE SEQUENCE tor_audit_seq START WITH 1000001 INCREMENT BY 1 CACHE 100 NOCYCLE;
CREATE OR REPLACE FUNCTION tor_customer_total(p_customer_id IN NUMBER)
RETURN NUMBER IS
  l_amount NUMBER;
BEGIN
  SELECT NVL(SUM(total_amount),0) INTO l_amount FROM tor_orders WHERE customer_id=p_customer_id;
  RETURN l_amount;
END;
/
SHOW ERRORS FUNCTION TOR_CUSTOMER_TOTAL
CREATE OR REPLACE PROCEDURE tor_refresh_reports
AUTHID DEFINER IS
BEGIN
  DBMS_MVIEW.REFRESH(list=>'TOR_MV_DAILY_SALES,TOR_MV_CATEGORY_SALES',method=>'CC',atomic_refresh=>TRUE);
END;
/
SHOW ERRORS PROCEDURE TOR_REFRESH_REPORTS
CREATE OR REPLACE TRIGGER tor_order_status_trg
AFTER UPDATE OF order_status ON tor_orders
FOR EACH ROW
BEGIN
  IF :OLD.order_status <> :NEW.order_status THEN
    INSERT INTO tor_audit_log (audit_id,order_id,event_type,event_date,old_status,new_status,detail_payload)
    VALUES (tor_audit_seq.NEXTVAL,:NEW.order_id,'STATUS_CHANGE',SYSDATE,:OLD.order_status,:NEW.order_status,
            TO_CLOB('Synthetic workload status transition'));
  END IF;
END;
/
SHOW ERRORS TRIGGER TOR_ORDER_STATUS_TRG
CREATE OR REPLACE PACKAGE tor_workload_pkg AUTHID DEFINER AS
  PROCEDURE run_demo(p_update_rows IN PLS_INTEGER DEFAULT 100,p_insert_rows IN PLS_INTEGER DEFAULT 10);
END tor_workload_pkg;
/
SHOW ERRORS PACKAGE TOR_WORKLOAD_PKG
CREATE OR REPLACE PACKAGE BODY tor_workload_pkg AS
  PROCEDURE run_demo(p_update_rows IN PLS_INTEGER DEFAULT 100,p_insert_rows IN PLS_INTEGER DEFAULT 10) IS
    l_order NUMBER;
    l_customer NUMBER;
    l_product NUMBER;
    l_price NUMBER;
    l_updated NUMBER:=0;
  BEGIN
    SAVEPOINT tor_demo_start;
    IF p_update_rows IS NULL OR p_insert_rows IS NULL
       OR p_update_rows NOT BETWEEN 0 AND 1000 OR p_insert_rows NOT BETWEEN 0 AND 100 THEN
      RAISE_APPLICATION_ERROR(-20019,'Demo limit is 1000 updates and 100 temporary orders.');
    END IF;
    -- Update a limited, ordered sample. The trigger records actual status changes.
    FOR r IN (SELECT order_id FROM
                (SELECT order_id FROM tor_orders WHERE order_status='NEW' ORDER BY order_id)
              WHERE ROWNUM<=p_update_rows) LOOP
      UPDATE tor_orders SET order_status='PAID' WHERE order_id=r.order_id AND order_status='NEW';
      IF SQL%ROWCOUNT=1 THEN
        l_updated:=l_updated+1;
        UPDATE tor_payments SET payment_status='SETTLED' WHERE order_id=r.order_id;
      END IF;
    END LOOP;
    SELECT MIN(customer_id) INTO l_customer FROM tor_customers;
    SELECT product_id,unit_price INTO l_product,l_price FROM tor_products
    WHERE product_id=(SELECT MIN(product_id) FROM tor_products);
    -- Insert and delete only freshly generated demo orders, never existing baseline orders.
    FOR i IN 1..p_insert_rows LOOP
      l_order:=tor_order_seq.NEXTVAL;
      INSERT INTO tor_orders (order_id,customer_id,order_date,order_status,total_amount)
      VALUES (l_order,l_customer,TRUNC(SYSDATE),'NEW',4*l_price);
      FOR j IN 1..4 LOOP
        INSERT INTO tor_order_items (order_item_id,order_id,line_number,product_id,quantity,unit_price)
        VALUES (tor_item_seq.NEXTVAL,l_order,j,l_product,1,l_price);
      END LOOP;
      INSERT INTO tor_payments (payment_id,order_id,payment_amount,payment_status,payment_date,payment_token,card_last_four)
      VALUES (tor_payment_seq.NEXTVAL,l_order,4*l_price,'AUTHORIZED',SYSDATE,'TEST-DEMO-'||l_order,'0000');
      DELETE FROM tor_payments WHERE order_id=l_order;
      DELETE FROM tor_order_items WHERE order_id=l_order;
      DELETE FROM tor_orders WHERE order_id=l_order;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Orders updated and audited: '||l_updated);
    DBMS_OUTPUT.PUT_LINE('Demo orders inserted and removed: '||p_insert_rows);
    -- Caller controls the commit.
  EXCEPTION WHEN OTHERS THEN
    ROLLBACK TO tor_demo_start;
    RAISE;
  END run_demo;
END tor_workload_pkg;
/
SHOW ERRORS PACKAGE BODY TOR_WORKLOAD_PKG
-- Compilation can show warnings without a failing SQL*Plus exit code. Check explicitly.
DECLARE
  l_invalid NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_invalid FROM user_objects WHERE status='INVALID';
  IF l_invalid>0 THEN RAISE_APPLICATION_ERROR(-20020,'Invalid TOR objects detected. Inspect USER_ERRORS.'); END IF;
END;
/
SELECT object_type,COUNT(*) object_count FROM user_objects GROUP BY object_type ORDER BY object_type;
