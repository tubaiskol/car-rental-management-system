GO
-- P1: Save a customer, their contact numbers, and their current driver license.
CREATE OR ALTER PROCEDURE dbo.usp_SaveCustomer
    @Operation NVARCHAR(6),
    @CustomerID INT = NULL OUTPUT,
    @FirstName NVARCHAR(60) = NULL,
    @LastName NVARCHAR(60) = NULL,
    @Email NVARCHAR(254) = NULL,
    @PhoneNumbers NVARCHAR(1000) = NULL,
    @LicenseNumber NVARCHAR(40) = NULL,
    @LicenseIssueDate DATE = NULL,
    @LicenseExpiryDate DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @SavedCustomerID INT = @CustomerID;

    SET @Operation = UPPER(TRIM(@Operation));
    SET @FirstName = NULLIF(TRIM(@FirstName), N'');
    SET @LastName = NULLIF(TRIM(@LastName), N'');
    SET @Email = NULLIF(TRIM(@Email), N'');
    SET @LicenseNumber = NULLIF(TRIM(@LicenseNumber), N'');

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Operation IS NULL OR @Operation NOT IN (N'CREATE', N'UPDATE', N'DELETE')
            THROW 51001, 'Choose CREATE, UPDATE, or DELETE.', 1;

        IF @Operation = N'DELETE'
        BEGIN
            IF EXISTS (SELECT 1 FROM dbo.Reservation WHERE CustomerID = @SavedCustomerID)
                THROW 51002, 'A customer with reservation history cannot be deleted.', 1;

            DELETE FROM dbo.Customer
            WHERE CustomerID = @SavedCustomerID;

            IF @@ROWCOUNT = 0
                THROW 51003, 'The customer was not found.', 1;
        END
        ELSE
        BEGIN
            IF @FirstName IS NULL OR @LastName IS NULL OR @Email IS NULL
                THROW 51004, 'First name, last name, and email are required.', 1;

            IF @Operation = N'CREATE'
            BEGIN
                IF @CustomerID IS NOT NULL
                    THROW 51005, 'Leave the customer ID empty when creating a customer.', 1;

                INSERT INTO dbo.Customer (FirstName, LastName, Email)
                VALUES (@FirstName, @LastName, @Email);

                SET @SavedCustomerID = CONVERT(INT, SCOPE_IDENTITY());
            END
            ELSE
            BEGIN
                UPDATE dbo.Customer
                SET FirstName = @FirstName, LastName = @LastName, Email = @Email
                WHERE CustomerID = @SavedCustomerID;

                IF @@ROWCOUNT = 0
                    THROW 51003, 'The customer was not found.', 1;
            END;

            -- NULL keeps the existing set. An empty list clears it.
            IF @PhoneNumbers IS NOT NULL
            BEGIN
                IF EXISTS
                (
                    SELECT 1
                    FROM STRING_SPLIT(@PhoneNumbers, N',') AS phones
                    WHERE LEN(TRIM(phones.[value])) > 25
                )
                    THROW 51006, 'Each phone number must be at most 25 characters.', 1;

                DELETE FROM dbo.CustomerPhone
                WHERE CustomerID = @SavedCustomerID;

                INSERT INTO dbo.CustomerPhone (CustomerID, PhoneNumber)
                SELECT DISTINCT @SavedCustomerID, TRIM(phones.[value])
                FROM STRING_SPLIT(@PhoneNumbers, N',') AS phones
                WHERE TRIM(phones.[value]) <> N'';
            END;

            -- Omitted license details leave the current license intact.
            IF @LicenseNumber IS NOT NULL
               OR @LicenseIssueDate IS NOT NULL
               OR @LicenseExpiryDate IS NOT NULL
            BEGIN
                IF @LicenseNumber IS NULL OR @LicenseIssueDate IS NULL
                   OR @LicenseExpiryDate IS NULL OR @LicenseExpiryDate <= @LicenseIssueDate
                    THROW 51007, 'Provide a license number and a valid issue and expiry date.', 1;

                UPDATE dbo.DriverLicense
                SET LicenseNumber = @LicenseNumber,
                    IssueDate = @LicenseIssueDate,
                    ExpiryDate = @LicenseExpiryDate
                WHERE CustomerID = @SavedCustomerID;

                IF @@ROWCOUNT = 0
                BEGIN
                    INSERT INTO dbo.DriverLicense
                        (CustomerID, LicenseNumber, IssueDate, ExpiryDate)
                    VALUES
                        (@SavedCustomerID, @LicenseNumber, @LicenseIssueDate, @LicenseExpiryDate);
                END;
            END;
        END;

        COMMIT TRANSACTION;
        SET @CustomerID = @SavedCustomerID;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- P2: Reserve an available vehicle and persist the quoted rental and service rates.
