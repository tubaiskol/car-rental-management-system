/* 10_tests.sql - database verification. Run after the database objects and roles have been installed. */

SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;
GO

PRINT N'=== F1 dbo.fn_BillableRentalDays ===';

SELECT
    dbo.fn_BillableRentalDays('2026-12-18T09:00:00', '2026-12-18T09:00:00') AS SameTime,
    dbo.fn_BillableRentalDays('2026-12-18T09:00:00', '2026-12-19T09:00:00') AS Exactly24Hours,
    dbo.fn_BillableRentalDays('2026-12-18T09:00:00', '2026-12-19T09:00:01') AS Over24Hours,
    dbo.fn_BillableRentalDays('2026-12-18T09:00:00', '2026-12-18T08:00:00') AS ReversedDates;
GO

PRINT N'=== F2 dbo.fn_AvailableVehicles ===';

SELECT TOP (10) *
FROM dbo.fn_AvailableVehicles('2027-02-01T09:00:00', '2027-02-02T09:00:00', NULL)
ORDER BY DailyRate, VehicleID;

SELECT COUNT(*) AS AvailableVehicleCount
FROM dbo.fn_AvailableVehicles('2027-02-01T09:00:00', '2027-02-02T09:00:00', NULL);
GO

PRINT N'=== F3 dbo.fn_ReservationQuoteLines ===';

DECLARE @F3ReservationID INT = (SELECT MIN(ReservationID) FROM dbo.ReservationService);

SELECT *
FROM dbo.fn_ReservationQuoteLines(@F3ReservationID)
ORDER BY CASE WHEN ChargeType = N'RENTAL_FEE' THEN 0 ELSE 1 END, Description;

SELECT res.ReservationID, res.EstimatedTotal, SUM(q.LineAmount) AS QuoteLineTotal,
       CASE WHEN res.EstimatedTotal = SUM(q.LineAmount) THEN 1 ELSE 0 END AS TotalsMatch
FROM dbo.Reservation AS res
CROSS APPLY dbo.fn_ReservationQuoteLines(res.ReservationID) AS q
WHERE res.ReservationID = @F3ReservationID
GROUP BY res.ReservationID, res.EstimatedTotal;
GO

PRINT N'=== V1 dbo.vw_MonthlyRevenueByCategory ===';

SELECT TOP (10) *
FROM dbo.vw_MonthlyRevenueByCategory
ORDER BY RevenueMonth DESC, MonthlyRevenueRank, CategoryName;

SELECT COUNT(*) AS ViewRowCount FROM dbo.vw_MonthlyRevenueByCategory;
GO

PRINT N'=== V2 dbo.vw_VehicleRentalHistory ===';

SELECT TOP (10) *
FROM dbo.vw_VehicleRentalHistory
ORDER BY ActualPickupAt, RentalID;

SELECT COUNT(*) AS ViewRowCount FROM dbo.vw_VehicleRentalHistory;
GO

PRINT N'=== V3 dbo.vw_MaintenanceExpenseSummary ===';

SELECT TOP (10) *
FROM dbo.vw_MaintenanceExpenseSummary
ORDER BY ExpenseMonth DESC, SummaryLevel, CategoryName;

SELECT COUNT(*) AS ViewRowCount FROM dbo.vw_MaintenanceExpenseSummary;
GO

PRINT N'=== V4 dbo.vw_InvoicedRevenueByVehicle ===';

SELECT TOP (10) *
FROM dbo.vw_InvoicedRevenueByVehicle
ORDER BY VehicleID;

SELECT COUNT(*) AS ViewRowCount FROM dbo.vw_InvoicedRevenueByVehicle;
GO

PRINT N'=== V5 dbo.vw_InvoicesWithAllBillingUnits ===';

SELECT TOP (10) *
FROM dbo.vw_InvoicesWithAllBillingUnits
ORDER BY InvoiceNumber;

SELECT COUNT(*) AS ViewRowCount FROM dbo.vw_InvoicesWithAllBillingUnits;
GO

PRINT N'=== V6 dbo.vw_FleetVehicleSchedule ===';

SELECT TOP (10) *
FROM dbo.vw_FleetVehicleSchedule
ORDER BY PlannedPickupAt DESC, ReservationID DESC;

SELECT COUNT(*) AS ViewRowCount FROM dbo.vw_FleetVehicleSchedule;
GO

PRINT N'=== V7 dbo.vw_EmployeeHierarchy ===';

SELECT TOP (10) *
FROM dbo.vw_EmployeeHierarchy
ORDER BY HierarchyLevel, EmployeeID;

SELECT COUNT(*) AS ViewRowCount FROM dbo.vw_EmployeeHierarchy;
GO

PRINT N'=== V8 dbo.vw_MonthlyReservationStatus ===';

SELECT TOP (10) *
FROM dbo.vw_MonthlyReservationStatus
ORDER BY PickupMonth DESC, TotalReservations DESC, CategoryName;

SELECT COUNT(*) AS ViewRowCount FROM dbo.vw_MonthlyReservationStatus;
GO

PRINT N'=== P1 dbo.usp_SaveCustomer ===';

DECLARE @P1CustomerID INT;
DECLARE @P1ReturnCode INT;
DECLARE @P1LicenseAlreadyUsed NVARCHAR(40);
DECLARE @P1RejectedCustomerID INT;

SELECT TOP (1) @P1LicenseAlreadyUsed = LicenseNumber
FROM dbo.DriverLicense
ORDER BY CustomerID;

IF @P1LicenseAlreadyUsed IS NULL
    THROW 51901, 'P1 requires a seeded driver license.', 1;

SELECT N'Before creation' AS TestStage,
       (SELECT COUNT(*) FROM dbo.Customer) AS CustomerCount;

EXEC @P1ReturnCode = dbo.usp_SaveCustomer
    @Operation = N'CREATE',
    @CustomerID = @P1CustomerID OUTPUT,
    @FirstName = N'Charlotte',
    @LastName = N'Monroe',
    @Email = N'charlotte.monroe.p1@customer.example.com',
    @PhoneNumbers = N'+1-303-555-0112, +1-303-555-0114';

SELECT @P1CustomerID AS CreatedCustomerID,
       @P1ReturnCode AS ProcedureReturnCode,
       (SELECT COUNT(*) FROM dbo.CustomerPhone WHERE CustomerID = @P1CustomerID) AS SavedPhoneCount,
       (SELECT COUNT(*) FROM dbo.DriverLicense WHERE CustomerID = @P1CustomerID) AS LicenseBeforeUpdate;

EXEC dbo.usp_SaveCustomer
    @Operation = N'UPDATE',
    @CustomerID = @P1CustomerID OUTPUT,
    @FirstName = N'Charlotte',
    @LastName = N'Monroe',
    @Email = N'charlotte.monroe.p1@customer.example.com',
    @PhoneNumbers = N'+1-303-555-0112',
    @LicenseNumber = N'AZ901625',
    @LicenseIssueDate = '20251201',
    @LicenseExpiryDate = '20331201';

SELECT c.CustomerID, c.Email, cp.PhoneNumber, dl.LicenseNumber
FROM dbo.Customer AS c
JOIN dbo.CustomerPhone AS cp ON cp.CustomerID = c.CustomerID
JOIN dbo.DriverLicense AS dl ON dl.CustomerID = c.CustomerID
WHERE c.CustomerID = @P1CustomerID;

DECLARE @P1CustomersBeforeFailure INT = (SELECT COUNT(*) FROM dbo.Customer);
DECLARE @P1PhonesBeforeFailure INT = (SELECT COUNT(*) FROM dbo.CustomerPhone);
DECLARE @P1Rejected BIT = 0;

BEGIN TRY
    EXEC dbo.usp_SaveCustomer
        @Operation = N'CREATE',
        @CustomerID = @P1RejectedCustomerID OUTPUT,
        @FirstName = N'Grace',
        @LastName = N'Mercer',
        @Email = N'grace.mercer.p1@customer.example.com',
        @PhoneNumbers = N'+1-303-555-0177',
        @LicenseNumber = @P1LicenseAlreadyUsed,
        @LicenseIssueDate = '20251201',
        @LicenseExpiryDate = '20331201';
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (2601, 2627)
        THROW;

    SET @P1Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

IF @P1Rejected = 0
    THROW 51902, 'P1 accepted a duplicate driver license number.', 1;

SELECT
    @P1CustomersBeforeFailure AS CustomersBeforeFailure,
    (SELECT COUNT(*) FROM dbo.Customer) AS CustomersAfterFailure,
    @P1PhonesBeforeFailure AS PhonesBeforeFailure,
    (SELECT COUNT(*) FROM dbo.CustomerPhone) AS PhonesAfterFailure;

IF @P1CustomersBeforeFailure <> (SELECT COUNT(*) FROM dbo.Customer)
   OR @P1PhonesBeforeFailure <> (SELECT COUNT(*) FROM dbo.CustomerPhone)
    THROW 51903, 'P1 did not roll back the rejected customer and phone.', 1;

EXEC dbo.usp_SaveCustomer
    @Operation = N'DELETE',
    @CustomerID = @P1CustomerID OUTPUT;

SELECT
    (SELECT COUNT(*) FROM dbo.Customer WHERE CustomerID = @P1CustomerID) AS RemainingCustomer,
    (SELECT COUNT(*) FROM dbo.CustomerPhone WHERE CustomerID = @P1CustomerID) AS RemainingPhone,
    (SELECT COUNT(*) FROM dbo.DriverLicense WHERE CustomerID = @P1CustomerID) AS RemainingLicense;
GO

PRINT N'=== P2 dbo.usp_CreateReservation ===';

DECLARE @P2CustomerID INT = (SELECT MIN(CustomerID) FROM dbo.Customer);
DECLARE @P2SecondCustomerID INT =
    (SELECT MIN(CustomerID) FROM dbo.Customer WHERE CustomerID > @P2CustomerID);
DECLARE @P2ChildSeatID INT =
    (SELECT AdditionalServiceID FROM dbo.AdditionalService WHERE ServiceName = N'Child Car Seat');
DECLARE @P2FirstPickup DATETIME2(0) = DATEADD(DAY, 45, SYSDATETIME());
DECLARE @P2FirstReturn DATETIME2(0) = DATEADD(HOUR, 25, @P2FirstPickup);
DECLARE @P2PickupAfter29Minutes DATETIME2(0) = DATEADD(MINUTE, 29, @P2FirstReturn);
DECLARE @P2PickupAfter30Minutes DATETIME2(0) = DATEADD(MINUTE, 30, @P2FirstReturn);
DECLARE @P2SecondReturn DATETIME2(0) = DATEADD(DAY, 1, @P2PickupAfter30Minutes);
DECLARE @P2VehicleID INT;
DECLARE @P2ServicesJson NVARCHAR(MAX);
DECLARE @P2FirstReservationID INT;
DECLARE @P2RejectedReservationID INT;
DECLARE @P2SecondReservationID INT;
DECLARE @P2WasRejected BIT = 0;
DECLARE @P2InitialReservations INT = (SELECT COUNT(*) FROM dbo.Reservation);
DECLARE @P2InitialServices INT = (SELECT COUNT(*) FROM dbo.ReservationService);

SELECT TOP (1) @P2VehicleID = VehicleID
FROM dbo.fn_AvailableVehicles(@P2FirstPickup, @P2SecondReturn, NULL)
ORDER BY VehicleID;

IF @P2CustomerID IS NULL OR @P2SecondCustomerID IS NULL
   OR @P2ChildSeatID IS NULL OR @P2VehicleID IS NULL
    THROW 51911, 'P2 requires the seeded customers, child seat, and an available vehicle.', 1;

SET @P2ServicesJson =
(
    SELECT @P2ChildSeatID AS additionalServiceId, 2 AS quantity
    FOR JSON PATH
);

SELECT N'Before booking' AS TestStage,
       @P2InitialReservations AS ReservationCount, @P2InitialServices AS ServiceSelectionCount;

