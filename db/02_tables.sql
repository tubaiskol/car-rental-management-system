/* 02_tables.sql
   CREATE TABLE statements with ALL constraints named (PK_, FK_, UQ_, CK_, DF_). Create parent tables first; add circular FKs with ALTER TABLE at the end of this file.
   The current database is already $(DbName) (set by 01_create_database.sql). Do not add USE statements. */

-- Keep SET options consistent across SSMS and sqlcmd.
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;
GO

CREATE TABLE dbo.Customer
(
    CustomerID INT IDENTITY(1,1) NOT NULL,
    FirstName NVARCHAR(60) NOT NULL,
    LastName NVARCHAR(60) NOT NULL,
    Email NVARCHAR(254) NOT NULL,

    CONSTRAINT PK_Customer PRIMARY KEY (CustomerID)
);
GO

CREATE TABLE dbo.CustomerPhone
(
    CustomerID INT NOT NULL,
    PhoneNumber NVARCHAR(25) NOT NULL,

    CONSTRAINT PK_CustomerPhone
        PRIMARY KEY (CustomerID, PhoneNumber),

    CONSTRAINT FK_CustomerPhone_Customer_CustomerID
        FOREIGN KEY (CustomerID) REFERENCES dbo.Customer (CustomerID)
        ON DELETE CASCADE
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.DriverLicense
(
    DriverLicenseID INT IDENTITY(1,1) NOT NULL,
    CustomerID INT NOT NULL,
    LicenseNumber NVARCHAR(40) NOT NULL,
    IssueDate DATE NOT NULL,
    ExpiryDate DATE NOT NULL,

    CONSTRAINT PK_DriverLicense
        PRIMARY KEY (DriverLicenseID),

    CONSTRAINT UQ_DriverLicense_CustomerID
        UNIQUE (CustomerID),

    CONSTRAINT UQ_DriverLicense_LicenseNumber
        UNIQUE (LicenseNumber),

    CONSTRAINT CK_DriverLicense_DateOrder
        CHECK (ExpiryDate > IssueDate),

    CONSTRAINT FK_DriverLicense_Customer_CustomerID
        FOREIGN KEY (CustomerID) REFERENCES dbo.Customer (CustomerID)
        ON DELETE CASCADE
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.Employee
(
    EmployeeID INT IDENTITY(1,1) NOT NULL,
    FirstName NVARCHAR(60) NOT NULL,
    LastName NVARCHAR(60) NOT NULL,
    WorkEmail NVARCHAR(254) NOT NULL,
    SupervisorID INT NULL,

    CONSTRAINT PK_Employee
        PRIMARY KEY (EmployeeID),

    CONSTRAINT UQ_Employee_WorkEmail
        UNIQUE (WorkEmail),

    CONSTRAINT CK_Employee_NoSelfSupervision
        CHECK (SupervisorID IS NULL OR SupervisorID <> EmployeeID),

    CONSTRAINT FK_Employee_Employee_SupervisorID
        FOREIGN KEY (SupervisorID) REFERENCES dbo.Employee (EmployeeID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.EmployeeRole
(
    EmployeeID INT NOT NULL,
    RoleCode NVARCHAR(30) NOT NULL,

    CONSTRAINT PK_EmployeeRole
        PRIMARY KEY (EmployeeID, RoleCode),

    CONSTRAINT CK_EmployeeRole_RoleCode
        CHECK (RoleCode IN
        (
            N'BRANCH_ADMINISTRATOR',
            N'RENTAL_AGENT',
            N'FLEET_STAFF',
            N'BILLING_STAFF'
        )),

    CONSTRAINT FK_EmployeeRole_Employee_EmployeeID
        FOREIGN KEY (EmployeeID) REFERENCES dbo.Employee (EmployeeID)
        ON DELETE CASCADE
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.VehicleCategory
(
    VehicleCategoryID INT IDENTITY(1,1) NOT NULL,
    CategoryName NVARCHAR(60) NOT NULL,

    CONSTRAINT PK_VehicleCategory
        PRIMARY KEY (VehicleCategoryID),

    CONSTRAINT UQ_VehicleCategory_CategoryName
        UNIQUE (CategoryName)
);
GO

CREATE TABLE dbo.Vehicle
(
    VehicleID INT IDENTITY(1,1) NOT NULL,
    VehicleCategoryID INT NOT NULL,
    RegistrationPlate NVARCHAR(20) NOT NULL,
    Make NVARCHAR(60) NOT NULL,
    Model NVARCHAR(60) NOT NULL,
    ModelYear SMALLINT NOT NULL,
    CurrentOdometerKm INT NOT NULL,
    OperationalStatus NVARCHAR(20) NOT NULL
        CONSTRAINT DF_Vehicle_OperationalStatus DEFAULT (N'ACTIVE'),

    CONSTRAINT PK_Vehicle
        PRIMARY KEY (VehicleID),

    CONSTRAINT UQ_Vehicle_RegistrationPlate
        UNIQUE (RegistrationPlate),

    CONSTRAINT CK_Vehicle_CurrentOdometerKm
        CHECK (CurrentOdometerKm >= 0),

    CONSTRAINT CK_Vehicle_OperationalStatus
        CHECK (OperationalStatus IN (N'ACTIVE', N'OUT_OF_SERVICE', N'RETIRED')),

    CONSTRAINT FK_Vehicle_VehicleCategory_VehicleCategoryID
        FOREIGN KEY (VehicleCategoryID)
        REFERENCES dbo.VehicleCategory (VehicleCategoryID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.PricingPlan
(
    PricingPlanID INT IDENTITY(1,1) NOT NULL,
    VehicleCategoryID INT NOT NULL,
    DailyRate DECIMAL(12,2) NOT NULL,
    RateStartDate DATE NOT NULL,
    RateEndDate DATE NULL,

    CONSTRAINT PK_PricingPlan
        PRIMARY KEY (PricingPlanID),

    CONSTRAINT CK_PricingPlan_DailyRate
        CHECK (DailyRate > 0),

    CONSTRAINT CK_PricingPlan_DateOrder
        CHECK (RateEndDate IS NULL OR RateEndDate > RateStartDate),

    CONSTRAINT FK_PricingPlan_VehicleCategory_VehicleCategoryID
        FOREIGN KEY (VehicleCategoryID)
        REFERENCES dbo.VehicleCategory (VehicleCategoryID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.Reservation
(
    ReservationID INT IDENTITY(1,1) NOT NULL,
    CustomerID INT NOT NULL,
    VehicleID INT NOT NULL,
    PricingPlanID INT NOT NULL,
    CreatedAt DATETIME2(0) NOT NULL
        CONSTRAINT DF_Reservation_CreatedAt DEFAULT (SYSDATETIME()),
    PlannedPickupAt DATETIME2(0) NOT NULL,
    PlannedReturnAt DATETIME2(0) NOT NULL,
    ReservationStatus NVARCHAR(20) NOT NULL
        CONSTRAINT DF_Reservation_ReservationStatus DEFAULT (N'CONFIRMED'),
    QuotedDailyRate DECIMAL(12,2) NOT NULL,
    EstimatedTotal DECIMAL(12,2) NOT NULL,

    CONSTRAINT PK_Reservation
        PRIMARY KEY (ReservationID),

    CONSTRAINT CK_Reservation_PlannedDateOrder
        CHECK (PlannedReturnAt > PlannedPickupAt),

    CONSTRAINT CK_Reservation_ReservationStatus
        CHECK (ReservationStatus IN (N'CONFIRMED', N'CANCELLED', N'CONVERTED')),

    CONSTRAINT CK_Reservation_QuotedDailyRate
        CHECK (QuotedDailyRate > 0),

    CONSTRAINT CK_Reservation_EstimatedTotal
        CHECK (EstimatedTotal >= QuotedDailyRate),

    CONSTRAINT FK_Reservation_Customer_CustomerID
        FOREIGN KEY (CustomerID) REFERENCES dbo.Customer (CustomerID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION,

    CONSTRAINT FK_Reservation_Vehicle_VehicleID
        FOREIGN KEY (VehicleID) REFERENCES dbo.Vehicle (VehicleID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION,

    CONSTRAINT FK_Reservation_PricingPlan_PricingPlanID
        FOREIGN KEY (PricingPlanID) REFERENCES dbo.PricingPlan (PricingPlanID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.AdditionalService
(
    AdditionalServiceID INT IDENTITY(1,1) NOT NULL,
    ServiceName NVARCHAR(80) NOT NULL,
    CurrentUnitFee DECIMAL(12,2) NOT NULL,

    CONSTRAINT PK_AdditionalService
        PRIMARY KEY (AdditionalServiceID),

    CONSTRAINT UQ_AdditionalService_ServiceName
        UNIQUE (ServiceName),

    CONSTRAINT CK_AdditionalService_CurrentUnitFee
        CHECK (CurrentUnitFee >= 0)
);
GO

CREATE TABLE dbo.ReservationService
(
    ReservationServiceID INT IDENTITY(1,1) NOT NULL,
    ReservationID INT NOT NULL,
    AdditionalServiceID INT NOT NULL,
    Quantity INT NOT NULL
        CONSTRAINT DF_ReservationService_Quantity DEFAULT (1),
    QuotedUnitFee DECIMAL(12,2) NOT NULL,
    QuotedServiceTotal AS (Quantity * QuotedUnitFee),

    CONSTRAINT PK_ReservationService
        PRIMARY KEY (ReservationServiceID),

    CONSTRAINT UQ_ReservationService_ReservationID_AdditionalServiceID
        UNIQUE (ReservationID, AdditionalServiceID),

    CONSTRAINT CK_ReservationService_Quantity
        CHECK (Quantity > 0),

    CONSTRAINT CK_ReservationService_QuotedUnitFee
        CHECK (QuotedUnitFee >= 0),

    CONSTRAINT FK_ReservationService_Reservation_ReservationID
        FOREIGN KEY (ReservationID) REFERENCES dbo.Reservation (ReservationID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION,

    CONSTRAINT FK_ReservationService_AdditionalService_AdditionalServiceID
        FOREIGN KEY (AdditionalServiceID)
        REFERENCES dbo.AdditionalService (AdditionalServiceID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.Rental
(
    RentalID INT IDENTITY(1,1) NOT NULL,
    ReservationID INT NOT NULL,
    PickupEmployeeID INT NOT NULL,
    ReturnEmployeeID INT NULL,
    ActualPickupAt DATETIME2(0) NOT NULL,
    ActualReturnAt DATETIME2(0) NULL,

    CONSTRAINT PK_Rental
        PRIMARY KEY (RentalID),

    CONSTRAINT UQ_Rental_ReservationID
        UNIQUE (ReservationID),

    CONSTRAINT CK_Rental_ActualDateOrder
        CHECK (ActualReturnAt IS NULL OR ActualReturnAt >= ActualPickupAt),

    CONSTRAINT CK_Rental_ReturnDetails
        CHECK
        (
            (ActualReturnAt IS NULL AND ReturnEmployeeID IS NULL)
            OR
            (ActualReturnAt IS NOT NULL AND ReturnEmployeeID IS NOT NULL)
        ),

    CONSTRAINT FK_Rental_Reservation_ReservationID
        FOREIGN KEY (ReservationID) REFERENCES dbo.Reservation (ReservationID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION,

    CONSTRAINT FK_Rental_Employee_PickupEmployeeID
        FOREIGN KEY (PickupEmployeeID) REFERENCES dbo.Employee (EmployeeID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION,

    CONSTRAINT FK_Rental_Employee_ReturnEmployeeID
        FOREIGN KEY (ReturnEmployeeID) REFERENCES dbo.Employee (EmployeeID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.RentalInspection
(
    RentalID INT NOT NULL,
    InspectionType NVARCHAR(6) NOT NULL,
    OdometerKm INT NOT NULL,
    FuelLevelPercent DECIMAL(5,2) NOT NULL,
    ConditionNotes NVARCHAR(500) NULL,

    CONSTRAINT PK_RentalInspection
        PRIMARY KEY (RentalID, InspectionType),

    CONSTRAINT CK_RentalInspection_InspectionType
        CHECK (InspectionType IN (N'PICKUP', N'RETURN')),

    CONSTRAINT CK_RentalInspection_OdometerKm
        CHECK (OdometerKm >= 0),

    CONSTRAINT CK_RentalInspection_FuelLevelPercent
        CHECK (FuelLevelPercent BETWEEN 0 AND 100),

    CONSTRAINT FK_RentalInspection_Rental_RentalID
        FOREIGN KEY (RentalID) REFERENCES dbo.Rental (RentalID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.VehicleMaintenance
(
    VehicleMaintenanceID INT IDENTITY(1,1) NOT NULL,
    VehicleID INT NOT NULL,
    Reason NVARCHAR(250) NOT NULL,
    PlannedStartAt DATETIME2(0) NOT NULL,
    PlannedEndAt DATETIME2(0) NOT NULL,
    ActualEndAt DATETIME2(0) NULL,
    ServiceCost DECIMAL(12,2) NULL,

    CONSTRAINT PK_VehicleMaintenance
        PRIMARY KEY (VehicleMaintenanceID),

    CONSTRAINT CK_VehicleMaintenance_PlannedDateOrder
        CHECK (PlannedEndAt > PlannedStartAt),

    CONSTRAINT CK_VehicleMaintenance_CompletionDetails
        CHECK
        (
            (ActualEndAt IS NULL AND ServiceCost IS NULL)
            OR
            (ActualEndAt IS NOT NULL AND ServiceCost IS NOT NULL)
        ),

    CONSTRAINT CK_VehicleMaintenance_ServiceCost
        CHECK (ServiceCost IS NULL OR ServiceCost >= 0),

    CONSTRAINT FK_VehicleMaintenance_Vehicle_VehicleID
        FOREIGN KEY (VehicleID) REFERENCES dbo.Vehicle (VehicleID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.DamageReport
(
    DamageReportID INT IDENTITY(1,1) NOT NULL,
    RentalID INT NOT NULL,
    VehicleMaintenanceID INT NULL,
    ReportedAt DATETIME2(0) NOT NULL
        CONSTRAINT DF_DamageReport_ReportedAt DEFAULT (SYSDATETIME()),
    Description NVARCHAR(1000) NOT NULL,

    CONSTRAINT PK_DamageReport
        PRIMARY KEY (DamageReportID),

    CONSTRAINT FK_DamageReport_Rental_RentalID
        FOREIGN KEY (RentalID) REFERENCES dbo.Rental (RentalID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION,

    CONSTRAINT FK_DamageReport_VehicleMaintenance_VehicleMaintenanceID
        FOREIGN KEY (VehicleMaintenanceID)
        REFERENCES dbo.VehicleMaintenance (VehicleMaintenanceID)
        ON DELETE SET NULL
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.Invoice
(
    InvoiceNumber INT IDENTITY(1,1) NOT NULL,
    RentalID INT NOT NULL,
    IssuedAt DATETIME2(0) NOT NULL
        CONSTRAINT DF_Invoice_IssuedAt DEFAULT (SYSDATETIME()),
    FinalTotal DECIMAL(23,2) NOT NULL
        CONSTRAINT DF_Invoice_FinalTotal DEFAULT (0),

    CONSTRAINT PK_Invoice
        PRIMARY KEY (InvoiceNumber),

    CONSTRAINT UQ_Invoice_RentalID
        UNIQUE (RentalID),

    CONSTRAINT CK_Invoice_FinalTotal
        CHECK (FinalTotal >= 0),

    CONSTRAINT FK_Invoice_Rental_RentalID
        FOREIGN KEY (RentalID) REFERENCES dbo.Rental (RentalID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.InvoiceLine
(
    InvoiceNumber INT NOT NULL,
    [LineNo] INT NOT NULL,
    ChargeType NVARCHAR(20) NOT NULL,
    Description NVARCHAR(250) NOT NULL,
    BillingQuantity INT NOT NULL,
    BillingUnit NVARCHAR(5) NOT NULL,
    UnitPrice DECIMAL(12,2) NOT NULL,
    LineAmount AS (BillingQuantity * UnitPrice) PERSISTED,

    CONSTRAINT PK_InvoiceLine
        PRIMARY KEY (InvoiceNumber, [LineNo]),

    CONSTRAINT CK_InvoiceLine_LineNo
        CHECK ([LineNo] > 0),

    CONSTRAINT CK_InvoiceLine_BillingQuantity
        CHECK (BillingQuantity > 0),

    CONSTRAINT CK_InvoiceLine_UnitPrice
        CHECK (UnitPrice >= 0),

    CONSTRAINT CK_InvoiceLine_ChargeTypeAndUnit
        CHECK
        (
            (ChargeType = N'RENTAL_FEE' AND BillingUnit = N'DAY')
            OR
            (ChargeType = N'ADDITIONAL_SERVICE' AND BillingUnit = N'ITEM')
            OR
            (ChargeType = N'REFUELING' AND BillingUnit = N'FIXED'
                AND BillingQuantity = 1)
        ),

    CONSTRAINT FK_InvoiceLine_Invoice_InvoiceNumber
        FOREIGN KEY (InvoiceNumber) REFERENCES dbo.Invoice (InvoiceNumber)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.Payment
(
    PaymentID INT IDENTITY(1,1) NOT NULL,
    ReservationID INT NOT NULL,
    PaidAt DATETIME2(0) NOT NULL
        CONSTRAINT DF_Payment_PaidAt DEFAULT (SYSDATETIME()),
    PaidAmount DECIMAL(23,2) NOT NULL,

    CONSTRAINT PK_Payment
        PRIMARY KEY (PaymentID),

    CONSTRAINT UQ_Payment_ReservationID
        UNIQUE (ReservationID),

    CONSTRAINT CK_Payment_PaidAmount
        CHECK (PaidAmount > 0),

    CONSTRAINT FK_Payment_Reservation_ReservationID
        FOREIGN KEY (ReservationID) REFERENCES dbo.Reservation (ReservationID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.CashPayment
(
    PaymentID INT NOT NULL,
    CashReceived DECIMAL(23,2) NOT NULL,

    CONSTRAINT PK_CashPayment
        PRIMARY KEY (PaymentID),

    CONSTRAINT CK_CashPayment_CashReceived
        CHECK (CashReceived > 0),

    CONSTRAINT FK_CashPayment_Payment_PaymentID
        FOREIGN KEY (PaymentID) REFERENCES dbo.Payment (PaymentID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.CardPayment
(
    PaymentID INT NOT NULL,
    SimulatedAuthorizationCode NVARCHAR(60) NOT NULL,

    CONSTRAINT PK_CardPayment
        PRIMARY KEY (PaymentID),

    CONSTRAINT FK_CardPayment_Payment_PaymentID
        FOREIGN KEY (PaymentID) REFERENCES dbo.Payment (PaymentID)
        ON DELETE NO ACTION
        ON UPDATE NO ACTION
);
GO

CREATE TABLE dbo.AuditLog
(
    AuditLogID BIGINT IDENTITY(1,1) NOT NULL,
    TableName NVARCHAR(128) NOT NULL,
    RecordKey NVARCHAR(200) NOT NULL,
    ActionType NVARCHAR(6) NOT NULL,
    OldValues NVARCHAR(MAX) NOT NULL,
    NewValues NVARCHAR(MAX) NULL,
    ChangedAt DATETIME2(3) NOT NULL
        CONSTRAINT DF_AuditLog_ChangedAt DEFAULT (SYSDATETIME()),
    ChangedBy NVARCHAR(254) NOT NULL,

    CONSTRAINT PK_AuditLog
        PRIMARY KEY (AuditLogID),

    CONSTRAINT CK_AuditLog_OldValues
        CHECK (ISJSON(OldValues) = 1),

    CONSTRAINT CK_AuditLog_ActionAndNewValues
        CHECK
        (
            (ActionType = N'UPDATE' AND NewValues IS NOT NULL
                AND ISJSON(NewValues) = 1)
            OR
            (ActionType = N'DELETE' AND NewValues IS NULL)
        )
);
GO

CREATE TABLE dbo.EmployeeAccount
(
    EmployeeID INT NOT NULL,
    PasswordHash NVARCHAR(512) NOT NULL,
    IsEnabled BIT NOT NULL
        CONSTRAINT DF_EmployeeAccount_IsEnabled DEFAULT (1),

    CONSTRAINT PK_EmployeeAccount
        PRIMARY KEY (EmployeeID),

    CONSTRAINT FK_EmployeeAccount_Employee_EmployeeID
        FOREIGN KEY (EmployeeID) REFERENCES dbo.Employee (EmployeeID)
        ON DELETE CASCADE
        ON UPDATE NO ACTION
);
GO
