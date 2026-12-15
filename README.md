# CareFlow Healthcare Data Warehouse (SSIS + SQL Server)

An end-to-end ETL pipeline that loads healthcare source files (patients, providers, encounters, claims, diagnoses) into a SQL Server star schema using SSIS. It includes batch tracking, rerun-safe loads, data cleansing, Unknown-member handling and a data-quality error log.

> All data in this project is **synthetic** (fictional names, `example.com` emails, fictional payers). No real patient data is used.

---

## Tech stack

- **SQL Server 2019** (LocalDB) and T-SQL
- **SSIS** (SQL Server Integration Services) in Visual Studio
- **SSMS** for profiling, views and scripts

---

## Architecture

```
CSV files ──► Staging (stg.*) ──► Dimensions (dw.Dim*) ──► Facts (dw.Fact*)
                  │                       │                       │
                  └──────── Batch tracking (etl.BatchLog) ────────┘
                                          │
                             Data-quality log (etl.ErrorRow)
```

| Layer | Schema | Behaviour on each run |
|---|---|---|
| Staging | `stg` | Truncated and reloaded from the files |
| Dimensions | `dw` | New rows inserted; existing rows kept (stable surrogate keys) |
| Facts | `dw` | New rows inserted; already-loaded rows skipped |
| ETL control | `etl` | Batch log, error log, data-quality rules |

---

## Star schema
```mermaid
erDiagram
    FactEncounter }o--|| DimPatient  : PatientKey
    FactEncounter }o--|| DimProvider : ProviderKey
    FactEncounter }o--|| DimFacility : FacilityKey
    FactEncounter }o--|| DimDate     : AdmitDateKey
    FactClaim     }o--|| FactEncounter : EncounterKey
    FactClaim     }o--|| DimPatient  : PatientKey
    FactClaim     }o--|| DimPayer    : PayerKey
    FactClaim     }o--|| DimDate     : ClaimDateKey
    DimProvider   }o--|| DimDepartment : DepartmentKey
    DimProvider   }o--|| DimFacility   : FacilityKey
```

| Table | Rows | Grain |
|---|---|---|
| DimPatient | 2,000 | One row per patient (MRN) |
| DimProvider | 69 | One row per provider |
| DimDepartment | 12 | One row per department |
| DimFacility | 4 | One row per facility |
| DimPayer | 6 | One row per payer |
| DimICD10 | 40 | One row per diagnosis code |
| DimDate | 11,323 | One row per day, 2000–2030 |
| FactEncounter | 16,927 | One row per patient visit |
| FactClaim | 16,377 | One row per claim |

Every dimension has a **`-1` Unknown row**, so facts with a missing or unmatched reference still load and still appear in report totals.

---

## SSIS packages

| Package | Purpose |
|---|---|
| `MasterPkg` | Starts a batch, runs the packages below in order, marks the batch Succeeded or Failed |
| `STG_Load` | Loads the 9 CSV files into staging tables, stamping `BatchID` and `SourceFile` |
| `DW_LoadDimensionTables` | Loads all dimensions from cleaned staging views |
| `DW_LoadFactEncounters` | Loads FactEncounter and logs data-quality issues |
| `DW_LoadFactClaims` | Loads FactClaim and logs data-quality issues |

**Run order:** Start batch → Staging → Dimensions → FactEncounter → FactClaim → End batch.
FactClaim runs after FactEncounter because each claim looks up its `EncounterKey`.

### Load patterns used
- **Get a key:** Lookup on the dimension (Ignore failure) → Derived Column `REPLACENULL(key, -1)`
- **Rerun-safe insert:** Lookup on the target table by business key → only *No Match* rows reach the destination
- **Clean in SQL, move in SSIS:** cleaning and deduplication live in `stg.vw_*Clean` views; SSIS handles lookups, keys and loading
- **One batch ID per run:** created in `MasterPkg`, passed to each child package as a package parameter

---
## Data quality rules
Issues found by profiling the source data, and how each was handled:

| Area | Issue | Handling |
|---|---|---|
| Patients | 25 duplicate MRNs (same patient, updated record) | Keep the most recent by `LastModifiedDate` |
| Patients | Gender as `M`, `Male`, `1`, `F`, `Female`, `2` | Standardised to `M` / `F` / `U` |
| Patients | Dates as `yyyy-mm-dd` and `mm/dd/yyyy` | Both parsed to `DATE` |
| Patients | Birth date in the future | Set to NULL (cannot be guessed) |
| Patients | Phone numbers in 4 formats | Standardised to `(217)-404-3267` |
| Patients | Lower-case names, email missing `@` | First letter capitalised; `@` restored before the known domain |
| Providers | 3 NPIs missing or not 10 digits | Flagged in `NPIStatus` (Valid / Invalid / Missing) |
| Encounters | 97 encounters with an MRN not in the patient file | Loaded with `PatientKey = -1`, logged |
| Encounters | 46 encounters with placeholder provider `PRV9999` | Loaded with `ProviderKey = -1`, logged |
| Encounters | 51 encounters discharged before admission | Length of stay set to NULL, logged |
| Encounters | 6 encounters with no discharge disposition | Set to `Unknown` |
| Claims | Amounts like `"$24,842.24"` split at the comma, shifting columns | Fixed with a text qualifier on the flat file connection |
| Claims | Amounts stored with `$` and `,` | Stripped and converted to `DECIMAL(12,2)` |
| Claims | 12 duplicate claims | One copy kept, duplicates logged |
| ICD-10 | Descriptions containing commas split across columns | Fixed with a text qualifier |

Every adjustment that changes or defaults a value is recorded in **`etl.ErrorRow`** with the batch, source table, business key, rule code, severity and original value:

```sql
SELECT RuleCode, COUNT(*) AS Issues
FROM etl.ErrorRow
GROUP BY RuleCode;
```

---
## How to run
1. Create the `CareFlow_DW` database and run the scripts in `Database/` (schemas, tables, views, Unknown rows, DimDate).
2. Put the source CSV files in the input folder set by the `InputFolder` parameter (default `C:\SSIS_CareFlow\Inbound\Full\`).
3. Open the solution in Visual Studio with the SSIS extension installed.
4. Run `MasterPkg.dtsx`.
5. Check the run:
   ```sql
   SELECT TOP 1 * FROM etl.BatchLog ORDER BY BatchID DESC;
   SELECT COUNT(*) FROM dw.FactEncounter;
   SELECT COUNT(*) FROM dw.FactClaim;
   ```
Running `MasterPkg` a second time inserts **0 new rows**: the loads are rerun-safe.
---
## Status
- [x] Staging load (9 files) with batch tracking
- [x] Dimensions: Patient, Provider, Department, Facility, Payer, ICD10, Date
- [x] FactEncounter with data-quality logging
- [x] FactClaim with data-quality logging
- [ ] FactEncounterDiagnosis
- [ ] Foreach Loop enhancements (dynamic staging truncate, incremental file load and archive, row-count audit)
- [ ] Power BI report

---
## Repository structure
```
CareFlow_Packages/     SSIS project and packages (.dtsx)
Database/              SQL scripts: tables, views, Unknown rows, DimDate
SampleData/            Small synthetic sample of the source files
```