BEGIN TRY
    EXEC dbo.usp_CreateReservation
        @CustomerID = @P2CustomerID,
        @VehicleID = @P2VehicleID,
        @PlannedPickupAt = @P2FirstPickup,
        @PlannedReturnAt = @P2FirstReturn,
        @ServiceSelectionsJson = @P2ServicesJson,
        @ReservationID = @P2FirstReservationID OUTPUT;

    SELECT r.ReservationID, r.ReservationStatus, r.QuotedDailyRate, r.EstimatedTotal,
           q.ChargeType, q.BillingQuantity, q.UnitPrice, q.LineAmount
    FROM dbo.Reservation AS r
    CROSS APPLY dbo.fn_ReservationQuoteLines(r.ReservationID) AS q
    WHERE r.ReservationID = @P2FirstReservationID
    ORDER BY q.ChargeType DESC;

    IF NOT EXISTS
    (
        SELECT 1
        FROM dbo.Reservation AS r
        JOIN dbo.ReservationService AS rs ON rs.ReservationID = r.ReservationID
        WHERE r.ReservationID = @P2FirstReservationID
          AND r.ReservationStatus = N'CONFIRMED'
          AND rs.AdditionalServiceID = @P2ChildSeatID
          AND rs.Quantity = 2
          AND r.EstimatedTotal = 2 * r.QuotedDailyRate + rs.QuotedServiceTotal
    )
        THROW 51912, 'The first booking did not preserve the expected quote.', 1;

    DECLARE @P2ReservationsBeforeFailure INT = (SELECT COUNT(*) FROM dbo.Reservation);
    DECLARE @P2ServicesBeforeFailure INT = (SELECT COUNT(*) FROM dbo.ReservationService);

    BEGIN TRY
        EXEC dbo.usp_CreateReservation
            @CustomerID = @P2SecondCustomerID,
            @VehicleID = @P2VehicleID,
            @PlannedPickupAt = @P2PickupAfter29Minutes,
            @PlannedReturnAt = @P2SecondReturn,
            @ServiceSelectionsJson = @P2ServicesJson,
            @ReservationID = @P2RejectedReservationID OUTPUT;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 51105
            THROW;

        SET @P2WasRejected = 1;
        PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
    END CATCH;

    SELECT 29 AS RequestedGapMinutes,
           @P2ReservationsBeforeFailure AS ReservationsBeforeFailure,
           (SELECT COUNT(*) FROM dbo.Reservation) AS ReservationsAfterFailure,
           @P2ServicesBeforeFailure AS SelectionsBeforeFailure,
           (SELECT COUNT(*) FROM dbo.ReservationService) AS SelectionsAfterFailure,
           @@TRANCOUNT AS OpenTransactions;

    IF @P2WasRejected = 0 OR @@TRANCOUNT <> 0
       OR @P2ReservationsBeforeFailure <> (SELECT COUNT(*) FROM dbo.Reservation)
       OR @P2ServicesBeforeFailure <> (SELECT COUNT(*) FROM dbo.ReservationService)
        THROW 51913, 'The 29-minute booking was not rejected cleanly.', 1;

    EXEC dbo.usp_CreateReservation
        @CustomerID = @P2SecondCustomerID,
        @VehicleID = @P2VehicleID,
        @PlannedPickupAt = @P2PickupAfter30Minutes,
        @PlannedReturnAt = @P2SecondReturn,
        @ReservationID = @P2SecondReservationID OUTPUT;

    SELECT DATEDIFF(MINUTE, r1.PlannedReturnAt, r2.PlannedPickupAt) AS AcceptedGapMinutes,
           r2.ReservationID, r2.ReservationStatus
    FROM dbo.Reservation AS r1
    JOIN dbo.Reservation AS r2 ON r2.VehicleID = r1.VehicleID
    WHERE r1.ReservationID = @P2FirstReservationID
      AND r2.ReservationID = @P2SecondReservationID;
END TRY
BEGIN CATCH
    DELETE FROM dbo.ReservationService
    WHERE ReservationID IN (@P2FirstReservationID, @P2RejectedReservationID, @P2SecondReservationID);

    DELETE FROM dbo.Reservation
    WHERE ReservationID IN (@P2FirstReservationID, @P2RejectedReservationID, @P2SecondReservationID);

    THROW;
END CATCH;

DELETE FROM dbo.ReservationService
WHERE ReservationID IN (@P2FirstReservationID, @P2SecondReservationID);

DELETE FROM dbo.Reservation
WHERE ReservationID IN (@P2FirstReservationID, @P2SecondReservationID);

SELECT N'After cleanup' AS TestStage,
       (SELECT COUNT(*) FROM dbo.Reservation) AS ReservationCount,
       (SELECT COUNT(*) FROM dbo.ReservationService) AS ServiceSelectionCount;
GO

PRINT N'=== P3 dbo.usp_ReturnVehicle ===';

DECLARE @P3RentalID INT;
DECLARE @P3VehicleID INT;
DECLARE @P3PickupAt DATETIME2(0);
DECLARE @P3PickupOdometerKm INT;
DECLARE @P3PickupFuelLevelPercent DECIMAL(5,2);
DECLARE @P3InitialVehicleOdometer INT;
DECLARE @P3ReturnEmployeeID INT =
    (SELECT MIN(EmployeeID) FROM dbo.EmployeeRole WHERE RoleCode = N'RENTAL_AGENT');
DECLARE @P3DamageNote NVARCHAR(1000) = N'Small scuff on the passenger-side mirror cover.';
DECLARE @P3WasRejected BIT = 0;

SELECT TOP (1)
    @P3RentalID = r.RentalID,
    @P3VehicleID = v.VehicleID,
    @P3PickupAt = r.ActualPickupAt,
    @P3PickupOdometerKm = pi.OdometerKm,
    @P3PickupFuelLevelPercent = pi.FuelLevelPercent,
    @P3InitialVehicleOdometer = v.CurrentOdometerKm
FROM dbo.Rental AS r
JOIN dbo.Reservation AS res ON res.ReservationID = r.ReservationID
JOIN dbo.Vehicle AS v ON v.VehicleID = res.VehicleID
JOIN dbo.RentalInspection AS pi ON pi.RentalID = r.RentalID AND pi.InspectionType = N'PICKUP'
WHERE r.ActualReturnAt IS NULL
  AND pi.OdometerKm > 0
  AND pi.FuelLevelPercent >= 10
ORDER BY r.RentalID;

IF @P3RentalID IS NULL OR @P3ReturnEmployeeID IS NULL
    THROW 51921, 'P3 requires an open seeded rental and a rental agent.', 1;

DECLARE @P3TestReturnAt DATETIME2(0) = DATEADD(HOUR, 1, @P3PickupAt);
DECLARE @P3InvalidOdometer INT = @P3PickupOdometerKm - 1;
DECLARE @P3ValidOdometer INT = @P3PickupOdometerKm + 120;
DECLARE @P3ReturnFuelLevel DECIMAL(5,2) = @P3PickupFuelLevelPercent - 10;
DECLARE @P3InitialDamageReports INT =
    (SELECT COUNT(*) FROM dbo.DamageReport WHERE RentalID = @P3RentalID);

SELECT N'Before return' AS TestStage,
       @P3RentalID AS RentalID,
       @P3PickupOdometerKm AS PickupOdometerKm,
       @P3InitialVehicleOdometer AS CurrentOdometerKm,
       ActualReturnAt
FROM dbo.Rental
WHERE RentalID = @P3RentalID;

BEGIN TRY
    EXEC dbo.usp_ReturnVehicle
        @RentalID = @P3RentalID,
        @ReturnEmployeeID = @P3ReturnEmployeeID,
        @ReturnOdometerKm = @P3InvalidOdometer,
        @ReturnFuelLevelPercent = @P3ReturnFuelLevel,
        @ActualReturnAt = @P3TestReturnAt,
        @DamageDescription = @P3DamageNote;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51206
        THROW;

    SET @P3WasRejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

IF @P3WasRejected = 0 OR @@TRANCOUNT <> 0
   OR EXISTS (SELECT 1 FROM dbo.Rental WHERE RentalID = @P3RentalID AND ActualReturnAt IS NOT NULL)
   OR EXISTS (SELECT 1 FROM dbo.RentalInspection WHERE RentalID = @P3RentalID AND InspectionType = N'RETURN')
   OR @P3InitialVehicleOdometer <> (SELECT CurrentOdometerKm FROM dbo.Vehicle WHERE VehicleID = @P3VehicleID)
   OR @P3InitialDamageReports <> (SELECT COUNT(*) FROM dbo.DamageReport WHERE RentalID = @P3RentalID)
    THROW 51922, 'The rejected return changed the rental data.', 1;

SELECT N'After rejected return' AS TestStage,
       r.ActualReturnAt, v.CurrentOdometerKm,
       (SELECT COUNT(*) FROM dbo.RentalInspection
        WHERE RentalID = @P3RentalID AND InspectionType = N'RETURN') AS ReturnInspectionCount,
       @@TRANCOUNT AS OpenTransactions
FROM dbo.Rental AS r
CROSS JOIN dbo.Vehicle AS v
WHERE r.RentalID = @P3RentalID AND v.VehicleID = @P3VehicleID;

BEGIN TRY
    -- Keep the successful return visible to the test and restore the seed afterwards.
    BEGIN TRANSACTION;

    EXEC dbo.usp_ReturnVehicle
        @RentalID = @P3RentalID,
        @ReturnEmployeeID = @P3ReturnEmployeeID,
        @ReturnOdometerKm = @P3ValidOdometer,
        @ReturnFuelLevelPercent = @P3ReturnFuelLevel,
        @ActualReturnAt = @P3TestReturnAt,
        @ConditionNotes = N'Fuel is below the pickup level.',
        @DamageDescription = @P3DamageNote;

    SELECT N'After successful return' AS TestStage,
           r.RentalID, r.ActualReturnAt, r.ReturnEmployeeID, ri.OdometerKm AS ReturnOdometerKm,
           v.CurrentOdometerKm, dr.DamageReportID
    FROM dbo.Rental AS r
    JOIN dbo.Reservation AS res ON res.ReservationID = r.ReservationID
    JOIN dbo.Vehicle AS v ON v.VehicleID = res.VehicleID
    JOIN dbo.RentalInspection AS ri ON ri.RentalID = r.RentalID AND ri.InspectionType = N'RETURN'
    JOIN dbo.DamageReport AS dr ON dr.RentalID = r.RentalID AND dr.Description = @P3DamageNote
    WHERE r.RentalID = @P3RentalID;

    IF NOT EXISTS
    (
        SELECT 1
        FROM dbo.Rental AS r
        JOIN dbo.RentalInspection AS ri ON ri.RentalID = r.RentalID AND ri.InspectionType = N'RETURN'
        JOIN dbo.DamageReport AS dr ON dr.RentalID = r.RentalID AND dr.Description = @P3DamageNote
        WHERE r.RentalID = @P3RentalID AND r.ActualReturnAt = @P3TestReturnAt
          AND r.ReturnEmployeeID = @P3ReturnEmployeeID AND ri.OdometerKm = @P3ValidOdometer
          AND ri.FuelLevelPercent = @P3ReturnFuelLevel
    )
       OR @P3ValidOdometer <> (SELECT CurrentOdometerKm FROM dbo.Vehicle WHERE VehicleID = @P3VehicleID)
        THROW 51923, 'The return did not update the related records.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;
END CATCH;

SELECT N'After cleanup' AS TestStage,
       (SELECT COUNT(*) FROM dbo.Rental WHERE ActualReturnAt IS NULL) AS OpenRentalCount,
       (SELECT COUNT(*) FROM dbo.RentalInspection) AS InspectionCount,
       (SELECT COUNT(*) FROM dbo.DamageReport) AS DamageReportCount;
GO

PRINT N'=== P4 dbo.usp_IssueInvoice ===';

DECLARE @P4RentalID INT;
DECLARE @P4ReservationID INT;
DECLARE @P4PickupAt DATETIME2(0);
DECLARE @P4OdometerKm INT;
DECLARE @P4PickupFuel DECIMAL(5,2);
DECLARE @P4QuotedRate DECIMAL(12,2);
DECLARE @P4InvoiceNumber INT;
DECLARE @P4RejectedInvoiceNumber INT;
DECLARE @P4ReturnCode INT;
DECLARE @P4WasRejected BIT = 0;
DECLARE @P4RefuelingCost DECIMAL(12,2) = 250.00;
DECLARE @P4InvoicesBefore INT = (SELECT COUNT(*) FROM dbo.Invoice);
DECLARE @P4LinesBefore INT = (SELECT COUNT(*) FROM dbo.InvoiceLine);
DECLARE @P4ReturnEmployeeID INT =
    (SELECT MIN(EmployeeID) FROM dbo.EmployeeRole WHERE RoleCode = N'RENTAL_AGENT');

SELECT TOP (1)
    @P4RentalID = r.RentalID,
    @P4ReservationID = res.ReservationID,
    @P4PickupAt = r.ActualPickupAt,
    @P4OdometerKm = pi.OdometerKm,
    @P4PickupFuel = pi.FuelLevelPercent,
    @P4QuotedRate = res.QuotedDailyRate
FROM dbo.Rental AS r
JOIN dbo.Reservation AS res ON res.ReservationID = r.ReservationID
JOIN dbo.RentalInspection AS pi ON pi.RentalID = r.RentalID AND pi.InspectionType = N'PICKUP'
WHERE r.ActualReturnAt IS NULL AND pi.FuelLevelPercent >= 10
  AND DATEADD(HOUR, 25, r.ActualPickupAt) <= SYSDATETIME()
  AND EXISTS (SELECT 1 FROM dbo.ReservationService WHERE ReservationID = res.ReservationID)
ORDER BY r.RentalID;

IF @P4RentalID IS NULL OR @P4ReturnEmployeeID IS NULL
    THROW 51931, 'P4 requires an open seeded rental with a service selection.', 1;

DECLARE @P4ExpectedTotal DECIMAL(23,2);
SELECT @P4ExpectedTotal = CONVERT(DECIMAL(23,2), 2 * @P4QuotedRate)
                         + CONVERT(DECIMAL(23,2), SUM(QuotedServiceTotal)) + @P4RefuelingCost
FROM dbo.ReservationService
WHERE ReservationID = @P4ReservationID;

SELECT N'Before invoice' AS TestStage, @P4RentalID AS RentalID,
       @P4InvoicesBefore AS InvoiceCount, @P4LinesBefore AS InvoiceLineCount;

