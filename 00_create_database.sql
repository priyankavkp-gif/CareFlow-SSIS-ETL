/* =====================================================================
   CareFlow: Healthcare Data Warehouse with SSIS
   00_create_database.sql
   Creates the CareFlow_DW database and its three schemas.
     stg = raw staging (text columns, exactly as the files arrive)
     dw  = cleaned star schema (dimensions and facts)
     etl = batch logging, error rows and watermarks
   Target: SQL Server 2019 or later (Developer edition is fine).
   ===================================================================== */
USE master;
GO
IF DB_ID(N'CareFlow_DW') IS NULL
BEGIN
    CREATE DATABASE CareFlow_DW;
END
GO
ALTER DATABASE CareFlow_DW SET RECOVERY SIMPLE;   -- portfolio / dev setting
GO
USE CareFlow_DW;
GO
IF SCHEMA_ID(N'stg') IS NULL EXEC (N'CREATE SCHEMA stg AUTHORIZATION dbo;');
IF SCHEMA_ID(N'dw')  IS NULL EXEC (N'CREATE SCHEMA dw  AUTHORIZATION dbo;');
IF SCHEMA_ID(N'etl') IS NULL EXEC (N'CREATE SCHEMA etl AUTHORIZATION dbo;');
GO
