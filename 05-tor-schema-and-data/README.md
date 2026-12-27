# The Oracle Runbook - Part 5
## Creating a dedicated application schema and loading synthetic data in Oracle Database 19c

By Syed Waheeduddin Hussaini

**Status:** Draft companion scripts, pending execution and validation in the Oracle 19c lab. This is not yet a published Part 5 article.

This activity continues from Part 4, where the Oracle Database home and SQL registry were patched to 19.32. The purpose is to build a repeatable application-style dataset inside LABPDB1, then use it for later DBA exercises: backup and recovery, data growth, performance, wallet configuration, tablespace encryption and data classification.

All names and values are invented for the lab. No customer data, production credentials, actual identity numbers, bank account details or full payment card numbers are included.

## Lab configuration

| Item | Lab value |
| --- | --- |
| Host | ora19lab01.lab.local |
| Operating system | Oracle Linux 8.10 |
| VM | 4 vCPUs, 10 GB RAM |
| CDB / PDB | LABCDB / LABPDB1 |
| Oracle Home | /u01/app/oracle/product/19.0.0/dbhome_1 |
| Database version | 19.32.0.0.0 (verify at execution) |
| Filesystems | /u01 (80 GB), /oradata (120 GB), /fra (100 GB) |
| Application schema | TOR (local PDB user) |
| Default / index tablespace | TOR / TOR_INDEX |
| Temporary tablespace | TEMP |

The scripts use Oracle Managed Files. Check that the PDB's effective DB_CREATE_FILE_DEST points to /oradata before creating datafiles. Filesystem capacities above describe the original lab configuration, not currently available space.

## Storage design

| Tablespace | Initial size | Autoextend next | Maximum size | TOR quota |
| --- | ---: | ---: | ---: | ---: |
| TOR | 512 MB | 256 MB | 16 GB | 16 GB |
| TOR_INDEX | 256 MB | 128 MB | 8 GB | 8 GB |

The storage settings are configurable in 00_config.sql. These are proposed lab limits, not production sizing recommendations. Tables, MV segments and SecureFiles LOB storage are kept in TOR. PK, UK and conventional secondary indexes are explicitly placed in TOR_INDEX. Oracle manages the SecureFiles internal LOB index with its LOB segment. The database-wide default permanent tablespace is not changed.

TOR receives only the system privileges needed to create its own objects. There is no DBA role or unlimited tablespace grant.

## Data model and target scale

[View the TOR entity relationship diagram](schema_relationships.md) for all eight tables, foreign keys and baseline cardinalities.

| Table | 1% smoke test | 100% baseline |
| --- | ---: | ---: |
| TOR_CATEGORIES | 50 | 50 |
| TOR_CUSTOMERS | 1,000 | 100,000 |
| TOR_CUSTOMER_PRIVATE | 1,000 | 100,000 |
| TOR_PRODUCTS | 100 | 10,000 |
| TOR_ORDERS | 10,000 | 1,000,000 |
| TOR_ORDER_ITEMS | 40,000 | 4,000,000 |
| TOR_PAYMENTS | 10,000 | 1,000,000 |
| TOR_AUDIT_LOG | 10,000 | 1,000,000 |
| **Total baseline** | **72,150** | **7,210,050** |

Categories remain fixed at 50 at all scales. Every baseline order has four items, one payment and one creation audit event. Every fourth audit row has a 16,000-character payload, and the remaining baseline audit rows have 500-character payloads. At full scale this is 4.375 billion characters of synthetic ASCII payload before block, LOB and segment overhead. The resulting storage footprint must be measured, not assumed. The repeated synthetic payload patterns may compress far more than real application data.

The target is a useful multi-GB schema rather than a guaranteed 5-8 GB segment allocation. Use measured allocation, redo generation and actual filesystem space to decide if more data is needed. The columns and comments in TOR_CUSTOMER_PRIVATE and TOR_PAYMENTS are intended for future classification, TSDP and protection exercises. No encryption, wallet, redaction or TSDP policy is applied in this part.

