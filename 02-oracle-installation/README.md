# Part 2 - Oracle Database 19c Installation

> Install and validate the Oracle Home before creating the database.

This section accompanies **The Oracle Runbook - Part 2** and continues from the server foundation prepared in [Part 1](../01-lab-foundation/).

---

## Installation baseline

| Item | Value |
| --- | --- |
| **Hostname** | `ora19lab01.lab.local` |
| **Operating system** | Oracle Linux 8.10 |
| **Base software** | Oracle Database 19c 19.3 |
| **Edition** | Enterprise Edition |
| **Installation type** | Software only, single instance |
| **Oracle Base** | `/u01/app/oracle` |
| **Oracle Home** | `/u01/app/oracle/product/19.0.0/dbhome_1` |
| **Central inventory** | `/u01/app/oraInventory` |

---

## Installation notes

The article covers Oracle Universal Installer, the installation choices, prerequisite checks, the INS-08101 issue, manual root script execution, and Oracle Home validation.

The lab separates base software installation, database creation, and Release Update patching for learning purposes.

> **Lab note**
>
> The historical 19.3 installation is not a supported production installation recommendation for Oracle Linux 8.10 and UEK 7. Follow current Oracle certification and Release Update requirements. Oracle documents the use of CV_ASSUME_DISTID=OL7 in its RU-based installation procedure. The compat-libcap1 prerequisite exception is specific to the documented known issue (Bug 29772579), not a reason to ignore unrelated prerequisite failures.

---

## Post-installation validation

Run the following read-only checks as the Oracle software owner after completing the installer and required root scripts.

```bash
source ../01-lab-foundation/oracle-env.sh
id
echo "$ORACLE_BASE"
echo "$ORACLE_HOME"
cat /etc/oraInst.loc
ls -ld "$ORACLE_HOME" /u01/app/oraInventory
"$ORACLE_HOME/bin/sqlplus" -v
"$ORACLE_HOME/OPatch/opatch" version
"$ORACLE_HOME/OPatch/opatch" lsinventory
"$ORACLE_HOME/OPatch/opatch" lspatches
```

Run these commands from the Part 2 directory. At the original Part 2 checkpoint, the Oracle Home contained the 19.3 base software. Results will differ if a Release Update has since been applied.

The Oracle Home is ready for the next stage once the software installation and inventory have been validated. Listener configuration and database creation are outside the scope of this part.

---

## Published article

### The Oracle Runbook - Part 2

**Installing Oracle Database 19c Software on Oracle Linux 8.10**

[Read the article on Medium](https://medium.com/@sydwaheed/installing-oracle-database-19c-software-on-oracle-linux-8-10-e7ce15981854)

---

## References

- [Oracle Database 19c Installation Guide for Linux](https://docs.oracle.com/en/database/oracle/oracle-database/19/ladbi/)
- [Installing Oracle Database 19c on Oracle Linux 8 and Red Hat Enterprise Linux 8](https://docs.oracle.com/en/database/oracle/oracle-database/19/rnrdm/installing-oracle-database-19c-oracle-linux-8-and-red-hat-enterprise-linux-8.html)
- [Known issues and bugs for Oracle Linux 8 and Red Hat Enterprise Linux 8](https://docs.oracle.com/en/database/oracle/oracle-database/19/rnrdm/known-issues-and-bugs-oracle-linux-8-and-red-hat-enterprise-linux-8.html)

---

## Next in The Oracle Runbook

[Part 3 - Listener, CDB and PDB Creation](../03-cdb-pdb-creation/)
