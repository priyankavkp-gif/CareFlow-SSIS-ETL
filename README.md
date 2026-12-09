# CareFlow-SSIS-ETL
SSIS ETL pipeline that loads healthcare CSV files (patients, providers, encounters, claims, diagnoses) into a SQL Server data warehouse — staging, cleansed dimensions and fact tables, with batch tracking, deduplication and data-quality rules.

## Status
🚧 In progress

- [x] Staging load (9 source files → `stg` tables)
- [x] Batch logging (`etl.BatchLog`)
- [x] Dimensions: Facility, Department, Provider, Patient
- [ ] Dimensions: Payer, ICD10, Date
- [ ] Facts: Encounter, Claim, Diagnosis

## Tech
SQL Server 2019 (LocalDB) · SSIS (Visual Studio) · T-SQL

## Packages
| Package | Purpose |
|---|---|
| MasterPkg | Starts a batch, runs the other packages in order, ends the batch |
| STG_Load | Loads CSV files into staging tables |
| DW_LoadDimensionTables | Cleans and loads dimension tables |
