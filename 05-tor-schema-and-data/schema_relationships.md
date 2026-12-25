# The Oracle Runbook - Part 5
## TOR application data model

By Syed Waheeduddin Hussaini

This is the planned logical relationship diagram for the eight tables in `03_create_tables.sql`. It describes the schema constraints and the intended baseline data, not a production customer model.

```mermaid
erDiagram
    TOR_CATEGORIES ||--o{ TOR_PRODUCTS : classifies
    TOR_CUSTOMERS ||--o| TOR_CUSTOMER_PRIVATE : has
    TOR_CUSTOMERS ||--o{ TOR_ORDERS : places
    TOR_ORDERS ||--o{ TOR_ORDER_ITEMS : contains
    TOR_PRODUCTS ||--o{ TOR_ORDER_ITEMS : appears_in
    TOR_ORDERS ||--o| TOR_PAYMENTS : has
    TOR_ORDERS ||--o{ TOR_AUDIT_LOG : records

    TOR_CATEGORIES {
        NUMBER category_id PK
        VARCHAR2 category_name UK
    }
    TOR_CUSTOMERS {
        NUMBER customer_id PK
        VARCHAR2 first_name
        VARCHAR2 last_name
        VARCHAR2 customer_category
        VARCHAR2 risk_level
        DATE created_on
    }
    TOR_CUSTOMER_PRIVATE {
        NUMBER customer_id PK, FK
        DATE date_of_birth
        VARCHAR2 national_id UK
        VARCHAR2 passport_number
        VARCHAR2 email UK
        VARCHAR2 mobile_number
        VARCHAR2 address_line
        VARCHAR2 city
        VARCHAR2 country
        NUMBER annual_income
        VARCHAR2 account_number
    }
    TOR_PRODUCTS {
        NUMBER product_id PK
        NUMBER category_id FK
        VARCHAR2 product_name
        NUMBER unit_price
        CHAR active_flag
    }
    TOR_ORDERS {
        NUMBER order_id PK
        NUMBER customer_id FK
        DATE order_date
        VARCHAR2 order_status
        NUMBER total_amount
    }
    TOR_ORDER_ITEMS {
        NUMBER order_item_id PK
        NUMBER order_id FK
        NUMBER line_number
        NUMBER product_id FK
        NUMBER quantity
        NUMBER unit_price
        NUMBER line_amount "virtual column"
    }
    TOR_PAYMENTS {
        NUMBER payment_id PK
        NUMBER order_id FK, UK
        NUMBER payment_amount
        VARCHAR2 payment_status
        DATE payment_date
        VARCHAR2 payment_token
        VARCHAR2 card_last_four
    }
    TOR_AUDIT_LOG {
        NUMBER audit_id PK
        NUMBER order_id FK
        VARCHAR2 event_type
        DATE event_date
        VARCHAR2 old_status
        VARCHAR2 new_status
        CLOB detail_payload
    }
```

The order-item pair (order_id, line_number) is also unique. The loader generates exactly four lines, one payment and one creation audit event per baseline order, and one private row per customer. Foreign keys and unique constraints enforce referential integrity and upper cardinality limits, but do not enforce those exact minimum counts. The validation script checks the generated baseline.

All data segments use TOR. Conventional index segments use TOR_INDEX. SecureFiles CLOB storage and its Oracle-managed internal LOB index remain in TOR. Reporting views and materialized views summarize order and category sales without altering the core relationships.