BEGIN TRY
    EXEC dbo.usp_IssueInvoice
        @RentalID = @P4RentalID,
        @InvoiceNumber = @P4RejectedInvoiceNumber OUTPUT;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51302
        THROW;

    SET @P4WasRejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT N'After rejected invoice' AS TestStage,
       (SELECT COUNT(*) FROM dbo.Invoice) AS InvoiceCount,
       (SELECT COUNT(*) FROM dbo.InvoiceLine) AS InvoiceLineCount,
       @@TRANCOUNT AS OpenTransactions;

IF @P4WasRejected = 0 OR @@TRANCOUNT <> 0
   OR @P4InvoicesBefore <> (SELECT COUNT(*) FROM dbo.Invoice)
   OR @P4LinesBefore <> (SELECT COUNT(*) FROM dbo.InvoiceLine)
    THROW 51932, 'The open rental invoice was not rejected cleanly.', 1;

DECLARE @P4TestReturnAt DATETIME2(0) = DATEADD(HOUR, 25, @P4PickupAt);
DECLARE @P4TestReturnOdometer INT = @P4OdometerKm + 200;
DECLARE @P4TestReturnFuel DECIMAL(5,2) = @P4PickupFuel - 10;

BEGIN TRY
    -- Use a temporary return and invoice, then restore the seed.
    BEGIN TRANSACTION;

    EXEC dbo.usp_ReturnVehicle
        @RentalID = @P4RentalID,
        @ReturnEmployeeID = @P4ReturnEmployeeID,
        @ReturnOdometerKm = @P4TestReturnOdometer,
        @ReturnFuelLevelPercent = @P4TestReturnFuel,
        @ActualReturnAt = @P4TestReturnAt;

    EXEC @P4ReturnCode = dbo.usp_IssueInvoice
        @RentalID = @P4RentalID,
        @RefuelingCost = @P4RefuelingCost,
        @InvoiceNumber = @P4InvoiceNumber OUTPUT;

    SELECT @P4ReturnCode AS ProcedureReturnCode, @P4InvoiceNumber AS OutputInvoiceNumber,
           i.RentalID, i.FinalTotal, @P4ExpectedTotal AS ExpectedTotal
    FROM dbo.Invoice AS i
    WHERE i.InvoiceNumber = @P4InvoiceNumber;

    SELECT [LineNo], ChargeType, Description, BillingQuantity, BillingUnit, UnitPrice, LineAmount
    FROM dbo.InvoiceLine
    WHERE InvoiceNumber = @P4InvoiceNumber
    ORDER BY [LineNo];

    IF @P4ReturnCode <> 0
       OR NOT EXISTS
       (
           SELECT 1 FROM dbo.Invoice
           WHERE InvoiceNumber = @P4InvoiceNumber AND FinalTotal = @P4ExpectedTotal
       )
       OR 3 <> (SELECT COUNT(DISTINCT BillingUnit) FROM dbo.InvoiceLine WHERE InvoiceNumber = @P4InvoiceNumber)
       OR NOT EXISTS
       (
           SELECT 1 FROM dbo.InvoiceLine
           WHERE InvoiceNumber = @P4InvoiceNumber AND ChargeType = N'RENTAL_FEE' AND BillingQuantity = 2
       )
        THROW 51933, 'The invoice output, total, or line details were incorrect.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;
END CATCH;

SELECT N'After cleanup' AS TestStage,
       (SELECT COUNT(*) FROM dbo.Invoice) AS InvoiceCount,
       (SELECT COUNT(*) FROM dbo.InvoiceLine) AS InvoiceLineCount,
       (SELECT COUNT(*) FROM dbo.Rental WHERE ActualReturnAt IS NULL) AS OpenRentalCount;
GO

PRINT N'=== P5 dbo.usp_RecordPayment ===';

DECLARE @P5CashReservationID INT;
DECLARE @P5CardReservationID INT;
DECLARE @P5UnpaidCashTotal DECIMAL(23,2);
DECLARE @P5UnpaidCardTotal DECIMAL(23,2);
DECLARE @P5PaidReservationID INT;
DECLARE @P5AlreadyPaidTotal DECIMAL(23,2);
DECLARE @P5CashPaymentID INT;
DECLARE @P5CardPaymentID INT;
DECLARE @P5RejectedPaymentID INT;
DECLARE @P5WrongAmountRejected BIT = 0;
DECLARE @P5DuplicateRejected BIT = 0;
DECLARE @P5PaymentCount INT = (SELECT COUNT(*) FROM dbo.Payment);
DECLARE @P5CashCount INT = (SELECT COUNT(*) FROM dbo.CashPayment);
DECLARE @P5CardCount INT = (SELECT COUNT(*) FROM dbo.CardPayment);

SELECT TOP (1) @P5CashReservationID = r.ReservationID, @P5UnpaidCashTotal = i.FinalTotal
FROM dbo.Invoice AS i
JOIN dbo.Rental AS r ON r.RentalID = i.RentalID
WHERE NOT EXISTS (SELECT 1 FROM dbo.Payment AS p WHERE p.ReservationID = r.ReservationID)
ORDER BY i.InvoiceNumber;

SELECT TOP (1) @P5CardReservationID = r.ReservationID, @P5UnpaidCardTotal = i.FinalTotal
FROM dbo.Invoice AS i
JOIN dbo.Rental AS r ON r.RentalID = i.RentalID
WHERE r.ReservationID <> @P5CashReservationID
  AND NOT EXISTS (SELECT 1 FROM dbo.Payment AS p WHERE p.ReservationID = r.ReservationID)
ORDER BY i.InvoiceNumber;

SELECT TOP (1) @P5PaidReservationID = ReservationID, @P5AlreadyPaidTotal = PaidAmount
FROM dbo.Payment
ORDER BY PaymentID;

IF @P5CashReservationID IS NULL OR @P5CardReservationID IS NULL OR @P5PaidReservationID IS NULL
    THROW 51941, 'P5 requires two unpaid invoices and one existing payment.', 1;

DECLARE @P5WrongAmount DECIMAL(23,2) = @P5UnpaidCashTotal + 1;
DECLARE @P5CashTendered DECIMAL(23,2) = @P5UnpaidCashTotal + 100;

SELECT N'Before recording payments' AS TestStage,
       @P5PaymentCount AS PaymentCount, @P5CashCount AS CashCount, @P5CardCount AS CardCount;

BEGIN TRY
    EXEC dbo.usp_RecordPayment
        @ReservationID = @P5CashReservationID,
        @PaidAmount = @P5WrongAmount,
        @PaymentMethod = N'CASH',
        @CashReceived = @P5CashTendered,
        @PaymentID = @P5RejectedPaymentID OUTPUT;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51403
        THROW;

    SET @P5WrongAmountRejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    EXEC dbo.usp_RecordPayment
        @ReservationID = @P5PaidReservationID,
        @PaidAmount = @P5AlreadyPaidTotal,
        @PaymentMethod = N'CARD',
        @SimulatedAuthorizationCode = N'SIM-P5-DUPLICATE',
        @PaymentID = @P5RejectedPaymentID OUTPUT;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51404
        THROW;

    SET @P5DuplicateRejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT N'After rejected payments' AS TestStage,
       (SELECT COUNT(*) FROM dbo.Payment) AS PaymentCount,
       (SELECT COUNT(*) FROM dbo.CashPayment) AS CashCount,
       (SELECT COUNT(*) FROM dbo.CardPayment) AS CardCount,
       @@TRANCOUNT AS OpenTransactions;

IF @P5WrongAmountRejected = 0 OR @P5DuplicateRejected = 0 OR @@TRANCOUNT <> 0
   OR @P5PaymentCount <> (SELECT COUNT(*) FROM dbo.Payment)
   OR @P5CashCount <> (SELECT COUNT(*) FROM dbo.CashPayment)
   OR @P5CardCount <> (SELECT COUNT(*) FROM dbo.CardPayment)
    THROW 51942, 'The invalid payments were not rejected cleanly.', 1;

BEGIN TRY
    -- Keep the successful examples visible until the test restores the seed.
    BEGIN TRANSACTION;

    EXEC dbo.usp_RecordPayment
        @ReservationID = @P5CashReservationID,
        @PaidAmount = @P5UnpaidCashTotal,
        @PaymentMethod = N'CASH',
        @CashReceived = @P5CashTendered,
        @PaymentID = @P5CashPaymentID OUTPUT;

    EXEC dbo.usp_RecordPayment
        @ReservationID = @P5CardReservationID,
        @PaidAmount = @P5UnpaidCardTotal,
        @PaymentMethod = N'CARD',
        @SimulatedAuthorizationCode = N'SIM-P5-APPROVED',
        @PaymentID = @P5CardPaymentID OUTPUT;

    SELECT p.PaymentID, p.ReservationID, p.PaidAmount, i.FinalTotal,
           CASE WHEN cp.PaymentID IS NOT NULL THEN N'CASH' ELSE N'CARD' END AS PaymentMethod,
           cp.CashReceived, cp.CashReceived - p.PaidAmount AS ChangeAmount,
           card.SimulatedAuthorizationCode
    FROM dbo.Payment AS p
    JOIN dbo.Rental AS r ON r.ReservationID = p.ReservationID
    JOIN dbo.Invoice AS i ON i.RentalID = r.RentalID
    LEFT JOIN dbo.CashPayment AS cp ON cp.PaymentID = p.PaymentID
    LEFT JOIN dbo.CardPayment AS card ON card.PaymentID = p.PaymentID
    WHERE p.PaymentID IN (@P5CashPaymentID, @P5CardPaymentID)
    ORDER BY p.PaymentID;

    IF NOT EXISTS
    (
        SELECT 1
        FROM dbo.Payment AS p JOIN dbo.CashPayment AS cp ON cp.PaymentID = p.PaymentID
        WHERE p.PaymentID = @P5CashPaymentID AND p.PaidAmount = @P5UnpaidCashTotal
          AND cp.CashReceived - p.PaidAmount = 100
    )
       OR NOT EXISTS
       (
           SELECT 1
           FROM dbo.Payment AS p JOIN dbo.CardPayment AS card ON card.PaymentID = p.PaymentID
           WHERE p.PaymentID = @P5CardPaymentID AND p.PaidAmount = @P5UnpaidCardTotal
             AND card.SimulatedAuthorizationCode = N'SIM-P5-APPROVED'
       )
       OR EXISTS (SELECT 1 FROM dbo.CardPayment WHERE PaymentID = @P5CashPaymentID)
       OR EXISTS (SELECT 1 FROM dbo.CashPayment WHERE PaymentID = @P5CardPaymentID)
        THROW 51943, 'The successful payments did not have the expected subtypes.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;
END CATCH;

SELECT N'After cleanup' AS TestStage,
       (SELECT COUNT(*) FROM dbo.Payment) AS PaymentCount,
       (SELECT COUNT(*) FROM dbo.CashPayment) AS CashCount,
       (SELECT COUNT(*) FROM dbo.CardPayment) AS CardCount;
GO

PRINT N'=== P6 dbo.usp_BatchCancelReservations ===';

DECLARE @P6Candidates TABLE (ReservationID INT PRIMARY KEY);
DECLARE @P6ConfirmedID INT;
DECLARE @P6ConvertedID INT;
DECLARE @P6InvalidBatch NVARCHAR(MAX);
DECLARE @P6ValidBatch NVARCHAR(MAX);
DECLARE @P6CancelledCount INT;
DECLARE @P6WasRejected BIT = 0;
DECLARE @P6ConfirmedBefore INT =
    (SELECT COUNT(*) FROM dbo.Reservation WHERE ReservationStatus = N'CONFIRMED');
DECLARE @P6CancelledBefore INT =
    (SELECT COUNT(*) FROM dbo.Reservation WHERE ReservationStatus = N'CANCELLED');

INSERT INTO @P6Candidates (ReservationID)
SELECT TOP (3) ReservationID
FROM dbo.Reservation
WHERE ReservationStatus = N'CONFIRMED'
ORDER BY ReservationID;

SELECT @P6ConfirmedID = MIN(ReservationID) FROM @P6Candidates;
SELECT @P6ConvertedID = MIN(ReservationID)
FROM dbo.Reservation
WHERE ReservationStatus = N'CONVERTED';

IF (SELECT COUNT(*) FROM @P6Candidates) <> 3 OR @P6ConvertedID IS NULL
    THROW 51951, 'P6 requires three confirmed reservations and one converted reservation.', 1;

SET @P6InvalidBatch = CONCAT(N'[', @P6ConfirmedID, N',', @P6ConvertedID, N']');
SELECT @P6ValidBatch = N'['
       + STRING_AGG(CONVERT(NVARCHAR(MAX), ReservationID), N',')
            WITHIN GROUP (ORDER BY ReservationID)
       + N']'
FROM @P6Candidates;

SELECT N'Before cancellation' AS TestStage,
       @P6ConfirmedBefore AS ConfirmedCount,
       @P6CancelledBefore AS CancelledCount;

BEGIN TRY
    EXEC dbo.usp_BatchCancelReservations
        @ReservationIdsJson = @P6InvalidBatch,
        @CancelledCount = @P6CancelledCount OUTPUT;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51504
        THROW;

    SET @P6WasRejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT N'After rejected batch' AS TestStage, ReservationID, ReservationStatus,
       @@TRANCOUNT AS OpenTransactions
