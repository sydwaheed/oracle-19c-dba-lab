# Part 4 - Oracle Database 19c Release Update Patching

> Apply the 19.32 Database Release Update to the existing 19.3 Oracle Home and validate both the binary and SQL patch inventories.

This section accompanies **The Oracle Runbook - Part 4** and continues from the pre-patching database baseline established in [Part 3](../03-cdb-pdb-creation/).

---

## Patching baseline

| Item | Value |
| --- | --- |
| **Hostname** | `ora19lab01.lab.local` |
| **Operating system** | Oracle Linux 8.10 |
| **Oracle Base** | `/u01/app/oracle` |
| **Oracle Home** | `/u01/app/oracle/product/19.0.0/dbhome_1` |
| **Database** | `LABCDB` |
| **PDB** | `LABPDB1` |
| **Listener** | `LISTENER`, TCP 1521 |
| **Starting version** | 19.3.0.0.0 |
| **Target version** | 19.32.0.0.0 |
| **Database RU** | 39472050 (19.32.0.0.260721) |
| **OPatch** | 12.2.0.1.17 to 12.2.0.1.53 |

---

## Patching notes

The activity was performed on 6–7 October 2026 in the single-instance VirtualBox lab.

- Patch archives were staged and transfer integrity checked using SHA-256.
- The database and listener were shut down cleanly before the powered-off VM snapshot was created.
- OPatch was updated and the database RU was extracted into the staging directory.
- The conflict, system space and active files/executables prerequisite checks passed.
- RU 39472050 was applied in place to the Oracle Home. The earlier subset patch 29517242 was superseded.
- The listener and database were started, and the binary version was checked separately from the SQL patch registry.
- Datapatch sanity checks reported warnings for dictionary statistics and scheduled jobs. These warnings are retained in the article rather than represented as remediated.
- Datapatch completed successfully for CDB$ROOT, PDB$SEED and LABPDB1.
- Recompilation was performed with `catcon.pl` and `utlrp.sql`, followed by component, invalid-object, PDB and listener validation.

> **Lab note**
>
> This is a historical in-place patching exercise, not a recommendation to deploy 19.3 on Oracle Linux 8.10 or to select a particular RU for production. Review current Oracle certification, the exact patch README, the maintenance window and tested recovery arrangements before patching. The VM snapshot is a lab rollback checkpoint, not a substitute for a database backup. Snapshot restoration was not tested during this activity.

---

## Binary patch and listener validation

Run the following read-only commands as the Oracle software owner after confirming the intended Oracle Home and SID.

```bash
echo "$ORACLE_HOME"
echo "$ORACLE_SID"
"$ORACLE_HOME/OPatch/opatch" version
"$ORACLE_HOME/OPatch/opatch" lspatches
"$ORACLE_HOME/OPatch/opatch" lsinventory
"$ORACLE_HOME/bin/sqlplus" -v
"$ORACLE_HOME/bin/lsnrctl" status LISTENER
"$ORACLE_HOME/bin/lsnrctl" services LISTENER
```

The final binary inventory showed OPatch 12.2.0.1.53 and Database RU 39472050. The OCW Release Update entry 29585399 remained at 19.3.0.0.0 in this Database Home. Grid Infrastructure patching was not part of the activity.

---

## Database SQL patch validation

Connect as SYSDBA to the intended database and confirm the container before running the checks.

```sql
SET LINES 250 PAGES 100
COLUMN BANNER_FULL FORMAT A100
COLUMN ACTION FORMAT A10
COLUMN STATUS FORMAT A12
COLUMN DESCRIPTION FORMAT A75

SHOW CON_NAME
SELECT banner_full FROM v$version
/
SELECT patch_id, action, status, action_time, description
FROM dba_registry_sqlpatch
ORDER BY action_time
/

COLUMN COMP_NAME FORMAT A45
COLUMN VERSION FORMAT A18
SELECT comp_name, version, status
FROM dba_registry
ORDER BY comp_name
/

SELECT owner, COUNT(*) AS invalid_count
FROM dba_objects
WHERE status = 'INVALID'
GROUP BY owner
ORDER BY owner
/

SHOW PDBS
SELECT con_name, state FROM dba_pdb_saved_states ORDER BY con_name
/
```

Run these checks in the relevant containers when validating a complete multitenant environment. The recorded root SQL patch registry showed patch 39472050 with APPLY SUCCESS, while the datapatch log separately confirmed success in all three containers. The root component registry showed Oracle RAC as OPTION OFF and the other listed components as VALID. The root invalid-object query returned no rows.

The final PDB checks showed PDB$SEED open READ ONLY and LABPDB1 open READ WRITE with its saved state OPEN. Listener services were registered and READY. This does not establish remote client or application connectivity.

---

## Published article

### The Oracle Runbook - Part 4

**Patching Oracle Database 19c from 19.3 to 19.32 on Oracle Linux 8.10**

[Read the article on Medium](https://medium.com/@sydwaheed/patching-oracle-database-19c-from-19-3-to-19-32-on-oracle-linux-8-10-f2fbe4b80e83)

---

## References

- [Oracle Database Patch Maintenance, Release 19c and Later Releases](https://docs.oracle.com/en/database/oracle/oracle-database/19/dbptc/)
- [Oracle OPatch Syntax and Commands](https://docs.oracle.com/en/enterprise-manager/cloud-control/enterprise-manager-cloud-control/13.4/optch/opatch-syntax-and-commands.html)
- [Oracle Database 19c Reference - DBA_REGISTRY_SQLPATCH](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/DBA_REGISTRY_SQLPATCH.html)
- [Oracle Database 19c Installation Guide for Linux - Recompile Invalid Objects](https://docs.oracle.com/en/database/oracle/oracle-database/19/ladbi/recompiling-all-invalid-objects.html)

No Oracle software or patch binaries are included in this repository.
