SELECT TOP (1000) [FacilityKey]
      ,[FacilityID]
      ,[FacilityName]
      ,[City]
      ,[State]
      ,[FacilityType]
      ,[BedCount]
      ,[LoadBatchID]
      ,[LoadDateTime]
  FROM [CareFlow_DW].[dw].[DimFacility]

  truncate table dw.DimFacility