CREATE OR ALTER PROCEDURE dbo.usp_CreateReservation
    @CustomerID INT,
    @VehicleID INT,
    @PlannedPickupAt DATETIME2(0),
    @PlannedReturnAt DATETIME2(0),
    @ServiceSelectionsJson NVARCHAR(MAX) = N'[]',
    @ReservationID INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET ARITHABORT ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET NUMERIC_ROUNDABORT OFF;
    SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

    SET @ReservationID = NULL;
    SET @ServiceSelectionsJson = COALESCE(@ServiceSelectionsJson, N'[]');

    DECLARE @CreatedAt DATETIME2(0);
    DECLARE @VehicleCategoryID INT;
    DECLARE @PricingPlanID INT;
    DECLARE @QuotedDailyRate DECIMAL(12,2);
    DECLARE @BillableDays INT;
    DECLARE @QuotedServiceTotal DECIMAL(23,2);
    DECLARE @EstimatedTotal DECIMAL(12,2);
    DECLARE @NewReservationID INT;

    DECLARE @RequestedServices TABLE
    (
        AdditionalServiceID INT NULL,
        Quantity INT NULL
    );

    DECLARE @QuotedServices TABLE
    (
        AdditionalServiceID INT PRIMARY KEY,
        Quantity INT NOT NULL,
        QuotedUnitFee DECIMAL(12,2) NOT NULL
    );

    BEGIN TRY
        BEGIN TRANSACTION;

        SET @CreatedAt = SYSDATETIME();

        IF @PlannedPickupAt IS NULL OR @PlannedReturnAt IS NULL
           OR @PlannedReturnAt <= @PlannedPickupAt
            THROW 51101, 'Enter a pickup time followed by a later return time.', 1;

        IF @PlannedPickupAt < @CreatedAt
            THROW 51102, 'The planned pickup time has already passed.', 1;

        IF NOT EXISTS (SELECT 1 FROM dbo.Customer WHERE CustomerID = @CustomerID)
            THROW 51103, 'The customer was not found.', 1;

        -- Serialize availability checks and bookings for the same vehicle.
        SELECT @VehicleCategoryID = v.VehicleCategoryID
        FROM dbo.Vehicle AS v WITH (UPDLOCK, HOLDLOCK)
        WHERE v.VehicleID = @VehicleID;

        IF @VehicleCategoryID IS NULL
            THROW 51104, 'The vehicle was not found.', 1;

        SELECT
            @PricingPlanID = av.PricingPlanID,
            @QuotedDailyRate = av.DailyRate,
            @BillableDays = av.BillableDays
        FROM dbo.fn_AvailableVehicles(@PlannedPickupAt, @PlannedReturnAt, @VehicleCategoryID) AS av
        WHERE av.VehicleID = @VehicleID;

        IF @@ROWCOUNT <> 1
            THROW 51105, 'The vehicle is unavailable or has no unique applicable pricing plan.', 1;

        -- Account for actual use beyond the original planned reservation window.
        IF EXISTS
        (
            SELECT 1
            FROM dbo.Rental AS r
            JOIN dbo.Reservation AS res ON res.ReservationID = r.ReservationID
            WHERE res.VehicleID = @VehicleID
              AND r.ActualPickupAt < DATEADD(MINUTE, 30, @PlannedReturnAt)
              AND COALESCE(r.ActualReturnAt,
                      CASE WHEN res.PlannedReturnAt > @CreatedAt
                           THEN res.PlannedReturnAt ELSE @CreatedAt END)
                  > DATEADD(MINUTE, -30, @PlannedPickupAt)
        )
            THROW 51106, 'The requested time conflicts with a rental or its preparation interval.', 1;

        IF ISJSON(@ServiceSelectionsJson) <> 1
            THROW 51107, 'Service selections must be a JSON array.', 1;

        IF NOT EXISTS
        (
            SELECT 1
            FROM OPENJSON(N'[' + @ServiceSelectionsJson + N']') AS root
            WHERE root.[type] = 4
        )
            THROW 51107, 'Service selections must be a JSON array.', 1;

        INSERT INTO @RequestedServices (AdditionalServiceID, Quantity)
        SELECT
            TRY_CONVERT(INT, JSON_VALUE(j.ServiceObject, '$.additionalServiceId')),
            TRY_CONVERT(INT, JSON_VALUE(j.ServiceObject, '$.quantity'))
        FROM OPENJSON(@ServiceSelectionsJson) AS item
        CROSS APPLY
        (
            VALUES (CASE WHEN item.[type] = 5 THEN item.[value] ELSE N'{}' END)
        ) AS j (ServiceObject);

        IF EXISTS
        (
            SELECT 1 FROM @RequestedServices
            WHERE AdditionalServiceID IS NULL OR Quantity IS NULL OR Quantity <= 0
        )
            THROW 51108, 'Each service selection needs a service ID and a positive whole quantity.', 1;

        IF EXISTS
        (
            SELECT 1 FROM @RequestedServices
            GROUP BY AdditionalServiceID
            HAVING COUNT(*) > 1
        )
            THROW 51109, 'Enter each service once and use its quantity for multiple units.', 1;

        INSERT INTO @QuotedServices (AdditionalServiceID, Quantity, QuotedUnitFee)
        SELECT s.AdditionalServiceID, req.Quantity, s.CurrentUnitFee
        FROM @RequestedServices AS req
        JOIN dbo.AdditionalService AS s ON s.AdditionalServiceID = req.AdditionalServiceID;

        IF @@ROWCOUNT <> (SELECT COUNT(*) FROM @RequestedServices)
            THROW 51110, 'A selected additional service was not found.', 1;

        SELECT @QuotedServiceTotal = COALESCE(SUM(Quantity * QuotedUnitFee), 0)
        FROM @QuotedServices;

        SET @EstimatedTotal = @BillableDays * @QuotedDailyRate + @QuotedServiceTotal;

        INSERT INTO dbo.Reservation
            (CustomerID, VehicleID, PricingPlanID, CreatedAt, PlannedPickupAt,
             PlannedReturnAt, ReservationStatus, QuotedDailyRate, EstimatedTotal)
        VALUES
            (@CustomerID, @VehicleID, @PricingPlanID, @CreatedAt, @PlannedPickupAt,
             @PlannedReturnAt, N'CONFIRMED', @QuotedDailyRate, @EstimatedTotal);

        SET @NewReservationID = CONVERT(INT, SCOPE_IDENTITY());

        INSERT INTO dbo.ReservationService
            (ReservationID, AdditionalServiceID, Quantity, QuotedUnitFee)
        SELECT @NewReservationID, AdditionalServiceID, Quantity, QuotedUnitFee
        FROM @QuotedServices;

        COMMIT TRANSACTION;
        SET @ReservationID = @NewReservationID;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- P3: Record a return inspection, close the rental, and update the vehicle odometer.