## Script execution order

Run from the directory containing these scripts using SQL*Plus. The CDB and PDB identifiers are defined in 00_config.sql. Adjust only for your own isolated lab. Do not run on a production database.

| File | Run as | Purpose |
| --- | --- | --- |
| [00_config.sql](00_config.sql) | Included | Lab identifiers, sizing and load scale |
| [00_prechecks.sql](00_prechecks.sql) | SYS, CDB root | Version, PDBs, SQL patch registry, ARCHIVELOG and FRA |
| [00_pdb_prechecks.sql](00_pdb_prechecks.sql) | SYS, LABPDB1 | PDB, OMF, existing users and storage |
| [01_create_tablespaces.sql](01_create_tablespaces.sql) | SYS, LABPDB1 | Dedicated data and index tablespaces |
| [02_create_tor_schema.sql](02_create_tor_schema.sql) | SYS, LABPDB1 | Local account, minimal grants and quotas |
| [03_create_tables.sql](03_create_tables.sql) | TOR, LABPDB1 | Eight business tables and constraints |
| [04_generate_sample_data.sql](04_generate_sample_data.sql) | TOR, LABPDB1 | Configurable staged, committed data generation |
| [05_create_indexes.sql](05_create_indexes.sql) | TOR, LABPDB1 | Secondary indexes |
| [06_create_views_and_mv.sql](06_create_views_and_mv.sql) | TOR, LABPDB1 | Two reporting views and two on-demand MVs |
| [07_create_plsql_objects.sql](07_create_plsql_objects.sql) | TOR, LABPDB1 | Sequences, function, procedure, trigger, package |
| [08_gather_statistics.sql](08_gather_statistics.sql) | TOR, LABPDB1 | Optimizer statistics |
| [09_validate_schema.sql](09_validate_schema.sql) | TOR, LABPDB1 | Exact counts, reconciliation and object checks |
| [10_generate_workload.sql](10_generate_workload.sql) | TOR, LABPDB1 | Optional bounded DML demonstration and MV refresh |
| [11_admin_validation.sql](11_admin_validation.sql) | SYS, LABPDB1 | Final privileges, quotas, files and object placement |
| [12_monitor_load.sql](12_monitor_load.sql) | SYS, LABPDB1 | Monitor load sessions and cumulative session redo |
| [13_storage_checkpoint.sql](13_storage_checkpoint.sql) | SYS, LABPDB1 | PDB file size, TOR segment allocation and free extents |
| [14_redo_fra_checkpoint.sql](14_redo_fra_checkpoint.sql) | SYS, CDB root | Cumulative redo counters and FRA checkpoints |
| [15_archive_interval.sql](15_archive_interval.sql) | SYS, CDB root | Deduplicated archived redo over a selected interval |
| [16_compare_query_plan.sql](16_compare_query_plan.sql) | TOR, LABPDB1 | Repeat the same lookup and explain plan before/after indexing |
| [17_classification_inventory.sql](17_classification_inventory.sql) | TOR, LABPDB1 | Metadata-only inventory of proposed sensitive-column candidates |
| [run_all.sql](run_all.sql) | TOR, LABPDB1 | Optional post-load driver for scripts 05-09 |

### Before running

1. Confirm the correct VM and Oracle environment. Check filesystem capacity, not just the virtual disk size.
   ```bash
   hostname -f
   df -hT /u01 /oradata /fra
   free -h
   ps -ef | grep '[p]mon'
   lsnrctl status
   sqlplus -v
   $ORACLE_HOME/OPatch/opatch lspatches
   ```