FROM dbo.Reservation
WHERE ReservationID IN (@P6ConfirmedID, @P6ConvertedID)
ORDER BY ReservationID;

IF @P6WasRejected = 0 OR @@TRANCOUNT <> 0
   OR NOT EXISTS
   (
       SELECT 1 FROM dbo.Reservation
       WHERE ReservationID = @P6ConfirmedID AND ReservationStatus = N'CONFIRMED'
   )
   OR NOT EXISTS
   (
       SELECT 1 FROM dbo.Reservation
       WHERE ReservationID = @P6ConvertedID AND ReservationStatus = N'CONVERTED'
   )
   OR @P6ConfirmedBefore <> (SELECT COUNT(*) FROM dbo.Reservation WHERE ReservationStatus = N'CONFIRMED')
   OR @P6CancelledBefore <> (SELECT COUNT(*) FROM dbo.Reservation WHERE ReservationStatus = N'CANCELLED')
    THROW 51952, 'The rejected batch failed to restore the reservation statuses.', 1;

BEGIN TRY
    -- Inspect the successful batch and restore the seed afterwards.
    BEGIN TRANSACTION;

    EXEC dbo.usp_BatchCancelReservations
        @ReservationIdsJson = @P6ValidBatch,
        @CancelledCount = @P6CancelledCount OUTPUT;

    SELECT N'After valid batch' AS TestStage, @P6CancelledCount AS CancelledByBatch,
           (SELECT COUNT(*) FROM dbo.Reservation WHERE ReservationStatus = N'CONFIRMED') AS ConfirmedCount,
           (SELECT COUNT(*) FROM dbo.Reservation WHERE ReservationStatus = N'CANCELLED') AS CancelledCount;

    SELECT res.ReservationID, res.ReservationStatus
    FROM dbo.Reservation AS res
    JOIN @P6Candidates AS c ON c.ReservationID = res.ReservationID
    ORDER BY res.ReservationID;

    IF @P6CancelledCount <> 3 OR EXISTS
    (
        SELECT 1
        FROM dbo.Reservation AS res
        JOIN @P6Candidates AS c ON c.ReservationID = res.ReservationID
        WHERE res.ReservationStatus <> N'CANCELLED'
    )
        THROW 51953, 'The valid batch did not cancel all selected reservations.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;
END CATCH;

SELECT N'After cleanup' AS TestStage,
       (SELECT COUNT(*) FROM dbo.Reservation WHERE ReservationStatus = N'CONFIRMED') AS ConfirmedCount,
       (SELECT COUNT(*) FROM dbo.Reservation WHERE ReservationStatus = N'CANCELLED') AS CancelledCount,
       (SELECT COUNT(*) FROM dbo.Reservation) AS TotalReservations;
GO

PRINT N'=== P7 dbo.usp_SearchAvailableVehicles ===';

DECLARE @P7PickupAt DATETIME2(0) = '2027-02-01T09:00:00';
DECLARE @P7ReturnAt DATETIME2(0) = '2027-02-02T09:00:00';
DECLARE @P7MiniCategoryID INT =
    (SELECT VehicleCategoryID FROM dbo.VehicleCategory WHERE CategoryName = N'Mini');

DECLARE @P7Page TABLE
(
    VehicleID INT PRIMARY KEY,
    RegistrationPlate NVARCHAR(20),
    Make NVARCHAR(60),
    Model NVARCHAR(60),
    CategoryName NVARCHAR(60),
    PricingPlanID INT,
    DailyRate DECIMAL(12,2),
    BillableDays INT,
    BaseRentalEstimate DECIMAL(23,2),
    TotalMatchCount BIGINT
);

DECLARE @P7FirstPageIDs TABLE (VehicleID INT PRIMARY KEY);

IF @P7MiniCategoryID IS NULL
    THROW 51961, 'P7 requires the seeded Mini category.', 1;

INSERT INTO @P7Page
EXEC dbo.usp_SearchAvailableVehicles
    @PlannedPickupAt = @P7PickupAt,
    @PlannedReturnAt = @P7ReturnAt,
    @SortBy = N'PRICE_DESC',
    @PageNumber = 1,
    @PageSize = 1;

SELECT N'Highest unfiltered daily price' AS TestStage, *
FROM @P7Page;

IF (SELECT COUNT(*) FROM @P7Page) <> 1
   OR EXISTS (SELECT 1 FROM @P7Page WHERE TotalMatchCount <> 135 OR DailyRate <> 5450.00)
    THROW 51962, 'The unfiltered count or price-descending sort was incorrect.', 1;

DELETE FROM @P7Page;

INSERT INTO @P7Page
EXEC dbo.usp_SearchAvailableVehicles
    @PlannedPickupAt = @P7PickupAt,
    @PlannedReturnAt = @P7ReturnAt,
    @VehicleCategoryID = @P7MiniCategoryID,
    @SearchText = N'Hyundai',
    @MaxDailyRate = 1100.00,
    @SortBy = N'NAME_ASC',
    @PageNumber = 1,
    @PageSize = 2;

SELECT N'Filtered page 1' AS TestStage, *
FROM @P7Page
ORDER BY VehicleID;

IF (SELECT COUNT(*) FROM @P7Page) <> 2
   OR EXISTS
   (
       SELECT 1 FROM @P7Page
       WHERE Make <> N'Hyundai' OR CategoryName <> N'Mini'
          OR TotalMatchCount <> 3 OR DailyRate <> 1100.00
   )
    THROW 51963, 'The first filtered page was incorrect.', 1;

INSERT INTO @P7FirstPageIDs (VehicleID)
SELECT VehicleID FROM @P7Page;

DELETE FROM @P7Page;

INSERT INTO @P7Page
EXEC dbo.usp_SearchAvailableVehicles
    @PlannedPickupAt = @P7PickupAt,
    @PlannedReturnAt = @P7ReturnAt,
    @VehicleCategoryID = @P7MiniCategoryID,
    @SearchText = N'Hyundai',
    @MaxDailyRate = 1100.00,
    @SortBy = N'NAME_ASC',
    @PageNumber = 2,
    @PageSize = 2;

SELECT N'Filtered page 2' AS TestStage, *
FROM @P7Page;

IF (SELECT COUNT(*) FROM @P7Page) <> 1
   OR EXISTS (SELECT 1 FROM @P7Page WHERE TotalMatchCount <> 3)
   OR EXISTS
   (
       SELECT 1 FROM @P7Page AS p
       JOIN @P7FirstPageIDs AS first_page ON first_page.VehicleID = p.VehicleID
   )
    THROW 51964, 'The second filtered page did not contain a distinct match.', 1;

DELETE FROM @P7Page;

INSERT INTO @P7Page
EXEC dbo.usp_SearchAvailableVehicles
    @PlannedPickupAt = @P7PickupAt,
    @PlannedReturnAt = @P7ReturnAt,
    @VehicleCategoryID = @P7MiniCategoryID,
    @SearchText = N'Hyundai',
    @MaxDailyRate = 1099.00;

SELECT N'Below the Mini price cap' AS TestStage, COUNT(*) AS ReturnedVehicles
FROM @P7Page;

IF EXISTS (SELECT 1 FROM @P7Page)
    THROW 51965, 'The daily price limit did not exclude the vehicles.', 1;
GO

PRINT N'=== P8 dbo.usp_StartRental ===';

DECLARE @P8PickupAt DATETIME2(0) = '2026-12-18T14:00:00';
DECLARE @P8PickupDate DATE = CONVERT(DATE, @P8PickupAt);
DECLARE @P8EmployeeID INT =
    (SELECT MIN(EmployeeID) FROM dbo.EmployeeRole WHERE RoleCode = N'RENTAL_AGENT');
DECLARE @P8InvalidReservationID INT;
DECLARE @P8InvalidOdometer INT;
DECLARE @P8ValidReservationID INT;
DECLARE @P8ValidOdometer INT;
DECLARE @P8RentalID INT;
DECLARE @P8Rejected BIT = 0;
DECLARE @P8RentalsBefore INT = (SELECT COUNT(*) FROM dbo.Rental);
DECLARE @P8InspectionsBefore INT = (SELECT COUNT(*) FROM dbo.RentalInspection);

SELECT TOP (1) @P8InvalidReservationID = res.ReservationID, @P8InvalidOdometer = v.CurrentOdometerKm
FROM dbo.Reservation AS res
JOIN dbo.Vehicle AS v ON v.VehicleID = res.VehicleID
WHERE res.ReservationStatus = N'CONFIRMED' AND res.CreatedAt <= @P8PickupAt
  AND v.OperationalStatus = N'ACTIVE'
  AND NOT EXISTS
  (
      SELECT 1 FROM dbo.DriverLicense AS dl
      WHERE dl.CustomerID = res.CustomerID AND dl.IssueDate <= @P8PickupDate AND dl.ExpiryDate >= @P8PickupDate
  )
ORDER BY res.ReservationID;

SELECT TOP (1) @P8ValidReservationID = res.ReservationID, @P8ValidOdometer = v.CurrentOdometerKm
FROM dbo.Reservation AS res
JOIN dbo.Vehicle AS v ON v.VehicleID = res.VehicleID
JOIN dbo.DriverLicense AS dl ON dl.CustomerID = res.CustomerID
WHERE res.ReservationStatus = N'CONFIRMED' AND res.CreatedAt <= @P8PickupAt
  AND v.OperationalStatus = N'ACTIVE' AND dl.IssueDate <= @P8PickupDate AND dl.ExpiryDate >= @P8PickupDate
  AND NOT EXISTS
  (
      SELECT 1 FROM dbo.Rental AS r JOIN dbo.Reservation AS open_res ON open_res.ReservationID = r.ReservationID
      WHERE open_res.VehicleID = v.VehicleID AND r.ActualReturnAt IS NULL
  )
ORDER BY res.ReservationID;

IF @P8InvalidReservationID IS NULL OR @P8ValidReservationID IS NULL OR @P8EmployeeID IS NULL
    THROW 51971, 'P8 requires confirmed reservations with and without a valid license.', 1;

SELECT N'Before handover' AS TestStage, @P8RentalsBefore AS RentalCount,
       @P8InspectionsBefore AS InspectionCount;

BEGIN TRY
    EXEC dbo.usp_StartRental
        @ReservationID = @P8InvalidReservationID, @PickupEmployeeID = @P8EmployeeID,
        @PickupOdometerKm = @P8InvalidOdometer, @PickupFuelLevelPercent = 90,
        @ActualPickupAt = @P8PickupAt, @RentalID = @P8RentalID OUTPUT;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51706
        THROW;

    SET @P8Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT N'After rejected handover' AS TestStage, res.ReservationID, res.ReservationStatus,
       (SELECT COUNT(*) FROM dbo.Rental) AS RentalCount,
       (SELECT COUNT(*) FROM dbo.RentalInspection) AS InspectionCount,
       @@TRANCOUNT AS OpenTransactions
FROM dbo.Reservation AS res WHERE res.ReservationID = @P8InvalidReservationID;

IF @P8Rejected = 0 OR @@TRANCOUNT <> 0 OR @P8RentalsBefore <> (SELECT COUNT(*) FROM dbo.Rental)
   OR @P8InspectionsBefore <> (SELECT COUNT(*) FROM dbo.RentalInspection)
   OR NOT EXISTS (SELECT 1 FROM dbo.Reservation WHERE ReservationID = @P8InvalidReservationID AND ReservationStatus = N'CONFIRMED')
    THROW 51972, 'The rejected handover changed the reservation or rental history.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.usp_StartRental
        @ReservationID = @P8ValidReservationID, @PickupEmployeeID = @P8EmployeeID,
        @PickupOdometerKm = @P8ValidOdometer, @PickupFuelLevelPercent = 90,
        @ActualPickupAt = @P8PickupAt, @ConditionNotes = N'Condition checked at handover.',
        @RentalID = @P8RentalID OUTPUT;

    SELECT N'After successful handover' AS TestStage,
           res.ReservationID, res.ReservationStatus, r.RentalID, r.ActualPickupAt,
           ri.InspectionType, ri.OdometerKm, ri.FuelLevelPercent
    FROM dbo.Rental AS r
    JOIN dbo.Reservation AS res ON res.ReservationID = r.ReservationID
    JOIN dbo.RentalInspection AS ri ON ri.RentalID = r.RentalID
    WHERE r.RentalID = @P8RentalID;

    IF NOT EXISTS
    (
        SELECT 1 FROM dbo.Rental AS r
        JOIN dbo.Reservation AS res ON res.ReservationID = r.ReservationID
        JOIN dbo.RentalInspection AS ri ON ri.RentalID = r.RentalID
        WHERE r.RentalID = @P8RentalID AND res.ReservationStatus = N'CONVERTED'
          AND ri.InspectionType = N'PICKUP' AND ri.OdometerKm = @P8ValidOdometer
          AND ri.FuelLevelPercent = 90
    )
        THROW 51973, 'The handover did not convert and inspect the reservation.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT N'P8 after cleanup' AS TestStage,
       (SELECT COUNT(*) FROM dbo.Rental) AS RentalCount,
       (SELECT COUNT(*) FROM dbo.RentalInspection) AS InspectionCount;
GO

PRINT N'=== P9 dbo.usp_SavePricingPlan ===';