CREATE OR ALTER PROCEDURE dbo.usp_ReturnVehicle
    @RentalID INT,
    @ReturnEmployeeID INT,
    @ReturnOdometerKm INT,
    @ReturnFuelLevelPercent DECIMAL(5,2),
    @ActualReturnAt DATETIME2(0) = NULL,
    @ConditionNotes NVARCHAR(500) = NULL,
    @DamageDescription NVARCHAR(1000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET ARITHABORT ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET NUMERIC_ROUNDABORT OFF;
    SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;

    DECLARE @VehicleID INT;
    DECLARE @PickupAt DATETIME2(0);
    DECLARE @PreviousReturnAt DATETIME2(0);
    DECLARE @PickupOdometerKm INT;
    DECLARE @PickupFuelLevelPercent DECIMAL(5,2);
    DECLARE @Now DATETIME2(0);
    DECLARE @DamageReportID INT;

    SET @ConditionNotes = NULLIF(TRIM(@ConditionNotes), N'');
    SET @DamageDescription = NULLIF(TRIM(@DamageDescription), N'');

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Resolve the vehicle with statement-duration reads before taking its lock.
        SELECT @VehicleID = res.VehicleID
        FROM dbo.Rental AS r WITH (READCOMMITTEDLOCK)
        JOIN dbo.Reservation AS res WITH (READCOMMITTEDLOCK)
            ON res.ReservationID = r.ReservationID
        WHERE r.RentalID = @RentalID;

        IF @VehicleID IS NULL
            THROW 51201, 'The rental was not found.', 1;

        IF NOT EXISTS
        (
            SELECT 1 FROM dbo.Vehicle WITH (UPDLOCK, HOLDLOCK)
            WHERE VehicleID = @VehicleID
        )
            THROW 51201, 'The rental vehicle was not found.', 1;

        SELECT @PickupAt = r.ActualPickupAt, @PreviousReturnAt = r.ActualReturnAt
        FROM dbo.Rental AS r WITH (UPDLOCK)
        JOIN dbo.Reservation AS res ON res.ReservationID = r.ReservationID
        WHERE r.RentalID = @RentalID AND res.VehicleID = @VehicleID;

        IF @PickupAt IS NULL
            THROW 51201, 'The rental was not found for this vehicle.', 1;

        IF @PreviousReturnAt IS NOT NULL
           OR EXISTS
           (
               SELECT 1 FROM dbo.RentalInspection
               WHERE RentalID = @RentalID AND InspectionType = N'RETURN'
           )
            THROW 51202, 'This rental already has a return.', 1;

        IF NOT EXISTS
        (
            SELECT 1 FROM dbo.EmployeeRole
            WHERE EmployeeID = @ReturnEmployeeID AND RoleCode = N'RENTAL_AGENT'
        )
            THROW 51203, 'The return employee must have the rental agent role.', 1;

        SET @Now = SYSDATETIME();
        SET @ActualReturnAt = COALESCE(@ActualReturnAt, @Now);

        IF @ActualReturnAt < @PickupAt OR @ActualReturnAt > @Now
            THROW 51204, 'The return time must be between pickup and the current time.', 1;

        SELECT
            @PickupOdometerKm = OdometerKm,
            @PickupFuelLevelPercent = FuelLevelPercent
        FROM dbo.RentalInspection
        WHERE RentalID = @RentalID AND InspectionType = N'PICKUP';

        IF @PickupOdometerKm IS NULL
            THROW 51205, 'The pickup inspection was not found.', 1;

        IF @ReturnOdometerKm IS NULL OR @ReturnOdometerKm < @PickupOdometerKm
            THROW 51206, 'The return odometer cannot be lower than the pickup odometer.', 1;

        IF @ReturnFuelLevelPercent IS NULL OR @ReturnFuelLevelPercent NOT BETWEEN 0 AND 100
            THROW 51207, 'Enter a return fuel level from 0 to 100 percent.', 1;

        INSERT INTO dbo.RentalInspection
            (RentalID, InspectionType, OdometerKm, FuelLevelPercent, ConditionNotes)
        VALUES
            (@RentalID, N'RETURN', @ReturnOdometerKm, @ReturnFuelLevelPercent, @ConditionNotes);

        UPDATE dbo.Rental
        SET ActualReturnAt = @ActualReturnAt, ReturnEmployeeID = @ReturnEmployeeID
        WHERE RentalID = @RentalID;

        UPDATE dbo.Vehicle
        SET CurrentOdometerKm = @ReturnOdometerKm
        WHERE VehicleID = @VehicleID;

        IF @DamageDescription IS NOT NULL
        BEGIN
            INSERT INTO dbo.DamageReport (RentalID, ReportedAt, Description)
            VALUES (@RentalID, @ActualReturnAt, @DamageDescription);

            SET @DamageReportID = CONVERT(INT, SCOPE_IDENTITY());
        END;

        COMMIT TRANSACTION;

        SELECT
            @RentalID AS RentalID,
            @VehicleID AS VehicleID,
            @ActualReturnAt AS ActualReturnAt,
            @ReturnOdometerKm - @PickupOdometerKm AS DistanceDrivenKm,
            CONVERT(DECIMAL(5,2),
                CASE WHEN @PickupFuelLevelPercent > @ReturnFuelLevelPercent
                     THEN @PickupFuelLevelPercent - @ReturnFuelLevelPercent ELSE 0 END)
                AS FuelShortfallPercentagePoints,
            @DamageReportID AS DamageReportID;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- P4: Issue an itemized invoice for a completed rental.
CREATE OR ALTER PROCEDURE dbo.usp_IssueInvoice
    @RentalID INT,
    @RefuelingCost DECIMAL(12,2) = NULL,
    @InvoiceNumber INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET ARITHABORT ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET NUMERIC_ROUNDABORT OFF;

    SET @InvoiceNumber = NULL;

    DECLARE @ReservationID INT;
    DECLARE @ActualPickupAt DATETIME2(0);
    DECLARE @ActualReturnAt DATETIME2(0);
    DECLARE @QuotedDailyRate DECIMAL(12,2);
    DECLARE @BillableDays INT;
    DECLARE @PickupFuelLevel DECIMAL(5,2);
    DECLARE @ReturnFuelLevel DECIMAL(5,2);
    DECLARE @NewInvoiceNumber INT;
    DECLARE @InvoiceTotal DECIMAL(23,2);

    DECLARE @InvoiceLines TABLE
    (
        [LineNo] INT PRIMARY KEY,
        ChargeType NVARCHAR(20) NOT NULL,
        Description NVARCHAR(250) NOT NULL,
        BillingQuantity INT NOT NULL,
        BillingUnit NVARCHAR(5) NOT NULL,
        UnitPrice DECIMAL(12,2) NOT NULL
    );

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Serialize invoice issuance and other operations on this rental.
        SELECT
            @ReservationID = r.ReservationID,
            @ActualPickupAt = r.ActualPickupAt,
            @ActualReturnAt = r.ActualReturnAt,
            @QuotedDailyRate = res.QuotedDailyRate
        FROM dbo.Rental AS r WITH (UPDLOCK, HOLDLOCK)
        JOIN dbo.Reservation AS res WITH (HOLDLOCK) ON res.ReservationID = r.ReservationID
        WHERE r.RentalID = @RentalID;

        IF @ReservationID IS NULL
            THROW 51301, 'The rental was not found.', 1;

        IF @ActualReturnAt IS NULL
            THROW 51302, 'Complete the vehicle return before issuing an invoice.', 1;

        IF EXISTS (SELECT 1 FROM dbo.Invoice WHERE RentalID = @RentalID)
            THROW 51303, 'An invoice already exists for this rental.', 1;

        SELECT @PickupFuelLevel = FuelLevelPercent
        FROM dbo.RentalInspection WITH (HOLDLOCK)
        WHERE RentalID = @RentalID AND InspectionType = N'PICKUP';

        SELECT @ReturnFuelLevel = FuelLevelPercent
        FROM dbo.RentalInspection WITH (HOLDLOCK)
        WHERE RentalID = @RentalID AND InspectionType = N'RETURN';

        IF @PickupFuelLevel IS NULL OR @ReturnFuelLevel IS NULL
            THROW 51304, 'Both inspections are required to issue an invoice.', 1;

        IF @RefuelingCost < 0
            THROW 51305, 'The actual refueling cost cannot be negative.', 1;

        IF @RefuelingCost > 0 AND @ReturnFuelLevel >= @PickupFuelLevel
            THROW 51306, 'A refueling charge requires a documented fuel shortfall.', 1;

        SET @BillableDays = dbo.fn_BillableRentalDays(@ActualPickupAt, @ActualReturnAt);

        INSERT INTO @InvoiceLines ([LineNo], ChargeType, Description, BillingQuantity, BillingUnit, UnitPrice)
        VALUES (1, N'RENTAL_FEE', N'Vehicle rental', @BillableDays, N'DAY', @QuotedDailyRate);

        INSERT INTO @InvoiceLines ([LineNo], ChargeType, Description, BillingQuantity, BillingUnit, UnitPrice)
        SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY rs.ReservationServiceID) + 1),
            N'ADDITIONAL_SERVICE', s.ServiceName, rs.Quantity, N'ITEM', rs.QuotedUnitFee
        FROM dbo.ReservationService AS rs WITH (HOLDLOCK)
        JOIN dbo.AdditionalService AS s ON s.AdditionalServiceID = rs.AdditionalServiceID
        WHERE rs.ReservationID = @ReservationID;

        -- A positive amount is the actual cost entered after the vehicle is refueled.
        IF @RefuelingCost > 0
        BEGIN
            INSERT INTO @InvoiceLines ([LineNo], ChargeType, Description, BillingQuantity, BillingUnit, UnitPrice)
            SELECT MAX([LineNo]) + 1, N'REFUELING', N'Refueling charge', 1, N'FIXED', @RefuelingCost
            FROM @InvoiceLines;
        END;

        INSERT INTO dbo.Invoice (RentalID)
        VALUES (@RentalID);

        SET @NewInvoiceNumber = CONVERT(INT, SCOPE_IDENTITY());

        INSERT INTO dbo.InvoiceLine
            (InvoiceNumber, [LineNo], ChargeType, Description, BillingQuantity, BillingUnit, UnitPrice)
        SELECT @NewInvoiceNumber, [LineNo], ChargeType, Description, BillingQuantity, BillingUnit, UnitPrice
        FROM @InvoiceLines;

        -- Also initialize the total when testing P4 before trigger T4 is installed.
        SELECT @InvoiceTotal = SUM(LineAmount)
        FROM dbo.InvoiceLine
        WHERE InvoiceNumber = @NewInvoiceNumber;

        UPDATE dbo.Invoice
        SET FinalTotal = @InvoiceTotal
        WHERE InvoiceNumber = @NewInvoiceNumber AND FinalTotal <> @InvoiceTotal;

        COMMIT TRANSACTION;
        SET @InvoiceNumber = @NewInvoiceNumber;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- P5: Record one full payment and exactly one payment subtype.
