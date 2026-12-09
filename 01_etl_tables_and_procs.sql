 microsoft/* =====================================================================
   01_etl_tables_and_procs.sql
   Logging, error capture and watermark tables, plus the procedures
   SSIS calls (Execute SQL Task) at the start and end of every run.
   ===================================================================== */
USE CareFlow_DW;
GO

/* ---------- tables ---------- */
DROP TABLE IF EXISTS etl.ErrorRow, etl.PackageLog, etl.FileLog, etl.Watermark, etl.BatchLog;
GO
CREATE TABLE etl.BatchLog (
    BatchID        INT IDENTITY(1,1) CONSTRAINT PK_BatchLog PRIMARY KEY,
    LoadType       VARCHAR(20)  NOT NULL CONSTRAINT CK_BatchLog_LoadType CHECK (LoadType IN ('Full','Incremental')),
    LoadDate       DATE         NOT NULL,                 -- business date of the files being loaded
    StartTime      DATETIME2(0) NOT NULL CONSTRAINT DF_BatchLog_Start DEFAULT SYSDATETIME(),
    EndTime        DATETIME2(0) NULL,
    Status         VARCHAR(20)  NOT NULL CONSTRAINT DF_BatchLog_Status DEFAULT 'Running',  -- Running, Succeeded, Failed
    ErrorMessage   NVARCHAR(4000) NULL
);
CREATE TABLE etl.PackageLog (
    PackageLogID   INT IDENTITY(1,1) CONSTRAINT PK_PackageLog PRIMARY KEY,
    BatchID        INT NOT NULL CONSTRAINT FK_PackageLog_Batch REFERENCES etl.BatchLog(BatchID),
    PackageName    NVARCHAR(200) NOT NULL,
    StartTime      DATETIME2(0) NOT NULL CONSTRAINT DF_PackageLog_Start DEFAULT SYSDATETIME(),
    EndTime        DATETIME2(0) NULL,
    RowsRead       INT NULL, RowsInserted INT NULL, RowsUpdated INT NULL, RowsRejected INT NULL,
    Status         VARCHAR(20) NOT NULL CONSTRAINT DF_PackageLog_Status DEFAULT 'Running'
);
CREATE TABLE etl.FileLog (
    FileLogID      INT IDENTITY(1,1) CONSTRAINT PK_FileLog PRIMARY KEY,
    BatchID        INT NOT NULL CONSTRAINT FK_FileLog_Batch REFERENCES etl.BatchLog(BatchID),
    FileName       NVARCHAR(260) NOT NULL,
    FileSizeBytes  BIGINT NULL,
    RowCountInFile INT NULL,
    FileChecksum   VARCHAR(64) NULL,           -- SHA-256 from a Script Task; blocks loading the same file twice
    LoadedTime     DATETIME2(0) NOT NULL CONSTRAINT DF_FileLog_Loaded DEFAULT SYSDATETIME(),
    CONSTRAINT UQ_FileLog_Checksum UNIQUE (FileChecksum)
);
CREATE TABLE etl.ErrorRow (
    ErrorRowID     BIGINT IDENTITY(1,1) CONSTRAINT PK_ErrorRow PRIMARY KEY,
    BatchID        INT NOT NULL,
    SourceTable    NVARCHAR(128) NOT NULL,     -- e.g. stg.Patient
    BusinessKey    NVARCHAR(100) NULL,         -- e.g. MRN, EncounterID
    RuleCode       VARCHAR(50)   NOT NULL,     -- e.g. PAT_DOB_FUTURE
    Severity       VARCHAR(10)   NOT NULL,     -- Reject (row not loaded) or Warning (loaded with a default)
    ErrorColumn    NVARCHAR(128) NULL,
    BadValue       NVARCHAR(400) NULL,
    ErrorTime      DATETIME2(0)  NOT NULL CONSTRAINT DF_ErrorRow_Time DEFAULT SYSDATETIME()
);
CREATE INDEX IX_ErrorRow_Batch_Rule ON etl.ErrorRow (BatchID, RuleCode);
CREATE TABLE etl.Watermark (
    SourceTable        NVARCHAR(128) NOT NULL CONSTRAINT PK_Watermark PRIMARY KEY,
    LastModifiedLoaded DATETIME2(0)  NOT NULL,
    UpdatedTime        DATETIME2(0)  NOT NULL CONSTRAINT DF_Watermark_Upd DEFAULT SYSDATETIME()
);
GO

/* ---------- procedures ---------- */
CREATE OR ALTER PROCEDURE etl.usp_Start_Batch
    @LoadType VARCHAR(20),
    @LoadDate DATE,
    @BatchID  INT OUTPUT            -- map to an SSIS variable in the Execute SQL Task
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO etl.BatchLog (LoadType, LoadDate) VALUES (@LoadType, @LoadDate);
    SET @BatchID = SCOPE_IDENTITY();
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_End_Batch
    @BatchID INT,
    @Status  VARCHAR(20),           -- Succeeded or Failed
    @ErrorMessage NVARCHAR(4000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE etl.BatchLog
       SET EndTime = SYSDATETIME(), Status = @Status, ErrorMessage = @ErrorMessage
     WHERE BatchID = @BatchID;
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_Log_Package
    @BatchID INT, @PackageName NVARCHAR(200),
    @RowsRead INT = NULL, @RowsInserted INT = NULL, @RowsUpdated INT = NULL, @RowsRejected INT = NULL,
    @Status VARCHAR(20) = 'Succeeded'
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO etl.PackageLog (BatchID, PackageName, EndTime, RowsRead, RowsInserted, RowsUpdated, RowsRejected, Status)
    VALUES (@BatchID, @PackageName, SYSDATETIME(), @RowsRead, @RowsInserted, @RowsUpdated, @RowsRejected, @Status);
END;
GO

/* Returns the watermark for a source (1900-01-01 on the first run). */
CREATE OR ALTER PROCEDURE etl.usp_Get_Watermark
    @SourceTable NVARCHAR(128),
    @LastModified DATETIME2(0) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT @LastModified = LastModifiedLoaded FROM etl.Watermark WHERE SourceTable = @SourceTable;
    SET @LastModified = ISNULL(@LastModified, '1900-01-01');
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_Set_Watermark
    @SourceTable NVARCHAR(128),
    @LastModified DATETIME2(0)
AS
BEGIN
    SET NOCOUNT ON;
    MERGE etl.Watermark AS t
    USING (SELECT @SourceTable AS SourceTable, @LastModified AS LastModifiedLoaded) AS s
       ON t.SourceTable = s.SourceTable
    WHEN MATCHED AND s.LastModifiedLoaded > t.LastModifiedLoaded
        THEN UPDATE SET LastModifiedLoaded = s.LastModifiedLoaded, UpdatedTime = SYSDATETIME()
    WHEN NOT MATCHED
        THEN INSERT (SourceTable, LastModifiedLoaded) VALUES (s.SourceTable, s.LastModifiedLoaded);
END;
GO