DECLARE @P9CategoryID INT = (SELECT VehicleCategoryID FROM dbo.VehicleCategory WHERE CategoryName = N'Economy');
DECLARE @P9PlansBefore INT = (SELECT COUNT(*) FROM dbo.PricingPlan);
DECLARE @P9TestCategoryID INT;
DECLARE @P9OldPlanID INT;
DECLARE @P9NewPlanID INT;
DECLARE @P9RejectedPlanID INT;
DECLARE @P9Rejected BIT = 0;

IF @P9CategoryID IS NULL
    THROW 51974, 'P9 requires the seeded Economy price periods.', 1;

SELECT N'Before pricing change' AS TestStage, @P9PlansBefore AS PricingPlanCount;

BEGIN TRY
    EXEC dbo.usp_SavePricingPlan
        @Operation = N'CREATE', @PricingPlanID = @P9RejectedPlanID OUTPUT,
        @VehicleCategoryID = @P9CategoryID, @DailyRate = 1450.00,
        @RateStartDate = '20260602', @RateEndDate = '20260612';
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51809
        THROW;

    SET @P9Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT N'After rejected overlap' AS TestStage, COUNT(*) AS PricingPlanCount,
       @@TRANCOUNT AS OpenTransactions
FROM dbo.PricingPlan;

IF @P9Rejected = 0 OR @@TRANCOUNT <> 0 OR @P9PlansBefore <> (SELECT COUNT(*) FROM dbo.PricingPlan)
    THROW 51975, 'The overlapping period was not rolled back.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.VehicleCategory (CategoryName) VALUES (N'Workshop Courtesy');
    SET @P9TestCategoryID = CONVERT(INT, SCOPE_IDENTITY());

    EXEC dbo.usp_SavePricingPlan
        @Operation = N'CREATE', @PricingPlanID = @P9OldPlanID OUTPUT,
        @VehicleCategoryID = @P9TestCategoryID, @DailyRate = 1200.00, @RateStartDate = '20270101';

    EXEC dbo.usp_SavePricingPlan
        @Operation = N'CREATE', @PricingPlanID = @P9NewPlanID OUTPUT,
        @VehicleCategoryID = @P9TestCategoryID, @DailyRate = 1350.00, @RateStartDate = '20270201',
        @ClosePreviousOpenPlan = 1;

    SELECT PricingPlanID, DailyRate, RateStartDate, RateEndDate
    FROM dbo.PricingPlan WHERE VehicleCategoryID = @P9TestCategoryID
    ORDER BY RateStartDate;

    IF NOT EXISTS (SELECT 1 FROM dbo.PricingPlan WHERE PricingPlanID = @P9OldPlanID AND RateEndDate = '20270201')
       OR NOT EXISTS (SELECT 1 FROM dbo.PricingPlan WHERE PricingPlanID = @P9NewPlanID AND RateStartDate = '20270201' AND RateEndDate IS NULL)
        THROW 51976, 'The new plan did not close the previous period at the boundary.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT N'P9 after cleanup' AS TestStage, COUNT(*) AS PricingPlanCount FROM dbo.PricingPlan;
GO

PRINT N'=== P10 dbo.usp_SaveMaintenance ===';

DECLARE @P10OverlapVehicleID INT;
DECLARE @P10OverlapStart DATETIME2(0);
DECLARE @P10OverlapEnd DATETIME2(0);
DECLARE @P10VehicleID INT;
DECLARE @P10DamageReportID INT;
DECLARE @P10NewMaintenanceID INT;
DECLARE @P10CompletedMaintenanceID INT;
DECLARE @P10RejectedMaintenanceID INT;
DECLARE @P10VisitsBefore INT = (SELECT COUNT(*) FROM dbo.VehicleMaintenance);
DECLARE @P10Rejected BIT = 0;
DECLARE @P10FutureStart DATETIME2(0) = DATEADD(DAY, 90, SYSDATETIME());
DECLARE @P10FutureEnd DATETIME2(0) = DATEADD(HOUR, 4, @P10FutureStart);

SELECT TOP (1) @P10OverlapVehicleID = VehicleID,
       @P10OverlapStart = PlannedPickupAt, @P10OverlapEnd = PlannedReturnAt
FROM dbo.Reservation WHERE ReservationStatus = N'CONFIRMED'
ORDER BY ReservationID;

SELECT TOP (1) @P10VehicleID = v.VehicleID, @P10DamageReportID = dr.DamageReportID
FROM dbo.DamageReport AS dr
JOIN dbo.Rental AS r ON r.RentalID = dr.RentalID
JOIN dbo.Reservation AS res ON res.ReservationID = r.ReservationID
JOIN dbo.Vehicle AS v ON v.VehicleID = res.VehicleID
WHERE dr.VehicleMaintenanceID IS NULL AND v.OperationalStatus = N'ACTIVE'
ORDER BY dr.DamageReportID;

IF @P10OverlapVehicleID IS NULL OR @P10VehicleID IS NULL
    THROW 51977, 'P10 requires a confirmed booking and an unlinked damage report.', 1;

SELECT N'Before maintenance change' AS TestStage, @P10VisitsBefore AS MaintenanceCount;

BEGIN TRY
    EXEC dbo.usp_SaveMaintenance
        @Operation = N'CREATE', @VehicleMaintenanceID = @P10RejectedMaintenanceID OUTPUT,
        @VehicleID = @P10OverlapVehicleID, @Reason = N'Periodic safety inspection',
        @PlannedStartAt = @P10OverlapStart, @PlannedEndAt = @P10OverlapEnd;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 52009
        THROW;

    SET @P10Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT N'After rejected overlap' AS TestStage, COUNT(*) AS MaintenanceCount,
       @@TRANCOUNT AS OpenTransactions
FROM dbo.VehicleMaintenance;

IF @P10Rejected = 0 OR @@TRANCOUNT <> 0 OR @P10VisitsBefore <> (SELECT COUNT(*) FROM dbo.VehicleMaintenance)
    THROW 51978, 'The maintenance overlap was not rejected cleanly.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.usp_SaveMaintenance
        @Operation = N'CREATE', @VehicleMaintenanceID = @P10NewMaintenanceID OUTPUT,
        @VehicleID = @P10VehicleID, @Reason = N'Inspect reported cosmetic damage',
        @PlannedStartAt = @P10FutureStart, @PlannedEndAt = @P10FutureEnd,
        @DamageReportID = @P10DamageReportID;

    SELECT vm.VehicleMaintenanceID, vm.VehicleID, vm.Reason, dr.DamageReportID
    FROM dbo.VehicleMaintenance AS vm
    JOIN dbo.DamageReport AS dr ON dr.VehicleMaintenanceID = vm.VehicleMaintenanceID
    WHERE vm.VehicleMaintenanceID = @P10NewMaintenanceID;

    IF NOT EXISTS
    (
        SELECT 1 FROM dbo.DamageReport
        WHERE DamageReportID = @P10DamageReportID AND VehicleMaintenanceID = @P10NewMaintenanceID
    )
        THROW 51979, 'The damage report did not link to the matching vehicle maintenance.', 1;

    EXEC dbo.usp_SaveMaintenance
        @Operation = N'DELETE', @VehicleMaintenanceID = @P10NewMaintenanceID OUTPUT;

    SELECT N'After deleting the planned visit' AS TestStage, DamageReportID, VehicleMaintenanceID
    FROM dbo.DamageReport WHERE DamageReportID = @P10DamageReportID;

    IF NOT EXISTS (SELECT 1 FROM dbo.DamageReport WHERE DamageReportID = @P10DamageReportID AND VehicleMaintenanceID IS NULL)
        THROW 51980, 'The damage report should remain after its planned visit is deleted.', 1;

    EXEC dbo.usp_SaveMaintenance
        @Operation = N'CREATE', @VehicleMaintenanceID = @P10CompletedMaintenanceID OUTPUT,
        @VehicleID = @P10VehicleID, @Reason = N'Oil and filter service',
        @PlannedStartAt = '2026-03-02T09:00:00', @PlannedEndAt = '2026-03-02T12:00:00';

    EXEC dbo.usp_SaveMaintenance
        @Operation = N'COMPLETE', @VehicleMaintenanceID = @P10CompletedMaintenanceID OUTPUT,
        @ActualEndAt = '2026-03-02T11:45:00', @ServiceCost = 1250.00;

    SELECT VehicleMaintenanceID, ActualEndAt, ServiceCost
    FROM dbo.VehicleMaintenance WHERE VehicleMaintenanceID = @P10CompletedMaintenanceID;

    IF NOT EXISTS
    (
        SELECT 1 FROM dbo.VehicleMaintenance WHERE VehicleMaintenanceID = @P10CompletedMaintenanceID
          AND ActualEndAt = '2026-03-02T11:45:00' AND ServiceCost = 1250.00
    )
        THROW 51981, 'The completed service did not record its cost and actual end time.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT N'P10 after cleanup' AS TestStage,
       (SELECT COUNT(*) FROM dbo.VehicleMaintenance) AS MaintenanceCount,
       (SELECT COUNT(*) FROM dbo.DamageReport) AS DamageReportCount;
GO

PRINT N'=== P11 dbo.usp_SaveVehicle ===';

DECLARE @P11CategoryID INT = (SELECT VehicleCategoryID FROM dbo.VehicleCategory WHERE CategoryName = N'Mini');
DECLARE @P11DuplicatePlate NVARCHAR(20) = (SELECT MIN(RegistrationPlate) FROM dbo.Vehicle);
DECLARE @P11NewVehicleID INT;
DECLARE @P11RejectedVehicleID INT;
DECLARE @P11VehiclesBefore INT = (SELECT COUNT(*) FROM dbo.Vehicle);
DECLARE @P11Rejected BIT = 0;

IF @P11CategoryID IS NULL OR @P11DuplicatePlate IS NULL
    THROW 51982, 'P11 requires a seeded category and vehicle.', 1;

SELECT N'Before vehicle changes' AS TestStage, @P11VehiclesBefore AS VehicleCount;

BEGIN TRY
    EXEC dbo.usp_SaveVehicle
        @Operation = N'CREATE', @VehicleID = @P11RejectedVehicleID OUTPUT,
        @VehicleCategoryID = @P11CategoryID, @RegistrationPlate = @P11DuplicatePlate,
        @Make = N'Hyundai', @Model = N'i10', @ModelYear = 2025, @CurrentOdometerKm = 4200;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 52107
        THROW;

    SET @P11Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT N'After rejected duplicate plate' AS TestStage, COUNT(*) AS VehicleCount,
       @@TRANCOUNT AS OpenTransactions
FROM dbo.Vehicle;

IF @P11Rejected = 0 OR @@TRANCOUNT <> 0 OR @P11VehiclesBefore <> (SELECT COUNT(*) FROM dbo.Vehicle)
    THROW 51983, 'The duplicate plate was not rejected cleanly.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.usp_SaveVehicle
        @Operation = N'CREATE', @VehicleID = @P11NewVehicleID OUTPUT,
        @VehicleCategoryID = @P11CategoryID, @RegistrationPlate = N'34 BVL 611',
        @Make = N'Hyundai', @Model = N'i10', @ModelYear = 2025, @CurrentOdometerKm = 4200;

    EXEC dbo.usp_SaveVehicle
        @Operation = N'UPDATE', @VehicleID = @P11NewVehicleID OUTPUT,
        @RegistrationPlate = N'34 BVL 611', @Make = N'Hyundai', @Model = N'i10',
        @ModelYear = 2025, @CurrentOdometerKm = 4800;

    SELECT N'After fleet update' AS TestStage, VehicleID, RegistrationPlate,
           CurrentOdometerKm, OperationalStatus
    FROM dbo.Vehicle WHERE VehicleID = @P11NewVehicleID;

    EXEC dbo.usp_SaveVehicle @Operation = N'DELETE', @VehicleID = @P11NewVehicleID OUTPUT;

    SELECT N'After retirement' AS TestStage, VehicleID, RegistrationPlate, OperationalStatus
    FROM dbo.Vehicle WHERE VehicleID = @P11NewVehicleID;

    IF NOT EXISTS
    (
        SELECT 1 FROM dbo.Vehicle
        WHERE VehicleID = @P11NewVehicleID AND CurrentOdometerKm = 4800 AND OperationalStatus = N'RETIRED'
    )
        THROW 51984, 'The fleet record was not updated and retained as retired.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT N'P11 after cleanup' AS TestStage, COUNT(*) AS VehicleCount FROM dbo.Vehicle;
GO

PRINT N'=== P12 dbo.usp_SaveVehicleCategory ===';

DECLARE @P12UsedCategoryID INT = (SELECT VehicleCategoryID FROM dbo.VehicleCategory WHERE CategoryName = N'Mini');
DECLARE @P12NewCategoryID INT;
DECLARE @P12CategoriesBefore INT = (SELECT COUNT(*) FROM dbo.VehicleCategory);
DECLARE @P12Rejected BIT = 0;

IF @P12UsedCategoryID IS NULL
    THROW 51985, 'P12 requires a seeded category that is in use.', 1;

SELECT N'Before category changes' AS TestStage, @P12CategoriesBefore AS CategoryCount;