CREATE OR ALTER PROCEDURE dbo.usp_RecordPayment
    @ReservationID INT,
    @PaidAmount DECIMAL(23,2),
    @PaymentMethod NVARCHAR(12),
    @CashReceived DECIMAL(23,2) = NULL,
    @SimulatedAuthorizationCode NVARCHAR(60) = NULL,
    @PaymentID INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @PaymentID = NULL;
    SET @PaymentMethod = UPPER(TRIM(@PaymentMethod));
    SET @SimulatedAuthorizationCode = NULLIF(TRIM(@SimulatedAuthorizationCode), N'');

    DECLARE @InvoiceTotal DECIMAL(23,2);
    DECLARE @NewPaymentID INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @PaymentMethod IS NULL OR @PaymentMethod NOT IN (N'CASH', N'CARD')
            THROW 51401, 'Select CASH or CARD as the payment method.', 1;

        SELECT @InvoiceTotal = i.FinalTotal
        FROM dbo.Rental AS r
        JOIN dbo.Invoice AS i WITH (UPDLOCK, HOLDLOCK) ON i.RentalID = r.RentalID
        WHERE r.ReservationID = @ReservationID;

        IF @InvoiceTotal IS NULL
            THROW 51402, 'Issue a final invoice before recording a payment.', 1;

        IF @PaidAmount IS NULL OR @PaidAmount <= 0 OR @PaidAmount <> @InvoiceTotal
            THROW 51403, 'The payment amount must equal the final invoice total.', 1;

        IF EXISTS
        (
            SELECT 1
            FROM dbo.Payment WITH (UPDLOCK, HOLDLOCK)
            WHERE ReservationID = @ReservationID
        )
            THROW 51404, 'This reservation already has a payment.', 1;

        IF @PaymentMethod = N'CASH'
           AND (@CashReceived IS NULL OR @CashReceived < @PaidAmount
                OR @SimulatedAuthorizationCode IS NOT NULL)
            THROW 51405, 'Cash payments require enough cash and no card authorization code.', 1;

        IF @PaymentMethod = N'CARD'
           AND (@SimulatedAuthorizationCode IS NULL OR @CashReceived IS NOT NULL)
            THROW 51406, 'Card payments require a simulated authorization code and no cash amount.', 1;

        INSERT INTO dbo.Payment (ReservationID, PaidAmount)
        VALUES (@ReservationID, @PaidAmount);

        SET @NewPaymentID = CONVERT(INT, SCOPE_IDENTITY());

        IF @PaymentMethod = N'CASH'
        BEGIN
            INSERT INTO dbo.CashPayment (PaymentID, CashReceived)
            VALUES (@NewPaymentID, @CashReceived);
        END
        ELSE
        BEGIN
            INSERT INTO dbo.CardPayment (PaymentID, SimulatedAuthorizationCode)
            VALUES (@NewPaymentID, @SimulatedAuthorizationCode);
        END;

        COMMIT TRANSACTION;
        SET @PaymentID = @NewPaymentID;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- P6: Cancel a batch of confirmed reservations atomically.
CREATE OR ALTER PROCEDURE dbo.usp_BatchCancelReservations
    @ReservationIdsJson NVARCHAR(MAX),
    @CancelledCount INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET ARITHABORT ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET NUMERIC_ROUNDABORT OFF;

    SET @CancelledCount = 0;

    DECLARE @RequestedReservations TABLE (ReservationID INT NULL);
    DECLARE @RequestedCount INT;
    DECLARE @UpdatedCount INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @ReservationIdsJson IS NULL OR ISJSON(@ReservationIdsJson) <> 1
            THROW 51501, 'Provide a JSON array of reservation IDs.', 1;

        IF NOT EXISTS
        (
            SELECT 1
            FROM OPENJSON(N'[' + @ReservationIdsJson + N']') AS j
            WHERE j.[type] = 4
        )
            THROW 51501, 'Provide a JSON array of reservation IDs.', 1;

        INSERT INTO @RequestedReservations (ReservationID)
        SELECT CASE WHEN j.[type] = 2 THEN TRY_CONVERT(INT, j.[value]) END
        FROM OPENJSON(@ReservationIdsJson) AS j;

        IF EXISTS
        (
            SELECT 1 FROM @RequestedReservations
            WHERE ReservationID IS NULL OR ReservationID <= 0
        )
            THROW 51502, 'Each reservation ID must be a positive whole number.', 1;

        SELECT @RequestedCount = COUNT(DISTINCT ReservationID)
        FROM @RequestedReservations;

        IF @RequestedCount = 0
            THROW 51503, 'Select at least one reservation to cancel.', 1;

        UPDATE res
        SET ReservationStatus = N'CANCELLED'
        FROM dbo.Reservation AS res
        WHERE res.ReservationStatus = N'CONFIRMED'
          AND EXISTS
          (
              SELECT 1 FROM @RequestedReservations AS req
              WHERE req.ReservationID = res.ReservationID
          );

        SET @UpdatedCount = @@ROWCOUNT;

        IF @UpdatedCount <> @RequestedCount
            THROW 51504, 'The batch contains a missing reservation or one that is no longer confirmed.', 1;

        COMMIT TRANSACTION;
        SET @CancelledCount = @UpdatedCount;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- P7: Search available vehicles with optional filters, sorting, and paging.
CREATE OR ALTER PROCEDURE dbo.usp_SearchAvailableVehicles
    @PlannedPickupAt DATETIME2(0),
    @PlannedReturnAt DATETIME2(0),
    @VehicleCategoryID INT = NULL,
    @SearchText NVARCHAR(100) = NULL,
    @MaxDailyRate DECIMAL(12,2) = NULL,
    @SortBy NVARCHAR(15) = N'PRICE_ASC',
    @PageNumber INT = 1,
    @PageSize INT = 10
