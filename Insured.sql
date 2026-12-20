Use InsuranceClaimsAnalytics;

SELECT 
    COLUMN_NAME, 
    DATA_TYPE, 
    CHARACTER_MAXIMUM_LENGTH AS MAX_LENGTH,
    IS_NULLABLE
FROM 
    INFORMATION_SCHEMA.COLUMNS
WHERE 
    TABLE_NAME = 'train$';


ALTER SCHEMA stg TRANSFER dbo.train$;
GO

Use InsuranceClaimsAnalytics;
select * from stg.train$;

SELECT *
INTO core.train
FROM stg.train$;

Select * from core.train;

SELECT *
FROM core.train
WHERE
    (
        NULLIF(LTRIM(RTRIM(DateTimeOfAccident)), '') IS NOT NULL
        AND TRY_CONVERT(
            DATETIMEOFFSET(0),
            DateTimeOfAccident,
            127
        ) IS NULL
    )
    OR
    (
        NULLIF(LTRIM(RTRIM(DateReported)), '') IS NOT NULL
        AND TRY_CONVERT(
            DATETIMEOFFSET(0),
            DateReported,
            127
        ) IS NULL
    );


ALTER TABLE core.train
ALTER COLUMN DateTimeOfAccident DATETIMEOFFSET(0) NULL;

ALTER TABLE core.train
ALTER COLUMN DateReported DATETIMEOFFSET(0) NULL;

SELECT
    COLUMN_NAME,
    DATA_TYPE,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'core'
AND TABLE_NAME = 'train'
AND COLUMN_NAME IN (
    'DateTimeOfAccident',
    'DateReported'
);

ALTER TABLE core.train
ADD ReportingDelayDays INT NULL; -- Adjust data type as needed
GO
UPDATE core.train
SET ReportingDelayDays = DATEDIFF(
        DAY,
        CONVERT(DATE, DateTimeOfAccident),
        CONVERT(DATE, DateReported)
    );

ALTER TABLE core.train
ADD AccidentDate DATE; -- Adjust data type as needed
GO
UPDATE core.train
SET  AccidentDate = CONVERT(DATE, DateTimeOfAccident);

ALTER TABLE core.train
ADD AccidentYear INT; -- Adjust data type as needed
GO
UPDATE core.train
SET AccidentYear = YEAR(DateTimeOfAccident);

ALTER TABLE core.train
ADD AccidentMonth INT; -- Adjust data type as needed
GO
UPDATE core.train
SET AccidentMonth = MONTH(DateTimeOfAccident);

ALTER TABLE core.train
ADD AccidentMonthName NVARCHAR(10); -- Adjust data type as needed
GO
UPDATE core.train
SET AccidentMonthName = DATENAME(month, DateTimeOfAccident);

ALTER TABLE core.train
ADD NegativeReportingDelayFlag BIT NULL;

UPDATE core.train
SET NegativeReportingDelayFlag =
    CASE
        WHEN DateTimeOfAccident IS NULL
          OR DateReported IS NULL
            THEN NULL

        WHEN DATEDIFF(
            DAY,
            CONVERT(DATE, DateTimeOfAccident),
            CONVERT(DATE, DateReported)
        ) < 0
            THEN 1

        ELSE 0
    END;

Select * from core.train WHERE NegativeReportingDelayFlag = 1;

ALTER TABLE core.train
ADD AgeBand NVARCHAR(10);

UPDATE core.train SET AgeBand = 
CASE
	WHEN Age >=13 AND Age < 30 THEN 'Young'
	WHEN Age >=30 AND Age < 50 THEN 'Midage'
	ELSE 'Oldage'
	END;

ALTER TABLE core.train
ADD WageBand NVARCHAR(10);

UPDATE core.train SET WageBand = 
CASE
	WHEN WeeklyWages >=1 AND WeeklyWages < 500 THEN 'LowPay'
	WHEN WeeklyWages >=500 AND WeeklyWages < 2000 THEN 'MidPay'
	ELSE 'HighPay'
	END;


CREATE VIEW analytics.vw_ClaimPortfolioSummary
AS