2. As the Oracle OS user, connect with `sqlplus / as sysdba`. Run `@00_prechecks.sql` in CDB$ROOT. Check that LABPDB1 is open READ WRITE and that FRA headroom is sufficient. Do not start, stop or change any database here without reviewing its current state.
3. Switch to the PDB with `ALTER SESSION SET CONTAINER=LABPDB1;` and run `@00_pdb_prechecks.sql`. Review every result. Take an appropriate recoverable lab checkpoint before modifying the database.
4. Run script 13 in LABPDB1 and script 14 in CDB$ROOT to record the initial allocation and recovery state. Capture filesystem free space too. Keep the output separately from the public script directory. Return to LABPDB1.
5. Run scripts 01 and 02 one at a time. Script 11 can also be run as SYS in LABPDB1 for read-only account, quota and role validation after script 02. Script 02 asks for the password without displaying typed input. Use a strong lab-only password without double quotes, whitespace or ampersands. Keep echo, verification and spooling disabled. Review a failed CREATE USER privately before taking screenshots.

### Load the data

Use the existing PDB service. Start SQL*Plus from Linux with `sqlplus /nolog`. At the SQL*Plus prompt, use `CONNECT TOR@"ora19lab01.lab.local:1521/labpdb1.lab.local"` if that is the verified service, and enter the password at the prompt. Use the actual service name shown by the listener when it differs. Never put the password on a command line. Quote the Easy Connect identifier when omitting the password, as shown. Confirm `SHOW USER` and `SHOW CON_NAME` before running owner scripts.

Run script 03 once. Capture script 13 in the PDB after object creation and script 14 in the CDB root immediately before loading. Then run script 04 separately for each stage in this exact order:

1. DIMENSIONS
2. ORDERS
3. ITEMS
4. PAYMENTS
5. AUDIT

The default is 1% and 5,000 rows per batch. The item stage commits whole groups of four lines and updates the corresponding order totals in the same transaction. A scale of 100 targets the full baseline. Expand only after reviewing measured storage and recovery-area usage, and before creating the secondary indexes, MVs or workload routines. Expanding an existing smoke dataset preserves its original order-to-customer and item-to-product assignments, so the data relationships remain valid even if the exact distribution differs from a fresh 100% load.

After the smoke load, capture script 13 and script 14 again and review OS capacity. Repeat the measurements after the full baseline load. Preserve the server timestamps and instance startup time. Script 15 reports recorded archived sequences completed between the timestamps you choose.

The loader uses conventional logged inserts and bounded commits. ARCHIVELOG activity may increase substantially, especially during the audit CLOB stage. Keep a separate SYS session for monitoring. Review the FRA and OS free space before, during and after each stage. Use the maximum-batches prompt to load a large stage in smaller passes. Do not delete archive logs or change log mode to make the load fit. RMAN setup is a separate activity.

If interrupted, uncommitted rows are rolled back. Committed rows remain. Resume the same stage at the same scale after checking the error and storage capacity. The loader checks contiguous keys and preceding stages before inserting. It refuses a reduced scale or existing workload objects. Do not run concurrent loaders or manually modify generated keys. The ALL mode is optional and should not be used for the full lab until the individual stages have been validated.

### Build and validate

For the detailed Part 5 activity, use the following order after full baseline loading:

1. Run 08 to gather initial statistics and then 16 to capture the pre-index query plan and result. Run the plan script in a fresh TOR session without pending work.
2. Run 05 to create secondary indexes, then 08 again and 16 again in a fresh TOR session to capture the post-index plan using the same query and data.
3. Run 06 and 07 to create reporting and PL/SQL objects, then 08 and 09 for final statistics and validation.
4. Run 17 to inventory the potential sensitive columns using only dictionary metadata, and 13 to measure the final segment allocation.
5. Run the optional workload demonstration, followed by validation and final checkpoints.

The optional run_all.sql runs only scripts 05-09 on a fresh baseline. It bypasses the staged before/after query-plan evidence and is not the recommended route for this detailed walkthrough. It does not create the user, load data or launch the DML demonstration.