BEGIN TRY
    EXEC dbo.usp_SaveVehicleCategory @Operation = N'DELETE', @VehicleCategoryID = @P12UsedCategoryID OUTPUT;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 52202
        THROW;

    SET @P12Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT N'After rejected category deletion' AS TestStage, VehicleCategoryID, CategoryName
FROM dbo.VehicleCategory WHERE VehicleCategoryID = @P12UsedCategoryID;

IF @P12Rejected = 0 OR @P12CategoriesBefore <> (SELECT COUNT(*) FROM dbo.VehicleCategory)
    THROW 51986, 'The category in use was not protected.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.usp_SaveVehicleCategory
        @Operation = N'CREATE', @VehicleCategoryID = @P12NewCategoryID OUTPUT,
        @CategoryName = N'Airport Shuttle';

    EXEC dbo.usp_SaveVehicleCategory
        @Operation = N'UPDATE', @VehicleCategoryID = @P12NewCategoryID OUTPUT,
        @CategoryName = N'Airport Passenger Van';

    SELECT N'After category update' AS TestStage, VehicleCategoryID, CategoryName
    FROM dbo.VehicleCategory WHERE VehicleCategoryID = @P12NewCategoryID;

    IF NOT EXISTS
    (
        SELECT 1 FROM dbo.VehicleCategory
        WHERE VehicleCategoryID = @P12NewCategoryID AND CategoryName = N'Airport Passenger Van'
    )
        THROW 51987, 'The temporary category was not renamed.', 1;

    EXEC dbo.usp_SaveVehicleCategory @Operation = N'DELETE', @VehicleCategoryID = @P12NewCategoryID OUTPUT;

    SELECT N'After deleting the temporary category' AS TestStage, COUNT(*) AS TemporaryCategoryCount
    FROM dbo.VehicleCategory WHERE VehicleCategoryID = @P12NewCategoryID;

    IF EXISTS (SELECT 1 FROM dbo.VehicleCategory WHERE VehicleCategoryID = @P12NewCategoryID)
        THROW 51988, 'The unused category was not deleted.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT N'P12 after cleanup' AS TestStage, COUNT(*) AS CategoryCount FROM dbo.VehicleCategory;
GO

PRINT N'=== T1 dbo.trg_Customer_AuditUpdateDelete ===';

DECLARE @T1BaselineAuditID BIGINT = (SELECT COALESCE(MAX(AuditLogID), 0) FROM dbo.AuditLog);
DECLARE @T1Customers TABLE (CustomerID INT PRIMARY KEY);

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Customer (FirstName, LastName, Email)
    OUTPUT inserted.CustomerID INTO @T1Customers (CustomerID)
    VALUES (N'Audrey', N'Lane', N'audrey.lane.t1@customer.example.com'),
           (N'Felix', N'Blake', N'felix.blake.t1@customer.example.com');

    SELECT N'T1 before changes' AS TestStage, c.CustomerID, c.Email
    FROM dbo.Customer AS c JOIN @T1Customers AS t ON t.CustomerID = c.CustomerID
    ORDER BY c.CustomerID;

    UPDATE c
    SET Email = CONCAT(c.FirstName, N'.', c.LastName, N'@updated.example.com')
    FROM dbo.Customer AS c JOIN @T1Customers AS t ON t.CustomerID = c.CustomerID;

    DELETE c
    FROM dbo.Customer AS c JOIN @T1Customers AS t ON t.CustomerID = c.CustomerID;

    SELECT N'T1 after update and delete' AS TestStage, RecordKey, ActionType,
           OldValues, NewValues, ChangedAt, ChangedBy
    FROM dbo.AuditLog
    WHERE AuditLogID > @T1BaselineAuditID AND TableName = N'Customer'
    ORDER BY AuditLogID;

    IF 2 <> (SELECT COUNT(*) FROM dbo.AuditLog
             WHERE AuditLogID > @T1BaselineAuditID AND TableName = N'Customer' AND ActionType = N'UPDATE'
               AND JSON_VALUE(OldValues, '$.Email') <> JSON_VALUE(NewValues, '$.Email'))
       OR 2 <> (SELECT COUNT(*) FROM dbo.AuditLog
                WHERE AuditLogID > @T1BaselineAuditID AND TableName = N'Customer' AND ActionType = N'DELETE'
                  AND JSON_VALUE(OldValues, '$.Email') LIKE N'%@updated.example.com' AND NewValues IS NULL)
        THROW 52401, 'T1 did not audit both rows for both operations.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

PRINT N'=== T2 dbo.trg_PricingPlan_PreventOverlap ===';

DECLARE @T2CategoryID INT = (SELECT VehicleCategoryID FROM dbo.VehicleCategory WHERE CategoryName = N'Economy');
DECLARE @T2Baseline INT = (SELECT COUNT(*) FROM dbo.PricingPlan);
DECLARE @T2NewPlans TABLE (PricingPlanID INT PRIMARY KEY);
DECLARE @T2Rejected BIT = 0;

IF @T2CategoryID IS NULL
    THROW 52402, 'T2 requires the seeded Economy category.', 1;

SELECT N'T2 before changes' AS TestStage, @T2Baseline AS PricingPlanCount;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.PricingPlan (VehicleCategoryID, DailyRate, RateStartDate, RateEndDate)
    OUTPUT inserted.PricingPlanID INTO @T2NewPlans (PricingPlanID)
    VALUES (@T2CategoryID, 950.00, '20250101', '20250201'),
           (@T2CategoryID, 990.00, '20250201', '20250301');

    UPDATE p SET DailyRate = p.DailyRate + 25.00
    FROM dbo.PricingPlan AS p JOIN @T2NewPlans AS t ON t.PricingPlanID = p.PricingPlanID;

    SELECT N'T2 accepted adjacent periods' AS TestStage, p.PricingPlanID, p.DailyRate, p.RateStartDate, p.RateEndDate
    FROM dbo.PricingPlan AS p JOIN @T2NewPlans AS t ON t.PricingPlanID = p.PricingPlanID
    ORDER BY p.RateStartDate;

    IF @T2Baseline + 2 <> (SELECT COUNT(*) FROM dbo.PricingPlan)
        THROW 52403, 'T2 did not accept both adjacent pricing periods.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.PricingPlan (VehicleCategoryID, DailyRate, RateStartDate, RateEndDate)
    VALUES (@T2CategoryID, 950.00, '20250401', '20250501'),
           (@T2CategoryID, 1310.00, '20260602', '20260612');

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 52301
        THROW;

    SET @T2Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT N'T2 after rejected overlap' AS TestStage, COUNT(*) AS PricingPlanCount,
       @@TRANCOUNT AS OpenTransactions
FROM dbo.PricingPlan;

IF @T2Rejected = 0 OR @@TRANCOUNT <> 0 OR @T2Baseline <> (SELECT COUNT(*) FROM dbo.PricingPlan)
    THROW 52404, 'T2 did not roll back the overlapping batch.', 1;
GO

PRINT N'=== T3 dbo.trg_RentalInspection_ValidateOdometer ===';

DECLARE @T3Rentals TABLE (RentalID INT PRIMARY KEY, PickupOdometerKm INT NOT NULL);
DECLARE @T3Baseline INT = (SELECT COUNT(*) FROM dbo.RentalInspection);
DECLARE @T3InvalidRentalID INT;
DECLARE @T3Rejected BIT = 0;

INSERT INTO @T3Rentals (RentalID, PickupOdometerKm)
SELECT TOP (2) r.RentalID, pi.OdometerKm
FROM dbo.Rental AS r
JOIN dbo.RentalInspection AS pi ON pi.RentalID = r.RentalID AND pi.InspectionType = N'PICKUP'
WHERE r.ActualReturnAt IS NULL AND pi.OdometerKm > 0
ORDER BY r.RentalID;

IF (SELECT COUNT(*) FROM @T3Rentals) <> 2
    THROW 52405, 'T3 requires two seeded pickup readings for open rentals.', 1;

SELECT @T3InvalidRentalID = MIN(RentalID) FROM @T3Rentals;

SELECT N'T3 before changes' AS TestStage, RentalID, PickupOdometerKm
FROM @T3Rentals ORDER BY RentalID;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.RentalInspection (RentalID, InspectionType, OdometerKm, FuelLevelPercent)
    SELECT RentalID, N'RETURN', PickupOdometerKm + 100, 80.00
    FROM @T3Rentals;

    UPDATE ri SET OdometerKm = ri.OdometerKm + 20
    FROM dbo.RentalInspection AS ri JOIN @T3Rentals AS t ON t.RentalID = ri.RentalID
    WHERE ri.InspectionType = N'RETURN';

    SELECT N'T3 accepted both return readings' AS TestStage, ri.RentalID,
           t.PickupOdometerKm, ri.OdometerKm AS ReturnOdometerKm,
           ri.OdometerKm - t.PickupOdometerKm AS DistanceDrivenKm
    FROM dbo.RentalInspection AS ri JOIN @T3Rentals AS t ON t.RentalID = ri.RentalID
    WHERE ri.InspectionType = N'RETURN' ORDER BY ri.RentalID;

    IF 2 <> (SELECT COUNT(*) FROM dbo.RentalInspection AS ri
             JOIN @T3Rentals AS t ON t.RentalID = ri.RentalID
             WHERE ri.InspectionType = N'RETURN' AND ri.OdometerKm = t.PickupOdometerKm + 120)
        THROW 52406, 'T3 did not accept the valid readings for both rentals.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.RentalInspection (RentalID, InspectionType, OdometerKm, FuelLevelPercent)
    SELECT RentalID, N'RETURN',
           CASE WHEN RentalID = @T3InvalidRentalID THEN PickupOdometerKm - 1 ELSE PickupOdometerKm + 100 END,
           80.00
    FROM @T3Rentals;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 52302
        THROW;

    SET @T3Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT N'T3 after rejected readings' AS TestStage, COUNT(*) AS InspectionCount,
       @@TRANCOUNT AS OpenTransactions
FROM dbo.RentalInspection;

IF @T3Rejected = 0 OR @@TRANCOUNT <> 0 OR @T3Baseline <> (SELECT COUNT(*) FROM dbo.RentalInspection)
    THROW 52407, 'T3 did not roll back the invalid batch.', 1;
GO

PRINT N'=== T4 dbo.trg_InvoiceLine_UpdateFinalTotal ===';

DECLARE @T4Invoices TABLE
(
    InvoiceNumber INT PRIMARY KEY,
    OriginalTotal DECIMAL(23,2) NOT NULL,
    ExtraLineNo INT NOT NULL
);

INSERT INTO @T4Invoices (InvoiceNumber, OriginalTotal, ExtraLineNo)
SELECT TOP (2) i.InvoiceNumber, i.FinalTotal, lines.LastLineNo + 1
FROM dbo.Invoice AS i
JOIN dbo.Rental AS r ON r.RentalID = i.RentalID
CROSS APPLY
(
    SELECT MAX(il.[LineNo]) AS LastLineNo
    FROM dbo.InvoiceLine AS il WHERE il.InvoiceNumber = i.InvoiceNumber
) AS lines
WHERE lines.LastLineNo IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM dbo.Payment AS p WHERE p.ReservationID = r.ReservationID)
ORDER BY i.InvoiceNumber;

IF (SELECT COUNT(*) FROM @T4Invoices) <> 2
    THROW 52408, 'T4 requires two seeded unpaid invoices.', 1;

SELECT N'T4 before line changes' AS TestStage, InvoiceNumber, OriginalTotal
FROM @T4Invoices ORDER BY InvoiceNumber;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.InvoiceLine
        (InvoiceNumber, [LineNo], ChargeType, Description, BillingQuantity, BillingUnit, UnitPrice)
    SELECT InvoiceNumber, ExtraLineNo, N'ADDITIONAL_SERVICE', N'Phone Mount', 1, N'ITEM', 50.00
    FROM @T4Invoices;

    SELECT N'T4 after inserting lines' AS TestStage, i.InvoiceNumber, t.OriginalTotal, i.FinalTotal
    FROM dbo.Invoice AS i JOIN @T4Invoices AS t ON t.InvoiceNumber = i.InvoiceNumber
    ORDER BY i.InvoiceNumber;

    IF EXISTS (SELECT 1 FROM dbo.Invoice AS i JOIN @T4Invoices AS t ON t.InvoiceNumber = i.InvoiceNumber
               WHERE i.FinalTotal <> t.OriginalTotal + 50.00)
        THROW 52409, 'T4 did not add both inserted line amounts.', 1;

    UPDATE il SET UnitPrice = 75.00
    FROM dbo.InvoiceLine AS il
    JOIN @T4Invoices AS t ON t.InvoiceNumber = il.InvoiceNumber AND t.ExtraLineNo = il.[LineNo];

    SELECT N'T4 after updating lines' AS TestStage, i.InvoiceNumber, t.OriginalTotal, i.FinalTotal
    FROM dbo.Invoice AS i JOIN @T4Invoices AS t ON t.InvoiceNumber = i.InvoiceNumber
    ORDER BY i.InvoiceNumber;

    IF EXISTS (SELECT 1 FROM dbo.Invoice AS i JOIN @T4Invoices AS t ON t.InvoiceNumber = i.InvoiceNumber
               WHERE i.FinalTotal <> t.OriginalTotal + 75.00)
        THROW 52410, 'T4 did not apply both line price changes.', 1;

    DELETE il
    FROM dbo.InvoiceLine AS il
    JOIN @T4Invoices AS t ON t.InvoiceNumber = il.InvoiceNumber AND t.ExtraLineNo = il.[LineNo];

    SELECT N'T4 after deleting lines' AS TestStage, i.InvoiceNumber, t.OriginalTotal, i.FinalTotal
    FROM dbo.Invoice AS i JOIN @T4Invoices AS t ON t.InvoiceNumber = i.InvoiceNumber
    ORDER BY i.InvoiceNumber;

    IF EXISTS (SELECT 1 FROM dbo.Invoice AS i JOIN @T4Invoices AS t ON t.InvoiceNumber = i.InvoiceNumber
               WHERE i.FinalTotal <> t.OriginalTotal)
        THROW 52411, 'T4 did not subtract both deleted line amounts.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