AS
BEGIN
    SET NOCOUNT ON;

    SET @SearchText = NULLIF(TRIM(@SearchText), N'');
    SET @SortBy = UPPER(TRIM(@SortBy));

    IF @PlannedPickupAt IS NULL OR @PlannedReturnAt IS NULL
       OR @PlannedReturnAt <= @PlannedPickupAt
        THROW 51601, 'Enter a pickup time followed by a later return time.', 1;

    IF @PageNumber IS NULL OR @PageNumber < 1
       OR @PageSize IS NULL OR @PageSize < 1 OR @PageSize > 100
        THROW 51602, 'Use a page number of at least 1 and a page size from 1 to 100.', 1;

    IF @SortBy IS NULL OR @SortBy NOT IN (N'PRICE_ASC', N'PRICE_DESC', N'NAME_ASC')
        THROW 51603, 'Choose PRICE_ASC, PRICE_DESC, or NAME_ASC as the sort order.', 1;

    IF @MaxDailyRate < 0
        THROW 51604, 'The maximum daily rate cannot be negative.', 1;

    DECLARE @OffsetRows BIGINT = CONVERT(BIGINT, @PageNumber - 1) * @PageSize;

    SELECT
        av.VehicleID,
        av.RegistrationPlate,
        av.Make,
        av.Model,
        av.CategoryName,
        av.PricingPlanID,
        av.DailyRate,
        av.BillableDays,
        av.BaseRentalEstimate,
        COUNT_BIG(*) OVER () AS TotalMatchCount
    FROM dbo.fn_AvailableVehicles(@PlannedPickupAt, @PlannedReturnAt, @VehicleCategoryID) AS av
    WHERE (@MaxDailyRate IS NULL OR av.DailyRate <= @MaxDailyRate)
      AND (@SearchText IS NULL
           OR CHARINDEX(@SearchText, CONCAT(av.Make, N' ', av.Model, N' ', av.RegistrationPlate)) > 0)
    ORDER BY
        CASE WHEN @SortBy = N'PRICE_ASC' THEN av.DailyRate END ASC,
        CASE WHEN @SortBy = N'PRICE_DESC' THEN av.DailyRate END DESC,
        CASE WHEN @SortBy = N'NAME_ASC' THEN av.Make END ASC,
        CASE WHEN @SortBy = N'NAME_ASC' THEN av.Model END ASC,
        av.VehicleID
    OFFSET @OffsetRows ROWS FETCH NEXT @PageSize ROWS ONLY;
END;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- P8: Hand over the vehicle and convert a confirmed reservation into a rental.
CREATE OR ALTER PROCEDURE dbo.usp_StartRental
    @ReservationID INT,
    @PickupEmployeeID INT,
    @PickupOdometerKm INT,
    @PickupFuelLevelPercent DECIMAL(5,2),
    @ActualPickupAt DATETIME2(0) = NULL,
    @ConditionNotes NVARCHAR(500) = NULL,
    @RentalID INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET ARITHABORT ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET NUMERIC_ROUNDABORT OFF;

    SET @RentalID = NULL;
    SET @ConditionNotes = NULLIF(TRIM(@ConditionNotes), N'');

    DECLARE @VehicleID INT;
    DECLARE @CustomerID INT;
    DECLARE @ReservationStatus NVARCHAR(20);
    DECLARE @OperationalStatus NVARCHAR(20);
    DECLARE @VehicleOdometerKm INT;
    DECLARE @CreatedAt DATETIME2(0);
    DECLARE @Now DATETIME2(0);
    DECLARE @PickupDate DATE;
    DECLARE @NewRentalID INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @VehicleID = VehicleID
        FROM dbo.Reservation WITH (READCOMMITTEDLOCK)
        WHERE ReservationID = @ReservationID;

        IF @VehicleID IS NULL
            THROW 51701, 'The reservation was not found.', 1;

        SELECT @OperationalStatus = OperationalStatus, @VehicleOdometerKm = CurrentOdometerKm
        FROM dbo.Vehicle WITH (UPDLOCK, HOLDLOCK)
        WHERE VehicleID = @VehicleID;

        SELECT @CustomerID = CustomerID, @ReservationStatus = ReservationStatus, @CreatedAt = CreatedAt
        FROM dbo.Reservation WITH (UPDLOCK, HOLDLOCK)
        WHERE ReservationID = @ReservationID AND VehicleID = @VehicleID;

        IF @ReservationStatus IS NULL OR @ReservationStatus <> N'CONFIRMED'
            THROW 51702, 'Only a confirmed reservation can start a rental.', 1;

        IF @OperationalStatus IS NULL OR @OperationalStatus <> N'ACTIVE'
            THROW 51703, 'The vehicle must be active at handover.', 1;

        IF NOT EXISTS
        (
            SELECT 1 FROM dbo.EmployeeRole WITH (HOLDLOCK)
            WHERE EmployeeID = @PickupEmployeeID AND RoleCode = N'RENTAL_AGENT'
        )
            THROW 51704, 'The pickup employee must have the rental agent role.', 1;

        SET @Now = SYSDATETIME();
        SET @ActualPickupAt = COALESCE(@ActualPickupAt, @Now);
        SET @PickupDate = CONVERT(DATE, @ActualPickupAt);

        IF @ActualPickupAt < @CreatedAt OR @ActualPickupAt > @Now
            THROW 51705, 'Pickup must be between reservation creation and the current time.', 1;

        IF NOT EXISTS
        (
            SELECT 1 FROM dbo.DriverLicense WITH (HOLDLOCK)
            WHERE CustomerID = @CustomerID AND IssueDate <= @PickupDate AND ExpiryDate >= @PickupDate
        )
            THROW 51706, 'The reservation holder needs a valid driver license at pickup.', 1;

        IF EXISTS
        (
            SELECT 1
            FROM dbo.Rental AS r
            JOIN dbo.Reservation AS res ON res.ReservationID = r.ReservationID
            WHERE res.VehicleID = @VehicleID
              AND (r.ActualReturnAt IS NULL
                   OR (r.ActualPickupAt <= @ActualPickupAt AND r.ActualReturnAt > @ActualPickupAt))
        )
            THROW 51707, 'The vehicle is already out on a rental.', 1;

        IF EXISTS
        (
            SELECT 1
            FROM dbo.Reservation AS res
            WHERE res.VehicleID = @VehicleID AND res.ReservationID <> @ReservationID
              AND res.ReservationStatus = N'CONFIRMED'
              AND res.PlannedPickupAt <= @ActualPickupAt AND res.PlannedReturnAt > @ActualPickupAt
        )
            THROW 51708, 'Another confirmed booking has this vehicle at the pickup time.', 1;

        IF EXISTS
        (
            SELECT 1 FROM dbo.VehicleMaintenance
            WHERE VehicleID = @VehicleID AND PlannedStartAt <= @ActualPickupAt
              AND (ActualEndAt IS NULL OR ActualEndAt > @ActualPickupAt)
        )
            THROW 51709, 'The vehicle has maintenance that is not completed at pickup.', 1;

        IF @PickupOdometerKm IS NULL OR @PickupOdometerKm < @VehicleOdometerKm
            THROW 51710, 'The pickup odometer cannot be lower than the recorded vehicle odometer.', 1;

        IF @PickupFuelLevelPercent IS NULL OR @PickupFuelLevelPercent NOT BETWEEN 0 AND 100
            THROW 51711, 'Enter a pickup fuel level from 0 to 100 percent.', 1;

        INSERT INTO dbo.Rental (ReservationID, PickupEmployeeID, ActualPickupAt)
        VALUES (@ReservationID, @PickupEmployeeID, @ActualPickupAt);

        SET @NewRentalID = CONVERT(INT, SCOPE_IDENTITY());

        INSERT INTO dbo.RentalInspection
            (RentalID, InspectionType, OdometerKm, FuelLevelPercent, ConditionNotes)
        VALUES
            (@NewRentalID, N'PICKUP', @PickupOdometerKm, @PickupFuelLevelPercent, @ConditionNotes);

        UPDATE dbo.Reservation
        SET ReservationStatus = N'CONVERTED'
        WHERE ReservationID = @ReservationID;

        COMMIT TRANSACTION;
        SET @RentalID = @NewRentalID;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P9: Save a pricing plan and optionally close the previous open period.
