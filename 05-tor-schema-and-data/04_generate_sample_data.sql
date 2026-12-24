-- ============================================================================
-- THE ORACLE RUNBOOK SERIES
-- By Syed Waheeduddin Hussaini
-- Part 05 | TOR schema and synthetic data | Version 0.1 (lab validation pending)
-- Script: 04_generate_sample_data.sql
-- Purpose: Load deterministic synthetic data in restartable batches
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
-- Set TOR_SCALE_PCT in 00_config.sql. Expand from 1 to 100 before building workload objects.
-- Do not reduce the scale. Run the stages individually and review FRA capacity between stages.
ACCEPT TOR_STAGE CHAR DEFAULT 'DIMENSIONS' PROMPT 'Stage (DIMENSIONS/ORDERS/ITEMS/PAYMENTS/AUDIT/ALL) [DIMENSIONS]: '
ACCEPT TOR_MAX_BATCHES NUMBER DEFAULT 0 PROMPT 'Maximum batches in this invocation, 0 for all [0]: '
ACCEPT TOR_LOAD_CONFIRM CHAR PROMPT 'Type LOAD_TOR to proceed after reviewing capacity: '
DECLARE
  v_scale CONSTANT PLS_INTEGER := &TOR_SCALE_PCT;
  v_batch CONSTANT PLS_INTEGER := &TOR_BATCH_ROWS;
  v_stage CONSTANT VARCHAR2(20) := UPPER('&TOR_STAGE');
  n_categories CONSTANT PLS_INTEGER := 50;
  n_customers CONSTANT PLS_INTEGER := 1000*v_scale;
  n_products CONSTANT PLS_INTEGER := 100*v_scale;
  n_orders CONSTANT PLS_INTEGER := 10000*v_scale;
  lo PLS_INTEGER;
  hi PLS_INTEGER;
  v_count NUMBER;
  v_max_batches CONSTANT NUMBER := &TOR_MAX_BATCHES;
  v_batches PLS_INTEGER := 0;
  e_pause EXCEPTION;
  -- Only internal, fixed table and column names are passed to this helper.
  FUNCTION last_key(p_table VARCHAR2,p_key VARCHAR2,p_target NUMBER) RETURN PLS_INTEGER IS
    l_count NUMBER;
    l_max NUMBER;
    l_min NUMBER;
  BEGIN
    EXECUTE IMMEDIATE 'SELECT COUNT(*),NVL(MAX('||p_key||'),0),NVL(MIN('||p_key||'),0) FROM '||p_table
      INTO l_count,l_max,l_min;
    IF l_count <> l_max OR (l_count > 0 AND l_min <> 1) OR l_max > p_target THEN
      RAISE_APPLICATION_ERROR(-20011,'Unexpected keys or reduced scale in '||p_table);
    END IF;
    RETURN l_max;
  END;
  PROCEDURE require_target(p_table VARCHAR2,p_key VARCHAR2,p_target NUMBER) IS
  BEGIN
    IF last_key(p_table,p_key,p_target) <> p_target THEN
      RAISE_APPLICATION_ERROR(-20012,'Complete the preceding load stage: '||p_table);
    END IF;
  END;
  PROCEDURE checkpoint(p_table VARCHAR2,p_high NUMBER,p_target NUMBER) IS
  BEGIN
    COMMIT;
    v_batches:=v_batches+1;
    DBMS_APPLICATION_INFO.SET_ACTION(SUBSTR(p_table||' '||p_high||'/'||p_target,1,32));
    IF MOD(p_high,v_batch*10)=0 OR p_high=p_target THEN
      DBMS_OUTPUT.PUT_LINE(p_table||': committed through key '||p_high||' of '||p_target);
    END IF;
    IF v_max_batches>0 AND v_batches>=v_max_batches THEN
      DBMS_OUTPUT.PUT_LINE('Paused after committed batch '||v_batches||' at '||p_table||' key '||p_high);
      RAISE e_pause;
    END IF;
  END;