The workload demonstration is optional. Script 10 changes up to 100 existing NEW orders to PAID, updates associated payments, records status transitions via a trigger and inserts and removes ten newly generated demo orders. It commits the DML and then refreshes the reporting MVs separately. Baseline counts remain unchanged, except that audit status-change events are additional rows. If MV refresh fails after the DML commits, correct the refresh issue and execute TOR_REFRESH_REPORTS separately instead of repeating the demo. Run script 09 again and script 11 as SYS in LABPDB1.

DDL commits implicitly in Oracle. Scripts that create objects are intentionally not destructive or blindly rerunnable. If one fails partway, inspect the existing objects, identify the failed statement and continue from the appropriate point under DBA supervision. There are no DROP statements or automatic cleanup scripts.

## Additional DBA evidence

| Activity | Capture and interpretation |
| --- | --- |
| Schema relationships | Review the [logical diagram](schema_relationships.md) against the implemented constraints. |
| Storage growth | Compare script 13 at pre-provisioning, after tablespaces/tables, smoke load, full load and final index/reporting stages. PDB file allocation is not the same as schema segment allocation or used data bytes. |
| Execution plan | Compare script 16 before and after script 05, with current statistics at both checkpoints. Capture access paths, predicates and estimated cost. A different plan is not a guaranteed speedup, and the explained plan is not the actual cursor plan. |
| Redo and archives | Compare script 14 redo size values for the same DBID, instance startup time and CON_ID. Report the difference in bytes or MiB. Script 15 counts distinct recorded local archived sequences in an explicit interval within the current incarnation. It excludes redo not yet archived. Both reports can include background and other database activity. Archive logical volume is different from physical FRA usage. No log switch or deletion is performed. |
| Sensitive columns | Script 17 lists proposed synthetic-data classification candidates and reports dictionary data types, lengths and comments. It does not read values, apply classification policies, alter column comments or activate TSDP. |

No AWR, ASH, SQL Monitor, tuning advisor or other management-pack tooling is required for the explained-plan comparison. All measurements are to be recorded during lab execution rather than stated as expected results.

## DBA takeaways

- Set application schema defaults and storage quotas correctly before creating objects rather than moving application segments out of USERS later.
- Separate the conventional index segments deliberately and verify actual segment placement.
- Generate valid related data, not independent random rows. Validate counts and reconcile business totals.
- Check available filesystem and FRA space throughout large logged loads.
- Keep schema setup, data loading, statistics, workload and final verification separate so each stage can be reviewed.
- Prepare the dataset for later recovery and security exercises, but do not configure those features in this activity.

## Evidence for the article

The shared SQL*Plus configuration resets inherited column definitions. Each report sets appropriate text and numeric widths, including wide redo counters, to keep output legible.

Capture the prechecks, tablespace creation, user and privilege validation, table definitions, staged load results, actual segment allocation, indexes, reporting views and MVs, compiled objects, statistics, workload output, exact row counts and final DBA validation. Include before/after storage checkpoints, redo and FRA snapshots, the archive interval, the pre/post explained plans, the relationship diagram and classification inventory. Capture only actual execution results. Do not include passwords, public IPs or sensitive connection details.

## References

- [Oracle Database 19c SQL Language Reference](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/)
- [CREATE TABLESPACE](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/CREATE-TABLESPACE.html)
- [CREATE USER](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/CREATE-USER.html)
- [CREATE MATERIALIZED VIEW](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/CREATE-MATERIALIZED-VIEW.html)
- [Oracle Database PL/SQL Packages and Types Reference](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/)
- [DBMS_XPLAN](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_XPLAN.html)
- [V$ARCHIVED_LOG](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/V-ARCHIVED_LOG.html)
- [The Oracle Runbook - Part 4](https://medium.com/@sydwaheed/patching-oracle-database-19c-from-19-3-to-19-32-on-oracle-linux-8-10-f2fbe4b80e83)