CREATE OR ALTER PROCEDURE dbo.usp_SavePricingPlan
    @Operation NVARCHAR(10),
    @PricingPlanID INT = NULL OUTPUT,
    @VehicleCategoryID INT = NULL,
    @DailyRate DECIMAL(12,2) = NULL,
    @RateStartDate DATE = NULL,
    @RateEndDate DATE = NULL,
    @ClosePreviousOpenPlan BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @Operation = UPPER(TRIM(@Operation));

    DECLARE @SavedPlanID INT = @PricingPlanID;
    DECLARE @PlanCategoryID INT;
    DECLARE @PreviousOpenPlanID INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Operation IS NULL OR @Operation NOT IN (N'CREATE', N'UPDATE', N'DELETE')
            THROW 51801, 'Choose CREATE, UPDATE, or DELETE for the pricing plan.', 1;

        IF @Operation = N'CREATE'
        BEGIN
            IF @PricingPlanID IS NOT NULL
                THROW 51802, 'Leave the pricing plan ID empty when creating a plan.', 1;
            SET @PlanCategoryID = @VehicleCategoryID;
        END
        ELSE
        BEGIN
            SELECT @PlanCategoryID = VehicleCategoryID
            FROM dbo.PricingPlan WITH (READCOMMITTEDLOCK)
            WHERE PricingPlanID = @PricingPlanID;

            IF @PlanCategoryID IS NULL
                THROW 51803, 'The pricing plan was not found.', 1;

            IF @VehicleCategoryID IS NOT NULL AND @VehicleCategoryID <> @PlanCategoryID
                THROW 51804, 'A pricing plan stays in its original category.', 1;
        END;

        IF NOT EXISTS
        (
            SELECT 1 FROM dbo.VehicleCategory WITH (UPDLOCK, HOLDLOCK)
            WHERE VehicleCategoryID = @PlanCategoryID
        )
            THROW 51805, 'The vehicle category was not found.', 1;

        IF @Operation <> N'CREATE' AND NOT EXISTS
        (
            SELECT 1 FROM dbo.PricingPlan WITH (UPDLOCK, HOLDLOCK)
            WHERE PricingPlanID = @PricingPlanID AND VehicleCategoryID = @PlanCategoryID
        )
            THROW 51803, 'The pricing plan was not found.', 1;

        IF @Operation = N'DELETE'
        BEGIN
            IF EXISTS (SELECT 1 FROM dbo.Reservation WHERE PricingPlanID = @PricingPlanID)
                THROW 51806, 'A pricing plan used in a reservation cannot be deleted.', 1;

            DELETE FROM dbo.PricingPlan WHERE PricingPlanID = @PricingPlanID;
        END
        ELSE
        BEGIN
            IF @DailyRate IS NULL OR @DailyRate <= 0 OR @RateStartDate IS NULL
               OR (@RateEndDate IS NOT NULL AND @RateEndDate <= @RateStartDate)
                THROW 51807, 'Enter a positive daily rate and a valid pricing period.', 1;

            IF @Operation = N'CREATE' AND @ClosePreviousOpenPlan = 1
            BEGIN
                SELECT @PreviousOpenPlanID = PricingPlanID
                FROM dbo.PricingPlan
                WHERE VehicleCategoryID = @PlanCategoryID AND RateEndDate IS NULL
                  AND RateStartDate < @RateStartDate;

                IF @PreviousOpenPlanID IS NOT NULL
                BEGIN
                    IF EXISTS
                    (
                        SELECT 1 FROM dbo.Reservation
                        WHERE PricingPlanID = @PreviousOpenPlanID AND PlannedPickupAt >= @RateStartDate
                    )
                        THROW 51808, 'Closing this price period would exclude an existing reservation.', 1;

                    UPDATE dbo.PricingPlan
                    SET RateEndDate = @RateStartDate
                    WHERE PricingPlanID = @PreviousOpenPlanID;
                END;
            END;

            IF EXISTS
            (
                SELECT 1 FROM dbo.PricingPlan WITH (UPDLOCK, HOLDLOCK)
                WHERE VehicleCategoryID = @PlanCategoryID
                  AND (@PricingPlanID IS NULL OR PricingPlanID <> @PricingPlanID)
                  AND (@RateEndDate IS NULL OR RateStartDate < @RateEndDate)
                  AND (RateEndDate IS NULL OR RateEndDate > @RateStartDate)
            )
                THROW 51809, 'The pricing period overlaps another plan for this category.', 1;

            IF @Operation = N'UPDATE'
            BEGIN
                IF EXISTS
                (
                    SELECT 1 FROM dbo.Reservation
                    WHERE PricingPlanID = @PricingPlanID
                      AND (PlannedPickupAt < @RateStartDate
                           OR (@RateEndDate IS NOT NULL AND PlannedPickupAt >= @RateEndDate))
                )
                    THROW 51808, 'Changing this price period would exclude an existing reservation.', 1;

                UPDATE dbo.PricingPlan
                SET DailyRate = @DailyRate, RateStartDate = @RateStartDate, RateEndDate = @RateEndDate
                WHERE PricingPlanID = @PricingPlanID;
            END
            ELSE
            BEGIN
                INSERT INTO dbo.PricingPlan (VehicleCategoryID, DailyRate, RateStartDate, RateEndDate)
                VALUES (@PlanCategoryID, @DailyRate, @RateStartDate, @RateEndDate);

                SET @SavedPlanID = CONVERT(INT, SCOPE_IDENTITY());
            END;
        END;

        COMMIT TRANSACTION;
        SET @PricingPlanID = @SavedPlanID;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P10: Schedule, update, complete, or delete a maintenance visit.