WITH PortfolioSummary AS
(
    SELECT
        COUNT(DISTINCT ClaimNumber) AS TotalClaims,

        SUM(InitialIncurredCalimsCost)
            AS TotalInitialClaimCost,

        SUM(UltimateIncurredClaimCost)
            AS TotalUltimateClaimCost,

        AVG(InitialIncurredCalimsCost)
            AS AverageInitialClaimCost,

        AVG(UltimateIncurredClaimCost)
            AS AverageUltimateClaimCost,

        AVG(CAST(ReportingDelayDays AS DECIMAL(18,2)))
            AS AverageReportingDelayDays,

        COUNT(
            CASE
                WHEN ReportingDelayDays < 0 THEN 1
            END
        ) AS NegativeDelayClaims

    FROM core.train
),

MedianCalculation AS
(
    SELECT
        PERCENTILE_CONT(0.5)
        WITHIN GROUP (
            ORDER BY UltimateIncurredClaimCost
        )
        OVER () AS MedianUltimateClaimCost

    FROM core.train
    WHERE UltimateIncurredClaimCost IS NOT NULL
),

MedianValue AS
(
    SELECT
        MAX(MedianUltimateClaimCost)
            AS MedianUltimateClaimCost
    FROM MedianCalculation
)

SELECT
    p.TotalClaims,
    p.TotalInitialClaimCost,
    p.TotalUltimateClaimCost,
    p.AverageInitialClaimCost,
    p.AverageUltimateClaimCost,
    m.MedianUltimateClaimCost,
    p.AverageReportingDelayDays,
    p.NegativeDelayClaims,

    p.TotalUltimateClaimCost
        - p.TotalInitialClaimCost
        AS TotalCostDevelopment

FROM PortfolioSummary p
CROSS JOIN MedianValue m;
GO

SELECT *
FROM analytics.vw_ClaimPortfolioSummary;


CREATE VIEW analytics.vw_ClaimsByAccidentYear
AS

WITH AccidentSummary AS
(
    SELECT
		DISTINCT AccidentYear AS YearofAccident,

        COUNT(DISTINCT ClaimNumber) AS TotalClaims,

        SUM(InitialIncurredCalimsCost)
            AS TotalInitialClaimCost,

        SUM(UltimateIncurredClaimCost)
            AS TotalUltimateClaimCost,

        AVG(InitialIncurredCalimsCost)
            AS AverageInitialClaimCost,

        AVG(UltimateIncurredClaimCost)
            AS AverageUltimateClaimCost,

        AVG(CAST(ReportingDelayDays AS DECIMAL(18,2)))
            AS AverageReportingDelayDays
    FROM core.train
	GROUP BY AccidentYear
)
SELECT
	a.YearofAccident,
    a.TotalClaims,
    a.TotalInitialClaimCost,
    a.TotalUltimateClaimCost,
    a.AverageInitialClaimCost,
    a.AverageUltimateClaimCost,
    a.AverageReportingDelayDays,

    a.TotalUltimateClaimCost
        - a.TotalInitialClaimCost
        AS TotalCostDevelopment

FROM AccidentSummary a;
GO

SELECT *
FROM analytics.vw_ClaimsByAccidentYear;


CREATE VIEW analytics.vw_ClaimCostDevelopment
AS

WITH ClaimSummary AS
(
    SELECT
		DISTINCT ClaimNumber, AccidentYear, InitialIncurredCalimsCost, UltimateIncurredClaimCost FROM core.train
)
SELECT
    c.ClaimNumber,
    c.InitialIncurredCalimsCost,
    c.UltimateIncurredClaimCost,
    c.AccidentYear,
    c.UltimateIncurredClaimCost
        - c.InitialIncurredCalimsCost
        AS SignedCostDevelopment,
	ABS(c.UltimateIncurredClaimCost
        - c.InitialIncurredCalimsCost)
        AS AbsoluteCostDevelopment,
	((c.UltimateIncurredClaimCost- c.InitialIncurredCalimsCost)/c.InitialIncurredCalimsCost)*100
        AS CostDevelopmentPercentage,
	c.UltimateIncurredClaimCost/c.InitialIncurredCalimsCost
        AS UltimateToInitialRatio

FROM ClaimSummary c;
GO

SELECT *
FROM analytics.vw_ClaimCostDevelopment;