PRINT N'=== T5 dbo.trg_Vehicle_SoftDelete ===';

DECLARE @T5Vehicles TABLE (VehicleID INT PRIMARY KEY);
DECLARE @T5CategoryID INT = (SELECT VehicleCategoryID FROM dbo.VehicleCategory WHERE CategoryName = N'Mini');

IF @T5CategoryID IS NULL
    THROW 52412, 'T5 requires the seeded Mini category.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Vehicle
        (VehicleCategoryID, RegistrationPlate, Make, Model, ModelYear, CurrentOdometerKm)
    OUTPUT inserted.VehicleID INTO @T5Vehicles (VehicleID)
    VALUES (@T5CategoryID, N'34 RCL 821', N'Hyundai', N'i10', 2024, 24620),
           (@T5CategoryID, N'34 MLR 626', N'Kia', N'Picanto', 2025, 15280);

    SELECT N'T5 before delete' AS TestStage, v.VehicleID, v.RegistrationPlate, v.OperationalStatus
    FROM dbo.Vehicle AS v JOIN @T5Vehicles AS t ON t.VehicleID = v.VehicleID
    ORDER BY v.VehicleID;

    DELETE v
    FROM dbo.Vehicle AS v JOIN @T5Vehicles AS t ON t.VehicleID = v.VehicleID;

    SELECT N'T5 after delete' AS TestStage, v.VehicleID, v.RegistrationPlate, v.OperationalStatus
    FROM dbo.Vehicle AS v JOIN @T5Vehicles AS t ON t.VehicleID = v.VehicleID
    ORDER BY v.VehicleID;

    IF 2 <> (SELECT COUNT(*) FROM dbo.Vehicle AS v JOIN @T5Vehicles AS t ON t.VehicleID = v.VehicleID
             WHERE v.OperationalStatus = N'RETIRED')
        THROW 52413, 'T5 did not retain both deleted vehicles as retired.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT N'After trigger test cleanup' AS TestStage,
       (SELECT COUNT(*) FROM dbo.Customer) AS CustomerCount,
       (SELECT COUNT(*) FROM dbo.PricingPlan) AS PricingPlanCount,
       (SELECT COUNT(*) FROM dbo.RentalInspection) AS InspectionCount,
       (SELECT COUNT(*) FROM dbo.InvoiceLine) AS InvoiceLineCount,
       (SELECT COUNT(*) FROM dbo.Vehicle) AS VehicleCount;
GO

PRINT N'=== I1 IX_Reservation_Vehicle_PlannedPickupAt ===';

DECLARE @I1VehicleID INT =
    (SELECT VehicleID FROM dbo.Vehicle WHERE RegistrationPlate = N'34 FCR 865');
DECLARE @I1PickupAt DATETIME2(0) = '2026-04-09T09:00:00';
DECLARE @I1ReturnAt DATETIME2(0) = '2026-04-24T09:00:00';

IF @I1VehicleID IS NULL
    THROW 52501, 'The I1 benchmark vehicle was not found.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    ALTER INDEX IX_Reservation_Vehicle_PlannedPickupAt ON dbo.Reservation DISABLE;

    PRINT N'I1 BEFORE: Reservation, index disabled';
    SET STATISTICS IO ON;
    SELECT res.ReservationID, res.PlannedPickupAt, res.PlannedReturnAt, res.ReservationStatus
    FROM dbo.Reservation AS res
    WHERE res.VehicleID = @I1VehicleID
      AND res.PlannedPickupAt < DATEADD(MINUTE, 30, @I1ReturnAt)
      AND res.PlannedReturnAt > DATEADD(MINUTE, -30, @I1PickupAt)
      AND res.ReservationStatus IN (N'CONFIRMED', N'CONVERTED')
    ORDER BY res.PlannedPickupAt
    OPTION (RECOMPILE);
    SET STATISTICS IO OFF;

    ALTER INDEX IX_Reservation_Vehicle_PlannedPickupAt ON dbo.Reservation REBUILD;

    PRINT N'I1 AFTER: Reservation, index rebuilt';
    SET STATISTICS IO ON;
    SELECT res.ReservationID, res.PlannedPickupAt, res.PlannedReturnAt, res.ReservationStatus
    FROM dbo.Reservation AS res
    WHERE res.VehicleID = @I1VehicleID
      AND res.PlannedPickupAt < DATEADD(MINUTE, 30, @I1ReturnAt)
      AND res.PlannedReturnAt > DATEADD(MINUTE, -30, @I1PickupAt)
      AND res.ReservationStatus IN (N'CONFIRMED', N'CONVERTED')
    ORDER BY res.PlannedPickupAt
    OPTION (RECOMPILE);
    SET STATISTICS IO OFF;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    SET STATISTICS IO OFF;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

PRINT N'=== I2 IX_Payment_PaidAt_Reporting ===';

DECLARE @I2From DATETIME2(0) = '2026-08-10T00:00:00';
DECLARE @I2Until DATETIME2(0) = '2026-08-13T00:00:00';

BEGIN TRY
    BEGIN TRANSACTION;

    ALTER INDEX IX_Payment_PaidAt_Reporting ON dbo.Payment DISABLE;

    PRINT N'I2 BEFORE: Payment, index disabled';
    SET STATISTICS IO ON;
    SELECT COUNT_BIG(*) AS PaymentCount, SUM(p.PaidAmount) AS TotalPaidAmount
    FROM dbo.Payment AS p
    WHERE p.PaidAt >= @I2From AND p.PaidAt < @I2Until
    OPTION (RECOMPILE);
    SET STATISTICS IO OFF;

    ALTER INDEX IX_Payment_PaidAt_Reporting ON dbo.Payment REBUILD;

    PRINT N'I2 AFTER: Payment, index rebuilt';
    SET STATISTICS IO ON;
    SELECT COUNT_BIG(*) AS PaymentCount, SUM(p.PaidAmount) AS TotalPaidAmount
    FROM dbo.Payment AS p
    WHERE p.PaidAt >= @I2From AND p.PaidAt < @I2Until
    OPTION (RECOMPILE);
    SET STATISTICS IO OFF;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    SET STATISTICS IO OFF;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

PRINT N'=== I3 IX_Rental_Open_ActualPickupAt ===';

DECLARE @I3From DATETIME2(0) = '2026-12-15T00:00:00';
DECLARE @I3Until DATETIME2(0) = '2026-12-18T00:00:00';

BEGIN TRY
    BEGIN TRANSACTION;

    ALTER INDEX IX_Rental_Open_ActualPickupAt ON dbo.Rental DISABLE;

    PRINT N'I3 BEFORE: Rental, index disabled';
    SET STATISTICS IO ON;
    SELECT COUNT_BIG(*) AS OpenRentalCount, MIN(r.ActualPickupAt) AS EarliestPickup,
           MAX(r.ActualPickupAt) AS LatestPickup
    FROM dbo.Rental AS r
    WHERE r.ActualReturnAt IS NULL AND r.ActualPickupAt >= @I3From AND r.ActualPickupAt < @I3Until
    OPTION (RECOMPILE);
    SET STATISTICS IO OFF;

    ALTER INDEX IX_Rental_Open_ActualPickupAt ON dbo.Rental REBUILD;

    PRINT N'I3 AFTER: Rental, index rebuilt';
    SET STATISTICS IO ON;
    SELECT COUNT_BIG(*) AS OpenRentalCount, MIN(r.ActualPickupAt) AS EarliestPickup,
           MAX(r.ActualPickupAt) AS LatestPickup
    FROM dbo.Rental AS r
    WHERE r.ActualReturnAt IS NULL AND r.ActualPickupAt >= @I3From AND r.ActualPickupAt < @I3Until
    OPTION (RECOMPILE);
    SET STATISTICS IO OFF;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    SET STATISTICS IO OFF;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

PRINT N'=== I4 IX_VehicleMaintenance_Vehicle_PlannedStartAt ===';

SELECT TOP (10) v.RegistrationPlate, vm.Reason, vm.PlannedStartAt,
       vm.PlannedEndAt, vm.ActualEndAt, vm.ServiceCost
FROM dbo.Vehicle AS v
JOIN dbo.VehicleMaintenance AS vm ON vm.VehicleID = v.VehicleID
WHERE v.RegistrationPlate = N'34 UGZ 258'
ORDER BY vm.PlannedStartAt, vm.VehicleMaintenanceID;
GO

PRINT N'=== I5 IX_PricingPlan_Category_RateStartDate ===';

SELECT c.CategoryName, pp.DailyRate, pp.RateStartDate, pp.RateEndDate
FROM dbo.VehicleCategory AS c
JOIN dbo.PricingPlan AS pp ON pp.VehicleCategoryID = c.VehicleCategoryID
WHERE c.CategoryName = N'Economy'
ORDER BY pp.RateStartDate;

SELECT OBJECT_NAME(i.object_id) AS TableName, i.name AS IndexName,
       i.type_desc AS IndexType, i.is_disabled AS IsDisabled, i.has_filter AS HasFilter
FROM sys.indexes AS i
WHERE (i.object_id = OBJECT_ID(N'dbo.Reservation') AND i.name = N'IX_Reservation_Vehicle_PlannedPickupAt')
   OR (i.object_id = OBJECT_ID(N'dbo.Payment') AND i.name = N'IX_Payment_PaidAt_Reporting')
   OR (i.object_id = OBJECT_ID(N'dbo.Rental') AND i.name = N'IX_Rental_Open_ActualPickupAt')
   OR (i.object_id = OBJECT_ID(N'dbo.VehicleMaintenance') AND i.name = N'IX_VehicleMaintenance_Vehicle_PlannedStartAt')
   OR (i.object_id = OBJECT_ID(N'dbo.PricingPlan') AND i.name = N'IX_PricingPlan_Category_RateStartDate')
ORDER BY i.name;
GO

PRINT N'=== R1 role_branch_administrator ===';

DECLARE @WasDenied BIT = 0;
EXECUTE AS USER = N'test_branch_administrator';

BEGIN TRY
    SELECT USER_NAME() AS TestDatabaseUser, N'role_branch_administrator' AS TestedRole;

    PRINT N'Allowed action';
    SELECT COUNT(*) AS VisibleEmployees FROM dbo.vw_EmployeeHierarchy;

    BEGIN TRY
        EXEC sys.sp_executesql N'SELECT TOP (0) PasswordHash FROM dbo.EmployeeAccount;';
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 229
            THROW;

        SET @WasDenied = 1;
        PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
    END CATCH;

    IF @WasDenied = 0
        THROW 52601, 'R1 expected the second operation to be denied.', 1;

    SELECT @WasDenied AS DeniedAsExpected;
END TRY
BEGIN CATCH
    REVERT;
    THROW;
END CATCH;

REVERT;
GO

PRINT N'=== R1 role_rental_agent ===';

DECLARE @WasDenied BIT = 0;
EXECUTE AS USER = N'test_rental_agent';

BEGIN TRY
    SELECT USER_NAME() AS TestDatabaseUser, N'role_rental_agent' AS TestedRole;

    PRINT N'Allowed action';
    EXEC dbo.usp_SearchAvailableVehicles
        @PlannedPickupAt = '2027-02-01T09:00:00',
        @PlannedReturnAt = '2027-02-02T09:00:00', @PageSize = 1;

    BEGIN TRY
        EXEC sys.sp_executesql N'EXEC dbo.usp_IssueInvoice @RentalID = NULL;';
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 229
            THROW;

        SET @WasDenied = 1;
        PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
    END CATCH;

    IF @WasDenied = 0
        THROW 52602, 'R1 expected the second operation to be denied.', 1;

    SELECT @WasDenied AS DeniedAsExpected;
END TRY
BEGIN CATCH
    REVERT;
    THROW;
END CATCH;

REVERT;
GO

PRINT N'=== R1 role_fleet_staff ===';

DECLARE @WasDenied BIT = 0;
EXECUTE AS USER = N'test_fleet_staff';

BEGIN TRY
    SELECT USER_NAME() AS TestDatabaseUser, N'role_fleet_staff' AS TestedRole;

    PRINT N'Allowed action';
    SELECT TOP (1) ReservationID, RegistrationPlate, ReservationStatus, PlannedPickupAt
    FROM dbo.vw_FleetVehicleSchedule ORDER BY ReservationID;

    BEGIN TRY
        EXEC sys.sp_executesql N'SELECT TOP (0) Email FROM dbo.Customer;';
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 229
            THROW;

        SET @WasDenied = 1;
        PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
    END CATCH;

    IF @WasDenied = 0
        THROW 52603, 'R1 expected the second operation to be denied.', 1;

    SELECT @WasDenied AS DeniedAsExpected;