CREATE OR ALTER PROCEDURE dbo.usp_SaveMaintenance
    @Operation NVARCHAR(10),
    @VehicleMaintenanceID INT = NULL OUTPUT,
    @VehicleID INT = NULL,
    @Reason NVARCHAR(250) = NULL,
    @PlannedStartAt DATETIME2(0) = NULL,
    @PlannedEndAt DATETIME2(0) = NULL,
    @ActualEndAt DATETIME2(0) = NULL,
    @ServiceCost DECIMAL(12,2) = NULL,
    @DamageReportID INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @Operation = UPPER(TRIM(@Operation));
    SET @Reason = NULLIF(TRIM(@Reason), N'');

    DECLARE @SavedMaintenanceID INT = @VehicleMaintenanceID;
    DECLARE @TargetVehicleID INT;
    DECLARE @ExistingEndAt DATETIME2(0);
    DECLARE @Now DATETIME2(0);

    BEGIN TRY
        BEGIN TRANSACTION;
        SET @Now = SYSDATETIME();

        IF @Operation IS NULL OR @Operation NOT IN (N'CREATE', N'UPDATE', N'COMPLETE', N'DELETE')
            THROW 52001, 'Choose CREATE, UPDATE, COMPLETE, or DELETE for maintenance.', 1;

        IF @Operation = N'CREATE'
        BEGIN
            IF @VehicleMaintenanceID IS NOT NULL
                THROW 52002, 'Leave the maintenance ID empty when scheduling a visit.', 1;
            SET @TargetVehicleID = @VehicleID;
        END
        ELSE
        BEGIN
            SELECT @TargetVehicleID = VehicleID
            FROM dbo.VehicleMaintenance WITH (READCOMMITTEDLOCK)
            WHERE VehicleMaintenanceID = @VehicleMaintenanceID;

            IF @TargetVehicleID IS NULL
                THROW 52003, 'The maintenance visit was not found.', 1;

            IF @VehicleID IS NOT NULL AND @VehicleID <> @TargetVehicleID
                THROW 52004, 'A maintenance visit stays with its original vehicle.', 1;
        END;

        IF NOT EXISTS
        (
            SELECT 1 FROM dbo.Vehicle WITH (UPDLOCK, HOLDLOCK)
            WHERE VehicleID = @TargetVehicleID
        )
            THROW 52005, 'The maintenance vehicle was not found.', 1;

        IF @Operation <> N'CREATE'
        BEGIN
            SELECT @ExistingEndAt = ActualEndAt
            FROM dbo.VehicleMaintenance WITH (UPDLOCK, HOLDLOCK)
            WHERE VehicleMaintenanceID = @VehicleMaintenanceID AND VehicleID = @TargetVehicleID;

            IF @@ROWCOUNT = 0
                THROW 52003, 'The maintenance visit was not found.', 1;

            IF @ExistingEndAt IS NOT NULL
                THROW 52006, 'A completed maintenance visit is retained in the service history.', 1;
        END;

        IF @Operation = N'DELETE'
        BEGIN
            DELETE FROM dbo.VehicleMaintenance WHERE VehicleMaintenanceID = @SavedMaintenanceID;
        END
        ELSE IF @Operation = N'COMPLETE'
        BEGIN
            SET @ActualEndAt = COALESCE(@ActualEndAt, @Now);
            IF @ActualEndAt > @Now OR @ServiceCost IS NULL OR @ServiceCost < 0
                THROW 52007, 'Enter a nonfuture completion time and a nonnegative service cost.', 1;

            UPDATE dbo.VehicleMaintenance
            SET ActualEndAt = @ActualEndAt, ServiceCost = @ServiceCost
            WHERE VehicleMaintenanceID = @SavedMaintenanceID;
        END
        ELSE
        BEGIN
            IF @Reason IS NULL OR @PlannedStartAt IS NULL OR @PlannedEndAt IS NULL
               OR @PlannedEndAt <= @PlannedStartAt OR @ActualEndAt IS NOT NULL OR @ServiceCost IS NOT NULL
                THROW 52008, 'Enter a reason and valid planned times. Use COMPLETE for the actual cost and end time.', 1;

            IF EXISTS
            (
                SELECT 1 FROM dbo.Reservation
                WHERE VehicleID = @TargetVehicleID AND ReservationStatus IN (N'CONFIRMED', N'CONVERTED')
                  AND PlannedPickupAt < @PlannedEndAt AND PlannedReturnAt > @PlannedStartAt
            )
                THROW 52009, 'Maintenance overlaps a noncancelled reservation for this vehicle.', 1;

            IF EXISTS
            (
                SELECT 1
                FROM dbo.Rental AS r
                JOIN dbo.Reservation AS res ON res.ReservationID = r.ReservationID
                WHERE res.VehicleID = @TargetVehicleID AND r.ActualPickupAt < @PlannedEndAt
                  AND COALESCE(r.ActualReturnAt,
                         CASE WHEN res.PlannedReturnAt > @Now THEN res.PlannedReturnAt ELSE @Now END)
                      > @PlannedStartAt
            )
                THROW 52010, 'Maintenance overlaps a rental for this vehicle.', 1;

            IF EXISTS
            (
                SELECT 1 FROM dbo.VehicleMaintenance
                WHERE VehicleID = @TargetVehicleID
                  AND (@VehicleMaintenanceID IS NULL OR VehicleMaintenanceID <> @VehicleMaintenanceID)
                  AND PlannedStartAt < @PlannedEndAt AND PlannedEndAt > @PlannedStartAt
            )
                THROW 52011, 'Maintenance overlaps another service appointment.', 1;

            IF @Operation = N'CREATE'
            BEGIN
                INSERT INTO dbo.VehicleMaintenance (VehicleID, Reason, PlannedStartAt, PlannedEndAt)
                VALUES (@TargetVehicleID, @Reason, @PlannedStartAt, @PlannedEndAt);

                SET @SavedMaintenanceID = CONVERT(INT, SCOPE_IDENTITY());
            END
            ELSE
            BEGIN
                UPDATE dbo.VehicleMaintenance
                SET Reason = @Reason, PlannedStartAt = @PlannedStartAt, PlannedEndAt = @PlannedEndAt
                WHERE VehicleMaintenanceID = @SavedMaintenanceID;
            END;
        END;

        IF @Operation <> N'DELETE' AND @DamageReportID IS NOT NULL
        BEGIN
            UPDATE dr
            SET VehicleMaintenanceID = @SavedMaintenanceID
            FROM dbo.DamageReport AS dr
            JOIN dbo.Rental AS r ON r.RentalID = dr.RentalID
            JOIN dbo.Reservation AS res ON res.ReservationID = r.ReservationID
            WHERE dr.DamageReportID = @DamageReportID AND res.VehicleID = @TargetVehicleID;

            IF @@ROWCOUNT = 0
                THROW 52012, 'The damage report must belong to the maintenance vehicle.', 1;
        END;

        COMMIT TRANSACTION;
        SET @VehicleMaintenanceID = @SavedMaintenanceID;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P11: Manage fleet records. Delete retires a vehicle and preserves its history.