CREATE VIEW analytics.vw_ReportingDelayAnalysis
AS

WITH ReportingSummary AS
(
    SELECT ClaimNumber, ReportingDelayDays, InitialIncurredCalimsCost, UltimateIncurredClaimCost,
		CASE
           WHEN ReportingDelayDays<0 THEN 'Before Accident'
           WHEN ReportingDelayDays=0 THEN 'Same Day'
           WHEN ReportingDelayDays>=1 AND ReportingDelayDays<8 THEN '1-7 Days'
           WHEN ReportingDelayDays>=8 AND ReportingDelayDays<31 THEN '8-30 Days'
           ELSE '31+ Days'
       END AS ReportingDelayCategory
		FROM core.train
),
CategorySummary AS
(
	SELECT ReportingDelayCategory,
	AVG(InitialIncurredCalimsCost) AS AverageInitialClaimCost,
	AVG(UltimateIncurredClaimCost) AS AverageUltimateClaimCost,
	COUNT(DISTINCT ClaimNumber) AS ClaimCount
	FROM ReportingSummary
	GROUP BY ReportingDelayCategory
),
Calculation AS
(
	SELECT ReportingDelayCategory,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY ReportingDelayDays) OVER (PARTITION BY ReportingDelayCategory) AS MedianDelayDays
	FROM ReportingSummary
),
MedianValue AS
(
    SELECT
	ReportingDelayCategory,
        MAX(MedianDelayDays)
            AS MedianReportingDelayDays
    FROM Calculation
	GROUP BY ReportingDelayCategory
)
SELECT 
	DISTINCT c.ReportingDelayCategory,
    c.AverageInitialClaimCost,
    c.AverageUltimateClaimCost,
    m.MedianReportingDelayDays,
    c.ClaimCount,

     CAST(
        100.0 * c.ClaimCount /
        NULLIF(SUM(c.ClaimCount) OVER(), 0)
        AS DECIMAL(10,2)
    ) AS PercentageOfClaims

FROM CategorySummary c

LEFT JOIN  MedianValue m
    ON c.ReportingDelayCategory = m.ReportingDelayCategory;

GO

SELECT *
FROM analytics.vw_ReportingDelayAnalysis;

CREATE VIEW analytics.vw_ClaimsBySegment
AS
WITH SegmentData AS
(
    SELECT
        t.ClaimNumber,
        t.InitialIncurredCalimsCost,
        t.UltimateIncurredClaimCost,
        t.ReportingDelayDays,

        s.SegmentType,
        s.SegmentValue

    FROM core.train t

    CROSS APPLY
    (
        VALUES
            ('PartTimeFullTime', t.PartTimeFullTime),
            ('AgeBand', t.AgeBand),
            ('WageBand', t.WageBand),
            ('Gender', t.Gender),
            ('MaritalStatus', t.MaritalStatus)

    ) s(SegmentType, SegmentValue)
),
SegmentSummary AS
(
    SELECT
        SegmentType,
        SegmentValue,

        COUNT(DISTINCT ClaimNumber) AS ClaimCount,

        SUM(InitialIncurredCalimsCost)
            AS TotalInitialClaimCost,

        SUM(UltimateIncurredClaimCost)
            AS TotalUltimateClaimCost,

        AVG(UltimateIncurredClaimCost)
            AS AverageUltimateClaimCost

    FROM SegmentData

    GROUP BY
        SegmentType,
        SegmentValue
),

-- STEP 5: Calculate median ultimate cost for each segment
MedianCalculation AS
(
    SELECT
        SegmentType,
        SegmentValue,

        PERCENTILE_CONT(0.5)
        WITHIN GROUP (
            ORDER BY UltimateIncurredClaimCost
        )
        OVER (
            PARTITION BY SegmentType, SegmentValue
        ) AS MedianUltimateClaimCost

    FROM SegmentData
    WHERE UltimateIncurredClaimCost IS NOT NULL
),

MedianSummary AS
(
    SELECT
        SegmentType,
        SegmentValue,

        MAX(MedianUltimateClaimCost)
            AS MedianUltimateClaimCost

    FROM MedianCalculation

    GROUP BY
        SegmentType,
        SegmentValue
)
SELECT
    s.SegmentType,
    s.SegmentValue,
    s.ClaimCount,
    s.TotalInitialClaimCost,
    s.TotalUltimateClaimCost,
    s.AverageUltimateClaimCost,
    m.MedianUltimateClaimCost