BEGIN
  IF '&TOR_LOAD_CONFIRM' <> 'LOAD_TOR' THEN RAISE_APPLICATION_ERROR(-20013,'Load not confirmed.'); END IF;
  IF v_scale NOT BETWEEN 1 AND 100 OR v_batch NOT BETWEEN 100 AND 20000
     OR v_max_batches<0 OR v_max_batches<>TRUNC(v_max_batches)
     OR v_stage NOT IN ('DIMENSIONS','ORDERS','ITEMS','PAYMENTS','AUDIT','ALL') THEN
    RAISE_APPLICATION_ERROR(-20014,'Invalid scale, batch size or stage.');
  END IF;
  SELECT COUNT(*) INTO v_count FROM user_objects WHERE object_name IN ('TOR_WORKLOAD_PKG','TOR_ORDER_STATUS_TRG','TOR_ORDER_SEQ');
  IF v_count > 0 THEN RAISE_APPLICATION_ERROR(-20015,'Complete loading before creating workload objects.'); END IF;
  DBMS_APPLICATION_INFO.SET_MODULE('TOR_PART5_LOAD',v_stage);
  DBMS_OUTPUT.PUT_LINE('Scale percent: '||v_scale||' | Batch: '||v_batch||' | Stage: '||v_stage);
  IF v_stage IN ('DIMENSIONS','ALL') THEN
    lo := last_key('TOR_CATEGORIES','CATEGORY_ID',n_categories)+1;
    WHILE lo <= n_categories LOOP
      hi := LEAST(lo+v_batch-1,n_categories);
      INSERT INTO tor_categories (category_id,category_name)
        SELECT id,'Lab Category '||TO_CHAR(id,'FM000') FROM
          (SELECT lo+LEVEL-1 id FROM dual CONNECT BY LEVEL <= hi-lo+1);
      checkpoint('TOR_CATEGORIES',hi,n_categories);
      lo:=hi+1;
    END LOOP;
    lo := last_key('TOR_CUSTOMERS','CUSTOMER_ID',n_customers)+1;
    WHILE lo <= n_customers LOOP
      hi := LEAST(lo+v_batch-1,n_customers);
      INSERT INTO tor_customers (customer_id,first_name,last_name,customer_category,risk_level,created_on)
        SELECT id,'LabFirst'||id,'LabLast'||id,
          CASE WHEN MOD(id,5)=0 THEN 'BUSINESS' ELSE 'RETAIL' END,
          CASE MOD(id,3) WHEN 0 THEN 'LOW' WHEN 1 THEN 'MEDIUM' ELSE 'HIGH' END,
          DATE '2023-01-01'+MOD(id,365)
        FROM (SELECT lo+LEVEL-1 id FROM dual CONNECT BY LEVEL <= hi-lo+1);
      checkpoint('TOR_CUSTOMERS',hi,n_customers);
      lo:=hi+1;
    END LOOP;
    lo := last_key('TOR_CUSTOMER_PRIVATE','CUSTOMER_ID',n_customers)+1;
    WHILE lo <= n_customers LOOP
      hi := LEAST(lo+v_batch-1,n_customers);
      INSERT INTO tor_customer_private
        (customer_id,date_of_birth,national_id,passport_number,email,mobile_number,address_line,city,country,annual_income,account_number)
      SELECT customer_id,DATE '1960-01-01'+MOD(customer_id,15000),
        'LAB-NID-'||TO_CHAR(customer_id,'FM0000000000'),
        'LAB-PASS-'||TO_CHAR(customer_id,'FM0000000000'),
        'customer'||customer_id||'@example.invalid','LAB-MOBILE-'||customer_id,
        'Lab Street '||customer_id,'Lab City '||MOD(customer_id,25),'Lab Country',
        20000+MOD(customer_id*17,250000),'LAB-ACCT-'||TO_CHAR(customer_id,'FM0000000000')
      FROM tor_customers WHERE customer_id BETWEEN lo AND hi;
      checkpoint('TOR_CUSTOMER_PRIVATE',hi,n_customers);
      lo:=hi+1;
    END LOOP;
    lo := last_key('TOR_PRODUCTS','PRODUCT_ID',n_products)+1;
    WHILE lo <= n_products LOOP
      hi := LEAST(lo+v_batch-1,n_products);
      INSERT INTO tor_products (product_id,category_id,product_name,unit_price,active_flag)
      SELECT id,1+MOD(id-1,n_categories),'Lab Product '||id,5+MOD(id*37,250000)/100,'Y'
      FROM (SELECT lo+LEVEL-1 id FROM dual CONNECT BY LEVEL <= hi-lo+1);
      checkpoint('TOR_PRODUCTS',hi,n_products);
      lo:=hi+1;
    END LOOP;
  END IF;
  IF v_stage IN ('ORDERS','ALL') THEN
    require_target('TOR_CUSTOMERS','CUSTOMER_ID',n_customers);
    require_target('TOR_CUSTOMER_PRIVATE','CUSTOMER_ID',n_customers);
    require_target('TOR_PRODUCTS','PRODUCT_ID',n_products);
    lo:=last_key('TOR_ORDERS','ORDER_ID',n_orders)+1;
    WHILE lo <= n_orders LOOP
      hi:=LEAST(lo+v_batch-1,n_orders);
      INSERT INTO tor_orders (order_id,customer_id,order_date,order_status,total_amount)
      SELECT id,1+MOD(id-1,n_customers),DATE '2024-01-01'+MOD(id,1000),
             CASE MOD(id,4) WHEN 0 THEN 'NEW' WHEN 1 THEN 'PAID' WHEN 2 THEN 'SHIPPED' ELSE 'COMPLETE' END,0
      FROM (SELECT lo+LEVEL-1 id FROM dual CONNECT BY LEVEL <= hi-lo+1);
      checkpoint('TOR_ORDERS',hi,n_orders);
      lo:=hi+1;
    END LOOP;
  END IF;
  IF v_stage IN ('ITEMS','ALL') THEN
    require_target('TOR_ORDERS','ORDER_ID',n_orders);
    require_target('TOR_PRODUCTS','PRODUCT_ID',n_products);
    v_count:=last_key('TOR_ORDER_ITEMS','ORDER_ITEM_ID',4*n_orders);
    IF MOD(v_count,4) <> 0 THEN RAISE_APPLICATION_ERROR(-20016,'Incomplete item group. Investigate.'); END IF;
    lo:=v_count/4+1;
    WHILE lo <= n_orders LOOP
      -- Batch size is measured in item rows, four items per order.
      hi:=LEAST(lo+GREATEST(1,TRUNC(v_batch/4))-1,n_orders);
      INSERT INTO tor_order_items (order_item_id,order_id,line_number,product_id,quantity,unit_price)
      SELECT (o.order_id-1)*4+l.line_number,o.order_id,l.line_number,p.product_id,
        1+MOD(o.order_id+l.line_number,5),p.unit_price
      FROM tor_orders o CROSS JOIN (SELECT LEVEL line_number FROM dual CONNECT BY LEVEL<=4) l
      JOIN tor_products p ON p.product_id=1+MOD(o.order_id*7+l.line_number-1,n_products)
      WHERE o.order_id BETWEEN lo AND hi;
      -- Insert the four lines and reconcile order totals in the same transaction.
      MERGE INTO tor_orders o USING
        (SELECT order_id,SUM(line_amount) amount FROM tor_order_items
         WHERE order_id BETWEEN lo AND hi GROUP BY order_id) x
      ON (o.order_id=x.order_id)
      WHEN MATCHED THEN UPDATE SET o.total_amount=x.amount;
      checkpoint('TOR_ORDER_ITEMS',hi*4,n_orders*4);
      lo:=hi+1;
    END LOOP;
  END IF;
  IF v_stage IN ('PAYMENTS','ALL') THEN
    require_target('TOR_ORDER_ITEMS','ORDER_ITEM_ID',4*n_orders);
    require_target('TOR_ORDERS','ORDER_ID',n_orders);
    lo:=last_key('TOR_PAYMENTS','PAYMENT_ID',n_orders)+1;
    WHILE lo <= n_orders LOOP
      hi:=LEAST(lo+v_batch-1,n_orders);
      INSERT INTO tor_payments (payment_id,order_id,payment_amount,payment_status,payment_date,payment_token,card_last_four)
      SELECT order_id,order_id,total_amount,CASE WHEN order_status='NEW' THEN 'AUTHORIZED' ELSE 'SETTLED' END,
        order_date,'TEST-TOKEN-'||order_id,TO_CHAR(MOD(order_id,10000),'FM0000')
      FROM tor_orders WHERE order_id BETWEEN lo AND hi;
      checkpoint('TOR_PAYMENTS',hi,n_orders);
      lo:=hi+1;
    END LOOP;
  END IF;
  IF v_stage IN ('AUDIT','ALL') THEN
    require_target('TOR_PAYMENTS','PAYMENT_ID',n_orders);
    lo:=last_key('TOR_AUDIT_LOG','AUDIT_ID',n_orders)+1;
    WHILE lo <= n_orders LOOP
      hi:=LEAST(lo+v_batch-1,n_orders);
      -- Every fourth row has a 16,000-character CLOB. The remainder have 500 characters.
      -- Concatenation starts with CLOBs to avoid the SQL VARCHAR2 4,000-byte boundary.
      INSERT INTO tor_audit_log (audit_id,order_id,event_type,event_date,old_status,new_status,detail_payload)
      SELECT order_id,order_id,'ORDER_CREATED',order_date,NULL,order_status,
        TO_CLOB(RPAD('Synthetic event '||order_id||' block 1 ',4000,'0123456789ABCDEF')) ||
        TO_CLOB(RPAD('Synthetic event '||order_id||' block 2 ',4000,'FEDCBA9876543210')) ||
        TO_CLOB(RPAD('Synthetic event '||order_id||' block 3 ',4000,'A1B2C3D4E5F6')) ||
        TO_CLOB(RPAD('Synthetic event '||order_id||' block 4 ',4000,'1234567890AB'))
      FROM tor_orders WHERE order_id BETWEEN lo AND hi AND MOD(order_id,4)=0;
      INSERT INTO tor_audit_log (audit_id,order_id,event_type,event_date,old_status,new_status,detail_payload)
      SELECT order_id,order_id,'ORDER_CREATED',order_date,NULL,order_status,
        TO_CLOB(RPAD('Synthetic event '||order_id||' ',500,'0123456789ABCDEF'))
      FROM tor_orders WHERE order_id BETWEEN lo AND hi AND MOD(order_id,4)<>0;
      checkpoint('TOR_AUDIT_LOG',hi,n_orders);
      lo:=hi+1;
    END LOOP;
  END IF;
  DBMS_APPLICATION_INFO.SET_MODULE(NULL,NULL);
  DBMS_OUTPUT.PUT_LINE('Stage complete. Run the capacity and data checks before continuing.');
EXCEPTION
  WHEN e_pause THEN
    DBMS_APPLICATION_INFO.SET_MODULE(NULL,NULL);
    DBMS_OUTPUT.PUT_LINE('Review capacity and rerun the same stage to resume.');
  WHEN OTHERS THEN
  ROLLBACK;
  DBMS_APPLICATION_INFO.SET_MODULE(NULL,NULL);
  RAISE;
END;
/
UNDEFINE TOR_STAGE
UNDEFINE TOR_MAX_BATCHES
UNDEFINE TOR_LOAD_CONFIRM
