/* =====================================================================
   02_staging_tables.sql
   One staging table per source file. Every source column is text, so
   SSIS never fails on a bad value: all typing and cleansing happens in
   the stored procedures. Column names match the CSV headers exactly,
   so the SSIS Flat File -> OLE DB Destination mappings are automatic.
   Each row also gets StgRowID, BatchID and SourceFile for lineage.
   ===================================================================== */
USE CareFlow_DW;
GO
DROP TABLE IF EXISTS stg.Patient, stg.Provider, stg.Encounter, stg.Diagnosis, stg.Claim,
                     stg.Facility, stg.Department, stg.Payer, stg.ICD10Code;
GO
CREATE TABLE stg.Facility (
    StgRowID INT IDENTITY(1,1) PRIMARY KEY, 
    BatchID INT NOT NULL, 
    SourceFile NVARCHAR(260) NULL,
    FacilityID NVARCHAR(20), 
    FacilityName NVARCHAR(200), 
    City NVARCHAR(100), 
    State NVARCHAR(20),
    FacilityType NVARCHAR(50), 
    BedCount NVARCHAR(20)
);
CREATE TABLE stg.Department (
    StgRowID INT IDENTITY(1,1) PRIMARY KEY, 
    BatchID INT NOT NULL, 
    SourceFile NVARCHAR(260) NULL,
    DepartmentID NVARCHAR(20), 
    DepartmentName NVARCHAR(100)
);
CREATE TABLE stg.Payer (
    StgRowID INT IDENTITY(1,1) PRIMARY KEY, 
    BatchID INT NOT NULL, 
    SourceFile NVARCHAR(260) NULL,
    PayerID NVARCHAR(20), 
    PayerName NVARCHAR(100), 
    PayerType NVARCHAR(50)
);
CREATE TABLE stg.ICD10Code (
    StgRowID INT IDENTITY(1,1) PRIMARY KEY, 
    BatchID INT NOT NULL, 
    SourceFile NVARCHAR(260) NULL,
    ICD10Code NVARCHAR(20), 
    Description NVARCHAR(300), 
    Category NVARCHAR(100)
);
CREATE TABLE stg.Provider (
    StgRowID INT IDENTITY(1,1) PRIMARY KEY, 
    BatchID INT NOT NULL, 
    SourceFile NVARCHAR(260) NULL,
    ProviderID NVARCHAR(20), 
    NPI NVARCHAR(20), 
    FirstName NVARCHAR(100), 
    LastName NVARCHAR(100),
    Credential NVARCHAR(20), 
    Specialty NVARCHAR(100), 
    DepartmentID NVARCHAR(20),
    PrimaryFacilityID NVARCHAR(20), 
    HireDate NVARCHAR(30), 
    Status NVARCHAR(20)
);
CREATE TABLE stg.Patient (
    StgRowID INT IDENTITY(1,1) PRIMARY KEY, 
    BatchID INT NOT NULL, 
    SourceFile NVARCHAR(260) NULL,
    MRN NVARCHAR(20), 
    FirstName NVARCHAR(100), 
    LastName NVARCHAR(100), 
    DateOfBirth NVARCHAR(30),
    Gender NVARCHAR(20), 
    AddressLine1 NVARCHAR(200), 
    City NVARCHAR(100), 
    State NVARCHAR(20),
    ZipCode NVARCHAR(20), 
    Phone NVARCHAR(30), 
    Email NVARCHAR(200), 
    PrimaryPayerID NVARCHAR(20),
    MemberID NVARCHAR(30), 
    LastModifiedDate NVARCHAR(30)
);
CREATE TABLE stg.Encounter (
    StgRowID INT IDENTITY(1,1) PRIMARY KEY, 
    BatchID INT NOT NULL, 
    SourceFile NVARCHAR(260) NULL,
    EncounterID NVARCHAR(20), 
    MRN NVARCHAR(20), 
    AttendingProviderID NVARCHAR(20), 
    FacilityID NVARCHAR(20),
    EncounterType NVARCHAR(30), 
    AdmitSource NVARCHAR(50), 
    AdmitDateTime NVARCHAR(30),
    DischargeDateTime NVARCHAR(30), 
    DischargeDisposition NVARCHAR(50), 
    TotalCharges NVARCHAR(30),
    LastModifiedDate NVARCHAR(30)
);
CREATE TABLE stg.Diagnosis (
    StgRowID INT IDENTITY(1,1) PRIMARY KEY, 
    BatchID INT NOT NULL, 
    SourceFile NVARCHAR(260) NULL,
    EncounterID NVARCHAR(20), 
    DiagnosisSequence NVARCHAR(10), 
    ICD10Code NVARCHAR(20), 
    IsPrimary NVARCHAR(5)
);
CREATE TABLE stg.Claim (
    StgRowID INT IDENTITY(1,1) PRIMARY KEY, 
    BatchID INT NOT NULL, 
    SourceFile NVARCHAR(260) NULL,
    ClaimID NVARCHAR(20), 
    EncounterID NVARCHAR(20), 
    PayerID NVARCHAR(20), 
    ClaimDate NVARCHAR(30),
    BilledAmount NVARCHAR(30), 
    AllowedAmount NVARCHAR(30), 
    PaidAmount NVARCHAR(30),
    ClaimStatus NVARCHAR(30), 
    DenialReason NVARCHAR(200)
);
GO
CREATE INDEX IX_stgPatient_Batch_MRN     ON stg.Patient   (BatchID, MRN);
CREATE INDEX IX_stgEncounter_Batch_ID    ON stg.Encounter (BatchID, EncounterID);
CREATE INDEX IX_stgDiagnosis_Batch_Enc   ON stg.Diagnosis (BatchID, EncounterID);
CREATE INDEX IX_stgClaim_Batch_ID        ON stg.Claim     (BatchID, ClaimID);
GO

/* Truncate all staging tables (called at the start of each batch,
   or keep history by deleting only old batches). */
CREATE OR ALTER PROCEDURE stg.usp_Truncate_Staging
AS
BEGIN
    
    TRUNCATE TABLE stg.Facility;  
    TRUNCATE TABLE stg.Department; 
    TRUNCATE TABLE stg.Payer;
    TRUNCATE TABLE stg.ICD10Code; 
    TRUNCATE TABLE stg.Provider;   
    TRUNCATE TABLE stg.Patient;
    TRUNCATE TABLE stg.Encounter; 
    TRUNCATE TABLE stg.Diagnosis;  
    TRUNCATE TABLE stg.Claim;
END;
GO