FROM SegmentSummary s

LEFT JOIN MedianSummary m
    ON s.SegmentType = m.SegmentType
    AND s.SegmentValue = m.SegmentValue;

GO

SELECT *
FROM analytics.vw_ClaimsBySegment;

CREATE VIEW analytics.vw_ClaimDataQuality
AS
WITH QualitySummary AS
(
    SELECT
		ClaimNumber, DateTimeOfAccident, DateReported, DaysWorkedPerWeek, HoursWorkedPerWeek, ReportingDelayDays, MaritalStatus, InitialIncurredCalimsCost, UltimateIncurredClaimCost,
		CASE 
        WHEN ClaimNumber IS NULL THEN 'ClaimNumber is NULL'
		WHEN ClaimNumber IS NOT NULL AND COUNT(*) OVER (PARTITION BY ClaimNumber) > 1 THEN 'Duplicate ClaimNumber'
        WHEN DateTimeOfAccident IS NULL THEN 'Missing accident date'
        WHEN DateReported IS NULL THEN 'Missing reporting date'
		WHEN ReportingDelayDays<0 THEN 'Negative reporting delay'
		WHEN DaysWorkedPerWeek<0 OR DaysWorkedPerWeek>7 THEN 'Invalid working days'
		WHEN HoursWorkedPerWeek<0 OR HoursWorkedPerWeek>168 THEN 'Invalid working hours'
        WHEN InitialIncurredCalimsCost<0 THEN 'Negative cost'
		WHEN UltimateIncurredClaimCost<0 THEN 'Negative cost'
		WHEN InitialIncurredCalimsCost IS NULL THEN 'Missing initial cost'
		WHEN UltimateIncurredClaimCost IS NULL THEN 'Missing target'
    END AS IssueDescription,
	CASE 
        WHEN ClaimNumber IS NULL THEN 'ClaimNumber'
		WHEN ClaimNumber IS NOT NULL AND COUNT(*) OVER (PARTITION BY ClaimNumber) > 1 THEN 'ClaimNumber'
        WHEN DateTimeOfAccident IS NULL THEN 'DateTimeOfAccident'
        WHEN DateReported IS NULL THEN 'DateReported'
		WHEN ReportingDelayDays<0 THEN 'ReportingDelayDays'
		WHEN DaysWorkedPerWeek<0 OR DaysWorkedPerWeek>7 THEN 'DaysWorkedPerWeek'
		WHEN HoursWorkedPerWeek<0 OR HoursWorkedPerWeek>168 THEN 'HoursWorkedPerWeek'
        WHEN InitialIncurredCalimsCost<0 THEN 'InitialIncurredCalimsCost'
		WHEN UltimateIncurredClaimCost<0 THEN 'UltimateIncurredClaimCost'
		WHEN InitialIncurredCalimsCost IS NULL THEN 'InitialIncurredCalimsCost'
		WHEN UltimateIncurredClaimCost IS NULL THEN 'UltimateIncurredClaimCost'
    END AS AffectedField

		FROM core.train
)
SELECT 
	q.ClaimNumber, q.IssueDescription, q.AffectedField
	FROM QualitySummary q
GO
SELECT *
FROM analytics.vw_ClaimDataQuality WHERE IssueDescription= 'Duplicate ClaimNumber';

CREATE VIEW analytics.vw_ClaimsModelingBase
AS
SELECT ClaimNumber, Age, Gender, MaritalStatus, DependentChildren, DependentsOther, WeeklyWages, PartTimeFullTime, HoursWorkedPerWeek,
 DaysWorkedPerWeek, AccidentYear, AccidentMonth, ReportingDelayDays, InitialIncurredCalimsCost, ClaimDescription, UltimateIncurredClaimCost 
 FROM core.train
GO
GO
SELECT *
FROM analytics.vw_ClaimsModelingBase;

SELECT *
FROM ml.vw_ModelValidationPredictions;

SELECT *
FROM ml.vw_ModelPerformanceBySegment;