CREATE OR ALTER PROCEDURE dbo.usp_SaveVehicle
    @Operation NVARCHAR(10),
    @VehicleID INT = NULL OUTPUT,
    @VehicleCategoryID INT = NULL,
    @RegistrationPlate NVARCHAR(20) = NULL,
    @Make NVARCHAR(60) = NULL,
    @Model NVARCHAR(60) = NULL,
    @ModelYear SMALLINT = NULL,
    @CurrentOdometerKm INT = NULL,
    @OperationalStatus NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @Operation = UPPER(TRIM(@Operation));
    SET @RegistrationPlate = NULLIF(UPPER(TRIM(@RegistrationPlate)), N'');
    SET @Make = NULLIF(TRIM(@Make), N'');
    SET @Model = NULLIF(TRIM(@Model), N'');
    SET @OperationalStatus = UPPER(TRIM(@OperationalStatus));

    DECLARE @SavedVehicleID INT = @VehicleID;
    DECLARE @PreviousCategoryID INT;
    DECLARE @PreviousOdometerKm INT;
    DECLARE @PreviousStatus NVARCHAR(20);

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Operation IS NULL OR @Operation NOT IN (N'CREATE', N'UPDATE', N'DELETE')
            THROW 52101, 'Choose CREATE, UPDATE, or DELETE for the vehicle.', 1;

        IF @Operation <> N'CREATE'
        BEGIN
            SELECT @PreviousCategoryID = VehicleCategoryID,
                   @PreviousOdometerKm = CurrentOdometerKm, @PreviousStatus = OperationalStatus
            FROM dbo.Vehicle WITH (UPDLOCK, HOLDLOCK)
            WHERE VehicleID = @VehicleID;

            IF @PreviousCategoryID IS NULL
                THROW 52102, 'The vehicle was not found.', 1;
        END;

        IF @Operation = N'DELETE' OR @OperationalStatus = N'RETIRED'
        BEGIN
            IF EXISTS
            (
                SELECT 1 FROM dbo.Reservation
                WHERE VehicleID = @VehicleID AND ReservationStatus = N'CONFIRMED'
            ) OR EXISTS
            (
                SELECT 1 FROM dbo.Rental AS r
                JOIN dbo.Reservation AS res ON res.ReservationID = r.ReservationID
                WHERE res.VehicleID = @VehicleID AND r.ActualReturnAt IS NULL
            )
                THROW 52103, 'Resolve confirmed reservations and open rentals before retiring the vehicle.', 1;
        END;

        IF @Operation = N'DELETE'
        BEGIN
            UPDATE dbo.Vehicle SET OperationalStatus = N'RETIRED' WHERE VehicleID = @VehicleID;
        END
        ELSE
        BEGIN
            SET @VehicleCategoryID = COALESCE(@VehicleCategoryID, @PreviousCategoryID);
            SET @CurrentOdometerKm = COALESCE(@CurrentOdometerKm, @PreviousOdometerKm);
            SET @OperationalStatus = COALESCE(@OperationalStatus, @PreviousStatus, N'ACTIVE');

            IF @RegistrationPlate IS NULL OR @Make IS NULL OR @Model IS NULL OR @ModelYear IS NULL
               OR @ModelYear <= 0 OR @CurrentOdometerKm IS NULL OR @CurrentOdometerKm < 0
               OR @OperationalStatus NOT IN (N'ACTIVE', N'OUT_OF_SERVICE', N'RETIRED')
                THROW 52104, 'Enter valid vehicle details, an odometer reading, and a fleet status.', 1;

            IF NOT EXISTS
            (
                SELECT 1 FROM dbo.VehicleCategory WITH (HOLDLOCK)
                WHERE VehicleCategoryID = @VehicleCategoryID
            )
                THROW 52105, 'The vehicle category was not found.', 1;

            IF @VehicleID IS NOT NULL AND @Operation = N'CREATE'
                THROW 52106, 'Leave the vehicle ID empty when registering a vehicle.', 1;

            IF EXISTS
            (
                SELECT 1 FROM dbo.Vehicle
                WHERE RegistrationPlate = @RegistrationPlate
                  AND (@VehicleID IS NULL OR VehicleID <> @VehicleID)
            )
                THROW 52107, 'The registration plate is already assigned to a vehicle.', 1;

            IF @Operation = N'UPDATE'
            BEGIN
                IF @VehicleCategoryID <> @PreviousCategoryID
                   AND EXISTS (SELECT 1 FROM dbo.Reservation WHERE VehicleID = @VehicleID)
                    THROW 52108, 'A vehicle with reservation history stays in its recorded category.', 1;

                IF @CurrentOdometerKm < @PreviousOdometerKm
                    THROW 52109, 'The vehicle odometer cannot decrease.', 1;

                UPDATE dbo.Vehicle
                SET VehicleCategoryID = @VehicleCategoryID, RegistrationPlate = @RegistrationPlate,
                    Make = @Make, Model = @Model, ModelYear = @ModelYear,
                    CurrentOdometerKm = @CurrentOdometerKm, OperationalStatus = @OperationalStatus
                WHERE VehicleID = @VehicleID;
            END
            ELSE
            BEGIN
                INSERT INTO dbo.Vehicle
                    (VehicleCategoryID, RegistrationPlate, Make, Model, ModelYear, CurrentOdometerKm, OperationalStatus)
                VALUES
                    (@VehicleCategoryID, @RegistrationPlate, @Make, @Model, @ModelYear,
                     @CurrentOdometerKm, @OperationalStatus);

                SET @SavedVehicleID = CONVERT(INT, SCOPE_IDENTITY());
            END;
        END;

        COMMIT TRANSACTION;
        SET @VehicleID = @SavedVehicleID;
        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- P12: Manage vehicle categories without removing referenced categories.
CREATE OR ALTER PROCEDURE dbo.usp_SaveVehicleCategory
    @Operation NVARCHAR(10),
    @VehicleCategoryID INT = NULL OUTPUT,
    @CategoryName NVARCHAR(60) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SET @Operation = UPPER(TRIM(@Operation));
    SET @CategoryName = NULLIF(TRIM(@CategoryName), N'');

    IF @Operation IS NULL OR @Operation NOT IN (N'CREATE', N'UPDATE', N'DELETE')
        THROW 52201, 'Choose CREATE, UPDATE, or DELETE for the vehicle category.', 1;

    IF @Operation = N'DELETE'
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.Vehicle WHERE VehicleCategoryID = @VehicleCategoryID)
           OR EXISTS (SELECT 1 FROM dbo.PricingPlan WHERE VehicleCategoryID = @VehicleCategoryID)
            THROW 52202, 'A category with vehicles or pricing plans cannot be deleted.', 1;

        DELETE FROM dbo.VehicleCategory WHERE VehicleCategoryID = @VehicleCategoryID;

        IF @@ROWCOUNT = 0
            THROW 52203, 'The vehicle category was not found.', 1;
    END
    ELSE
    BEGIN
        IF @CategoryName IS NULL
            THROW 52204, 'Enter a category name.', 1;

        IF @Operation = N'CREATE'
        BEGIN
            IF @VehicleCategoryID IS NOT NULL
                THROW 52205, 'Leave the category ID empty when creating a category.', 1;

            INSERT INTO dbo.VehicleCategory (CategoryName) VALUES (@CategoryName);
            SET @VehicleCategoryID = CONVERT(INT, SCOPE_IDENTITY());
        END
        ELSE
        BEGIN
            UPDATE dbo.VehicleCategory SET CategoryName = @CategoryName
            WHERE VehicleCategoryID = @VehicleCategoryID;

            IF @@ROWCOUNT = 0
                THROW 52203, 'The vehicle category was not found.', 1;
        END;
    END;

    RETURN 0;
END;
GO
