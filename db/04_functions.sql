GO
-- F1: Calculate billable rental days from a pickup and return time.
CREATE OR ALTER FUNCTION dbo.fn_BillableRentalDays
(
    @StartAt DATETIME2(0),
    @EndAt DATETIME2(0)
)
RETURNS INT
AS
BEGIN
    IF @StartAt IS NULL OR @EndAt IS NULL OR @EndAt < @StartAt
        RETURN NULL;

    DECLARE @DurationSeconds BIGINT =
        DATEDIFF_BIG(SECOND, @StartAt, @EndAt);

    IF @DurationSeconds = 0
        RETURN 1;

    RETURN CONVERT(INT, (@DurationSeconds + 86399) / 86400);
END;
GO

-- F2: Find vehicles available for the requested booking period.
CREATE OR ALTER FUNCTION dbo.fn_AvailableVehicles
(
    @PlannedPickupAt DATETIME2(0),
    @PlannedReturnAt DATETIME2(0),
    @VehicleCategoryID INT
)
RETURNS TABLE
AS
RETURN
(
    SELECT
        v.VehicleID,
        v.RegistrationPlate,
        v.Make,
        v.Model,
        c.CategoryName,
        p.PricingPlanID,
        p.DailyRate,
        d.BillableDays,
        d.BillableDays * p.DailyRate AS BaseRentalEstimate
    FROM dbo.Vehicle AS v
    JOIN dbo.VehicleCategory AS c
        ON c.VehicleCategoryID = v.VehicleCategoryID
    JOIN dbo.PricingPlan AS p
        ON p.VehicleCategoryID = v.VehicleCategoryID
       AND p.RateStartDate <= CONVERT(DATE, @PlannedPickupAt)
       AND (p.RateEndDate IS NULL
            OR p.RateEndDate > CONVERT(DATE, @PlannedPickupAt))
    CROSS APPLY
    (
        VALUES (dbo.fn_BillableRentalDays(@PlannedPickupAt, @PlannedReturnAt))
    ) AS d (BillableDays)
    WHERE @PlannedReturnAt > @PlannedPickupAt
      AND v.OperationalStatus = N'ACTIVE'
      AND (@VehicleCategoryID IS NULL
           OR v.VehicleCategoryID = @VehicleCategoryID)
      AND NOT EXISTS
      (
          SELECT 1
          FROM dbo.Reservation AS r
          WHERE r.VehicleID = v.VehicleID
            AND r.ReservationStatus IN (N'CONFIRMED', N'CONVERTED')
            AND r.PlannedPickupAt < DATEADD(MINUTE, 30, @PlannedReturnAt)
            AND r.PlannedReturnAt > DATEADD(MINUTE, -30, @PlannedPickupAt)
      )
      AND NOT EXISTS
      (
          SELECT 1
          FROM dbo.VehicleMaintenance AS m
          WHERE m.VehicleID = v.VehicleID
            AND m.PlannedStartAt < @PlannedReturnAt
            AND m.PlannedEndAt > @PlannedPickupAt
      )
);
GO

-- F3: Return the rental and service lines of a reservation quote.
CREATE OR ALTER FUNCTION dbo.fn_ReservationQuoteLines
(
    @ReservationID INT
)
RETURNS @QuoteLines TABLE
(
    ChargeType NVARCHAR(20) NOT NULL,
    Description NVARCHAR(250) NOT NULL,
    BillingQuantity INT NOT NULL,
    BillingUnit NVARCHAR(5) NOT NULL,
    UnitPrice DECIMAL(12,2) NOT NULL,
    LineAmount DECIMAL(23,2) NOT NULL
)
AS
BEGIN
    INSERT INTO @QuoteLines
        (ChargeType, Description, BillingQuantity, BillingUnit, UnitPrice, LineAmount)
    SELECT
        N'RENTAL_FEE',
        N'Vehicle rental',
        d.BillableDays,
        N'DAY',
        r.QuotedDailyRate,
        d.BillableDays * r.QuotedDailyRate
    FROM dbo.Reservation AS r
    CROSS APPLY
    (
        VALUES (dbo.fn_BillableRentalDays(r.PlannedPickupAt, r.PlannedReturnAt))
    ) AS d (BillableDays)
    WHERE r.ReservationID = @ReservationID;

    INSERT INTO @QuoteLines
        (ChargeType, Description, BillingQuantity, BillingUnit, UnitPrice, LineAmount)
    SELECT
        N'ADDITIONAL_SERVICE',
        s.ServiceName,
        rs.Quantity,
        N'ITEM',
        rs.QuotedUnitFee,
        rs.QuotedServiceTotal
    FROM dbo.ReservationService AS rs
    JOIN dbo.AdditionalService AS s
        ON s.AdditionalServiceID = rs.AdditionalServiceID
    WHERE rs.ReservationID = @ReservationID;

    RETURN;
END;
GO
