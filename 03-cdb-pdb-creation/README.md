# Part 3 - CDB and PDB Creation

> Configure the Oracle Net listener, create the database and establish the first database baseline.

This section accompanies **The Oracle Runbook - Part 3** and continues from the software-only Oracle Home prepared in [Part 2](../02-oracle-installation/).

---

## Database creation baseline

| Item | Value |
| --- | --- |
| **Hostname** | `ora19lab01.lab.local` |
| **Operating system** | Oracle Linux 8.10 |
| **Oracle Base** | `/u01/app/oracle` |
| **Oracle Home** | `/u01/app/oracle/product/19.0.0/dbhome_1` |
| **Database version at this checkpoint** | 19.3.0.0.0 |
| **Global database name** | `LABCDB.lab.local` |
| **Oracle SID** | `LABCDB` |
| **PDB** | `LABPDB1` |
| **Listener** | `LISTENER`, TCP 1521 |
| **Storage** | Filesystem, Oracle Managed Files (OMF) |
| **Datafile filesystem** | `/oradata` |
| **Fast Recovery Area** | `/fra`, 70 GB configured |
| **Archive mode** | ARCHIVELOG |
| **Character sets** | AL32UTF8, AL16UTF16 |
| **Memory configuration** | ASMM, SGA 3 GB, PGA aggregate target 2 GB |
| **Undo configuration** | Local undo |

---

## Database creation notes

The article documents NETCA listener configuration followed by DBCA Advanced configuration for a single-instance container database with one user-created PDB. It covers OMF, separate data and recovery filesystems, control file and redo log multiplexing, ARCHIVELOG mode, memory and character set choices, and the database creation summary.

> **Lab note**
>
> This is the historical 19.3 checkpoint before applying the 19.32 Release Update in Part 4. It is not a production installation recommendation for Oracle Linux 8.10. Follow current Oracle certification and Release Update requirements. The original DBCA response file and credentials are not published.

---

## Post-creation validation

Run these read-only checks as the Oracle software owner on the lab VM. Confirm that the intended Oracle Home and SID are selected before connecting.

```bash
echo "$ORACLE_HOME"
echo "$ORACLE_SID"
cat /etc/oratab
ps -ef | grep '[p]mon'
df -hT /u01 /oradata /fra
"$ORACLE_HOME/bin/lsnrctl" status LISTENER
"$ORACLE_HOME/bin/sqlplus" / as sysdba
```

Run the following SQL*Plus checks from CDB$ROOT against the intended running database.

```sql
SET LINES 200 PAGES 100
COLUMN NAME FORMAT A25
COLUMN OPEN_MODE FORMAT A15
COLUMN DATABASE_ROLE FORMAT A20

SHOW CON_NAME
SELECT name, open_mode, database_role, log_mode, cdb FROM v$database;
SHOW PDBS
SELECT con_name, state FROM dba_pdb_saved_states ORDER BY con_name;
SHOW PARAMETER db_create_file_dest
SHOW PARAMETER db_recovery_file_dest
SHOW PARAMETER db_recovery_file_dest_size

COLUMN NAME FORMAT A100
SELECT name FROM v$controlfile;

COLUMN MEMBER FORMAT A100
SELECT l.group#, ROUND(l.bytes/1024/1024) AS size_mb, f.member
FROM v$log l JOIN v$logfile f ON l.group# = f.group#
ORDER BY l.group#, f.member;

SELECT property_name, property_value
FROM database_properties
WHERE property_name = 'LOCAL_UNDO_ENABLED';

SELECT parameter, value
FROM nls_database_parameters
WHERE parameter IN ('NLS_CHARACTERSET','NLS_NCHAR_CHARACTERSET')
ORDER BY parameter;
```

The original checkpoint showed LABCDB open READ WRITE in the PRIMARY role, LABPDB1 open READ WRITE with its state saved, PDB$SEED open READ ONLY, ARCHIVELOG enabled, two control files and three 200 MB redo groups with two members each. The listener showed the database services registered. This registration check does not establish remote client connectivity.

---

## Pre-patching baseline

Capture the binary and database component baselines before applying a Release Update.

```bash
"$ORACLE_HOME/bin/sqlplus" -v
"$ORACLE_HOME/OPatch/opatch" version
"$ORACLE_HOME/OPatch/opatch" lspatches
```

```sql
SET LINES 200 PAGES 100
COLUMN COMP_NAME FORMAT A45
COLUMN VERSION FORMAT A18
COLUMN STATUS FORMAT A12
SELECT comp_name, version, status FROM dba_registry ORDER BY comp_name;

SELECT owner, COUNT(*) AS invalid_count
FROM dba_objects
WHERE status = 'INVALID'
GROUP BY owner
ORDER BY owner;

COLUMN ACTION FORMAT A10
SELECT patch_id, action, status, action_time
FROM dba_registry_sqlpatch
ORDER BY action_time;
```

These SQL checks reflect the connected container. Validate the relevant PDBs as well when establishing a complete CDB patch baseline.

The original Oracle Home inventory recorded OPatch 12.2.0.1.17, Database Release Update patch 29517242 and OCW Release Update patch 29585399. The output will differ after later patching.

---

## Published article

### The Oracle Runbook - Part 3

**Creating an Oracle 19c CDB and PDB with DBCA on Oracle Linux 8.10**

[Read the article on Medium](https://medium.com/@sydwaheed/creating-an-oracle-19c-cdb-and-pdb-with-dbca-on-oracle-linux-8-10-f11e0d36ae8e)

---

## Next in The Oracle Runbook

[Part 4 - Oracle Database 19c Release Update Patching](../04-ru-patching/)
