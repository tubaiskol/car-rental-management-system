SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- T1: Audit each updated or deleted customer row.
CREATE OR ALTER TRIGGER dbo.trg_Customer_AuditUpdateDelete
ON dbo.Customer
AFTER UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.AuditLog
        (TableName, RecordKey, ActionType, OldValues, NewValues, ChangedBy)
    SELECT
        N'Customer',
        CONVERT(NVARCHAR(200), d.CustomerID),
        CASE WHEN i.CustomerID IS NULL THEN N'DELETE' ELSE N'UPDATE' END,
        (SELECT d.CustomerID, d.FirstName, d.LastName, d.Email
         FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER),
        CASE WHEN i.CustomerID IS NOT NULL THEN
            (SELECT i.CustomerID, i.FirstName, i.LastName, i.Email
             FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER)
        END,
        COALESCE(ORIGINAL_LOGIN(), USER_NAME())
    FROM deleted AS d
    LEFT JOIN inserted AS i ON i.CustomerID = d.CustomerID;
END;
GO

-- T2: Reject overlapping half-open price periods within the same category (BR-07).
CREATE OR ALTER TRIGGER dbo.trg_PricingPlan_PreventOverlap
ON dbo.PricingPlan
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF EXISTS
    (
        SELECT 1
        FROM inserted AS i
        JOIN dbo.PricingPlan AS pp WITH (UPDLOCK, HOLDLOCK)
            ON pp.VehicleCategoryID = i.VehicleCategoryID
           AND pp.PricingPlanID <> i.PricingPlanID
           AND (i.RateEndDate IS NULL OR pp.RateStartDate < i.RateEndDate)
           AND (pp.RateEndDate IS NULL OR i.RateStartDate < pp.RateEndDate)
    )
        THROW 52301, 'Pricing periods for the same vehicle category cannot overlap.', 1;
END;
GO

-- T3: Protect the pickup/return odometer comparison on both insert and update (BR-05).
CREATE OR ALTER TRIGGER dbo.trg_RentalInspection_ValidateOdometer
ON dbo.RentalInspection
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF EXISTS
    (
        SELECT 1
        FROM (SELECT RentalID FROM inserted UNION SELECT RentalID FROM deleted) AS changed
        JOIN dbo.RentalInspection AS ri WITH (UPDLOCK, HOLDLOCK)
            ON ri.RentalID = changed.RentalID AND ri.InspectionType = N'RETURN'
        LEFT JOIN dbo.RentalInspection AS pi WITH (UPDLOCK, HOLDLOCK)
            ON pi.RentalID = changed.RentalID AND pi.InspectionType = N'PICKUP'
        WHERE pi.RentalID IS NULL OR ri.OdometerKm < pi.OdometerKm
    )
        THROW 52302, 'A return needs a pickup reading and cannot have a lower odometer.', 1;
END;
GO

-- T4: Apply one net line amount change to each affected invoice (BR-21).
CREATE OR ALTER TRIGGER dbo.trg_InvoiceLine_UpdateFinalTotal
ON dbo.InvoiceLine
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    ;WITH LineChanges AS
    (
        SELECT InvoiceNumber, LineAmount AS AmountChange FROM inserted
        UNION ALL
        SELECT InvoiceNumber, -LineAmount FROM deleted
    ),
    InvoiceChanges AS
    (
        SELECT InvoiceNumber, SUM(AmountChange) AS TotalChange
        FROM LineChanges
        GROUP BY InvoiceNumber
    )
    UPDATE i
    SET FinalTotal = i.FinalTotal + CONVERT(DECIMAL(23,2), delta.TotalChange)
    FROM dbo.Invoice AS i
    JOIN InvoiceChanges AS delta ON delta.InvoiceNumber = i.InvoiceNumber
    WHERE delta.TotalChange <> 0;
END;
GO

-- T5: Retire vehicles through DELETE while retaining their historical records.
CREATE OR ALTER TRIGGER dbo.trg_Vehicle_SoftDelete
ON dbo.Vehicle
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF EXISTS
    (
        SELECT 1 FROM deleted AS d
        JOIN dbo.Reservation AS res WITH (UPDLOCK, HOLDLOCK)
            ON res.VehicleID = d.VehicleID
        WHERE res.ReservationStatus = N'CONFIRMED'
    )
       OR EXISTS
       (
           SELECT 1 FROM deleted AS d
           JOIN dbo.Reservation AS res WITH (UPDLOCK, HOLDLOCK) ON res.VehicleID = d.VehicleID
           JOIN dbo.Rental AS r WITH (UPDLOCK, HOLDLOCK) ON r.ReservationID = res.ReservationID
           WHERE r.ActualReturnAt IS NULL
       )
        THROW 52303, 'Resolve confirmed reservations and open rentals before retiring these vehicles.', 1;

    UPDATE v
    SET OperationalStatus = N'RETIRED'
    FROM dbo.Vehicle AS v
    JOIN deleted AS d ON d.VehicleID = v.VehicleID
    WHERE v.OperationalStatus <> N'RETIRED';
END;
GO