END TRY
BEGIN CATCH
    REVERT;
    THROW;
END CATCH;

REVERT;
GO

PRINT N'=== R1 role_billing_staff ===';

DECLARE @WasDenied BIT = 0;
EXECUTE AS USER = N'test_billing_staff';

BEGIN TRY
    SELECT USER_NAME() AS TestDatabaseUser, N'role_billing_staff' AS TestedRole;

    PRINT N'Allowed action';
    SELECT TOP (1) InvoiceNumber, RentalID, FinalTotal
    FROM dbo.vw_InvoicesWithAllBillingUnits ORDER BY InvoiceNumber;

    BEGIN TRY
        EXEC sys.sp_executesql N'EXEC dbo.usp_BatchCancelReservations @ReservationIdsJson = N''[]'';';
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 229
            THROW;

        SET @WasDenied = 1;
        PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
    END CATCH;

    IF @WasDenied = 0
        THROW 52604, 'R1 expected the second operation to be denied.', 1;

    SELECT @WasDenied AS DeniedAsExpected;
END TRY
BEGIN CATCH
    REVERT;
    THROW;
END CATCH;

REVERT;
GO

SELECT USER_NAME() AS RestoredDatabaseUser;
GO

PRINT N'=== C1 BR-02 Valid driver license at pickup ===';

DECLARE @C1PickupAt DATETIME2(0) = '2026-12-18T14:00:00';
DECLARE @C1PickupDate DATE = CONVERT(DATE, @C1PickupAt);
DECLARE @C1ReservationID INT;
DECLARE @C1OdometerKm INT;
DECLARE @C1EmployeeID INT =
    (SELECT MIN(EmployeeID) FROM dbo.EmployeeRole WHERE RoleCode = N'RENTAL_AGENT');
DECLARE @C1Rejected BIT = 0;

SELECT TOP (1) @C1ReservationID = res.ReservationID, @C1OdometerKm = v.CurrentOdometerKm
FROM dbo.Reservation AS res
JOIN dbo.Vehicle AS v ON v.VehicleID = res.VehicleID
WHERE res.ReservationStatus = N'CONFIRMED' AND res.CreatedAt <= @C1PickupAt
  AND v.OperationalStatus = N'ACTIVE'
  AND NOT EXISTS
  (
      SELECT 1 FROM dbo.DriverLicense AS dl
      WHERE dl.CustomerID = res.CustomerID AND dl.IssueDate <= @C1PickupDate AND dl.ExpiryDate >= @C1PickupDate
  )
ORDER BY res.ReservationID;

IF @C1ReservationID IS NULL OR @C1EmployeeID IS NULL
    THROW 52701, 'C1 requires a confirmed reservation without a valid license.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.usp_StartRental
        @ReservationID = @C1ReservationID, @PickupEmployeeID = @C1EmployeeID,
        @PickupOdometerKm = @C1OdometerKm, @PickupFuelLevelPercent = 85,
        @ActualPickupAt = @C1PickupAt;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51706 THROW;

    SET @C1Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT ReservationID, ReservationStatus,
       (SELECT COUNT(*) FROM dbo.Rental AS r WHERE r.ReservationID = res.ReservationID) AS RentalCount
FROM dbo.Reservation AS res WHERE res.ReservationID = @C1ReservationID;

IF @C1Rejected = 0 OR EXISTS (SELECT 1 FROM dbo.Rental WHERE ReservationID = @C1ReservationID)
   OR NOT EXISTS (SELECT 1 FROM dbo.Reservation WHERE ReservationID = @C1ReservationID AND ReservationStatus = N'CONFIRMED')
    THROW 52702, 'C1 did not reject the handover and preserve the booking.', 1;
GO

PRINT N'=== C2 BR-07 Pricing periods do not overlap ===';

DECLARE @C2PricingPlanID INT;
DECLARE @C2OriginalEnd DATE;
DECLARE @C2Rejected BIT = 0;

SELECT @C2PricingPlanID = pp.PricingPlanID, @C2OriginalEnd = pp.RateEndDate
FROM dbo.PricingPlan AS pp
JOIN dbo.VehicleCategory AS c ON c.VehicleCategoryID = pp.VehicleCategoryID
WHERE c.CategoryName = N'Economy' AND pp.RateStartDate = '20260101';

IF @C2PricingPlanID IS NULL OR @C2OriginalEnd <> '20260601'
    THROW 52703, 'C2 requires the seeded first Economy pricing period.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.PricingPlan SET RateEndDate = DATEADD(DAY, 1, @C2OriginalEnd)
    WHERE PricingPlanID = @C2PricingPlanID;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 52301 THROW;

    SET @C2Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT PricingPlanID, @C2OriginalEnd AS EndBeforeUpdate, RateEndDate AS EndAfterRejection
FROM dbo.PricingPlan WHERE PricingPlanID = @C2PricingPlanID;

IF @C2Rejected = 0
   OR NOT EXISTS (SELECT 1 FROM dbo.PricingPlan WHERE PricingPlanID = @C2PricingPlanID AND RateEndDate = @C2OriginalEnd)
    THROW 52704, 'C2 did not preserve the original price period.', 1;
GO

PRINT N'=== C3 BR-09 Fuel level from 0 through 100 ===';

DECLARE @C3RentalID INT;
DECLARE @C3OriginalFuel DECIMAL(5,2);
DECLARE @C3Rejected BIT = 0;

SELECT TOP (1) @C3RentalID = RentalID, @C3OriginalFuel = FuelLevelPercent
FROM dbo.RentalInspection WHERE InspectionType = N'PICKUP' ORDER BY RentalID;

IF @C3RentalID IS NULL
    THROW 52705, 'C3 requires a seeded pickup inspection.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.RentalInspection SET FuelLevelPercent = 101.00
    WHERE RentalID = @C3RentalID AND InspectionType = N'PICKUP';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 547 OR CHARINDEX(N'CK_RentalInspection_FuelLevelPercent', ERROR_MESSAGE()) = 0
        THROW;

    SET @C3Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT RentalID, @C3OriginalFuel AS FuelBeforeUpdate, FuelLevelPercent AS FuelAfterRejection
FROM dbo.RentalInspection WHERE RentalID = @C3RentalID AND InspectionType = N'PICKUP';

IF @C3Rejected = 0 OR NOT EXISTS
   (SELECT 1 FROM dbo.RentalInspection WHERE RentalID = @C3RentalID AND InspectionType = N'PICKUP'
       AND FuelLevelPercent = @C3OriginalFuel)
    THROW 52706, 'C3 did not preserve the original fuel level.', 1;
GO

PRINT N'=== C4 BR-12 Thirty-minute preparation interval ===';

DECLARE @C4VehicleID INT;
DECLARE @C4CustomerID INT = (SELECT MIN(CustomerID) FROM dbo.Customer);
DECLARE @C4FirstPickup DATETIME2(0) = DATEADD(DAY, 100, SYSDATETIME());
DECLARE @C4FirstReturn DATETIME2(0) = DATEADD(DAY, 1, @C4FirstPickup);
DECLARE @C4SecondPickup DATETIME2(0) = DATEADD(MINUTE, 29, @C4FirstReturn);
DECLARE @C4SecondReturn DATETIME2(0) = DATEADD(DAY, 1, @C4SecondPickup);
DECLARE @C4InitialCount INT = (SELECT COUNT(*) FROM dbo.Reservation);
DECLARE @C4FirstID INT;
DECLARE @C4Rejected BIT = 0;

SELECT TOP (1) @C4VehicleID = VehicleID
FROM dbo.fn_AvailableVehicles(@C4FirstPickup, @C4SecondReturn, NULL)
ORDER BY VehicleID;

IF @C4VehicleID IS NULL OR @C4CustomerID IS NULL
    THROW 52707, 'C4 requires a customer and an available vehicle.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.usp_CreateReservation
        @CustomerID = @C4CustomerID, @VehicleID = @C4VehicleID,
        @PlannedPickupAt = @C4FirstPickup, @PlannedReturnAt = @C4FirstReturn,
        @ReservationID = @C4FirstID OUTPUT;

    EXEC dbo.usp_CreateReservation
        @CustomerID = @C4CustomerID, @VehicleID = @C4VehicleID,
        @PlannedPickupAt = @C4SecondPickup, @PlannedReturnAt = @C4SecondReturn;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51105 OR @C4FirstID IS NULL THROW;

    SET @C4Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT 29 AS RequestedGapMinutes, @C4InitialCount AS ReservationsBeforeTest,
       (SELECT COUNT(*) FROM dbo.Reservation) AS ReservationsAfterRollback;

IF @C4Rejected = 0 OR @C4InitialCount <> (SELECT COUNT(*) FROM dbo.Reservation)
    THROW 52708, 'C4 did not reject the 29-minute gap and roll back the test.', 1;
GO

PRINT N'=== C5 BR-18 Damage and maintenance refer to the same vehicle ===';

DECLARE @C5DamageReportID INT;
DECLARE @C5DamageVehicleID INT;
DECLARE @C5OtherVehicleID INT;
DECLARE @C5StartAt DATETIME2(0) = DATEADD(DAY, 120, SYSDATETIME());
DECLARE @C5EndAt DATETIME2(0) = DATEADD(HOUR, 4, @C5StartAt);
DECLARE @C5InitialCount INT = (SELECT COUNT(*) FROM dbo.VehicleMaintenance);
DECLARE @C5Rejected BIT = 0;

SELECT TOP (1) @C5DamageReportID = dr.DamageReportID, @C5DamageVehicleID = res.VehicleID
FROM dbo.DamageReport AS dr
JOIN dbo.Rental AS r ON r.RentalID = dr.RentalID
JOIN dbo.Reservation AS res ON res.ReservationID = r.ReservationID
WHERE dr.VehicleMaintenanceID IS NULL ORDER BY dr.DamageReportID;

SELECT @C5OtherVehicleID = MIN(VehicleID)
FROM dbo.Vehicle WHERE VehicleID <> @C5DamageVehicleID AND OperationalStatus = N'ACTIVE';

IF @C5DamageReportID IS NULL OR @C5OtherVehicleID IS NULL
    THROW 52709, 'C5 requires an unlinked damage report and a different vehicle.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.usp_SaveMaintenance
        @Operation = N'CREATE', @VehicleID = @C5OtherVehicleID,
        @Reason = N'Inspect reported damage', @PlannedStartAt = @C5StartAt, @PlannedEndAt = @C5EndAt,
        @DamageReportID = @C5DamageReportID;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 52012 THROW;

    SET @C5Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT @C5DamageReportID AS DamageReportID, @C5DamageVehicleID AS DamageVehicleID,
       @C5OtherVehicleID AS MaintenanceVehicleID, @C5InitialCount AS MaintenanceBefore,
       (SELECT COUNT(*) FROM dbo.VehicleMaintenance) AS MaintenanceAfterRollback;

IF @C5Rejected = 0 OR @C5InitialCount <> (SELECT COUNT(*) FROM dbo.VehicleMaintenance)
   OR NOT EXISTS (SELECT 1 FROM dbo.DamageReport WHERE DamageReportID = @C5DamageReportID AND VehicleMaintenanceID IS NULL)
    THROW 52710, 'C5 did not roll back the maintenance entry for a different vehicle.', 1;
GO

PRINT N'=== C6 BR-23 Paid amount equals final invoice total ===';

DECLARE @C6ReservationID INT;
DECLARE @C6FinalTotal DECIMAL(23,2);
DECLARE @C6InitialCount INT = (SELECT COUNT(*) FROM dbo.Payment);
DECLARE @C6Rejected BIT = 0;

SELECT TOP (1) @C6ReservationID = r.ReservationID, @C6FinalTotal = i.FinalTotal
FROM dbo.Invoice AS i
JOIN dbo.Rental AS r ON r.RentalID = i.RentalID
WHERE NOT EXISTS (SELECT 1 FROM dbo.Payment AS p WHERE p.ReservationID = r.ReservationID)
ORDER BY i.InvoiceNumber;

IF @C6ReservationID IS NULL
    THROW 52711, 'C6 requires an unpaid invoice.', 1;

DECLARE @C6IncorrectAmount DECIMAL(23,2) = @C6FinalTotal + 1;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.usp_RecordPayment
        @ReservationID = @C6ReservationID, @PaidAmount = @C6IncorrectAmount,
        @PaymentMethod = N'CASH', @CashReceived = @C6IncorrectAmount;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 51403 THROW;

    SET @C6Rejected = 1;
    PRINT N'EXPECTED ERROR: ' + ERROR_MESSAGE();
END CATCH;

SELECT @C6ReservationID AS ReservationID, @C6FinalTotal AS InvoiceTotal,
       @C6IncorrectAmount AS AttemptedPayment, @C6InitialCount AS PaymentsBefore,
       (SELECT COUNT(*) FROM dbo.Payment) AS PaymentsAfterRejection;

IF @C6Rejected = 0 OR @C6InitialCount <> (SELECT COUNT(*) FROM dbo.Payment)
    THROW 52712, 'C6 did not preserve the payment count after rejection.', 1;
GO
