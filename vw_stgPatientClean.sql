--Clean the stg in sql side to reduce the overload
--Can also be done in ssis using transformations

CREATE OR ALTER VIEW stg.vw_PatientClean AS

WITH Ranked AS (
    SELECT *,
           COALESCE(TRY_CONVERT(DATE, DateOfBirth, 23),
                    TRY_CONVERT(DATE, DateOfBirth, 101)) AS DOB,

           ROW_NUMBER() OVER (PARTITION BY MRN
                              ORDER BY TRY_CONVERT(DATETIME2(0), LastModifiedDate) DESC,
                                       StgRowID DESC) AS rn
    FROM stg.Patient
)
SELECT
    MRN,
    UPPER(LEFT(TRIM(FirstName),1)) + SUBSTRING(TRIM(FirstName),2,100) AS FirstName,
    UPPER(LEFT(TRIM(LastName),1))  + SUBSTRING(TRIM(LastName),2,100)  AS LastName,
    CASE WHEN DOB > GETDATE() THEN NULL ELSE DOB END                   AS DateOfBirth,
    
    --Gender Column Cleaning
    CASE WHEN TRIM(Gender) IN ('M','Male','1')   THEN 'M'
         WHEN TRIM(Gender) IN ('F','Female','2') THEN 'F'
         ELSE 'U' END                                                 AS Gender,
    TRIM(AddressLine1)                                                 AS AddressLine1,
    TRIM(City)                                                         AS City,
    UPPER(TRIM(State))                                                 AS State,
    LEFT(TRIM(ZipCode), 5)                                             AS ZipCode,
    --Phone Column
    CASE WHEN LEFT(Phone,1) = '(' THEN LEFT(Phone,4) + ')'
            ELSE '(' + LEFT(Phone,3) + ')'
       END
       + '-' +
       CASE WHEN LEN(Phone) = 10 THEN SUBSTRING(Phone,4,3)
            ELSE LEFT(RIGHT(Phone,8),3)
       END
       + '-' +
       RIGHT(Phone,4) AS Phone,
    CASE
    WHEN Email LIKE '%_@_%._%'      THEN LOWER(TRIM(Email))                       -- already valid
    WHEN Email LIKE '%_example.com' THEN LOWER(LEFT(TRIM(Email), LEN(TRIM(Email)) - 11)
                                               + '@example.com')                  -- add missing @
    ELSE NULL                                                                      -- can't fix
    END AS Email,
    PrimaryPayerID,
    MemberID,
    TRY_CONVERT(DATETIME2(0), LastModifiedDate)                        AS SourceModifiedDate,
    BatchID
FROM Ranked
WHERE rn = 1;

