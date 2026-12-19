GO
-- V1: Monthly payment totals, category rankings, and running revenue.
CREATE OR ALTER VIEW dbo.vw_MonthlyRevenueByCategory
AS
WITH MonthlyRevenue AS
(
    SELECT
        m.RevenueMonth,
        pp.VehicleCategoryID,
        COUNT_BIG(*) AS PaymentCount,
        SUM(p.PaidAmount) AS RevenueAmount
    FROM dbo.Payment AS p
    JOIN dbo.Reservation AS r
        ON r.ReservationID = p.ReservationID
    JOIN dbo.PricingPlan AS pp
        ON pp.PricingPlanID = r.PricingPlanID
    CROSS APPLY
    (
        VALUES (DATEFROMPARTS(YEAR(p.PaidAt), MONTH(p.PaidAt), 1))
    ) AS m (RevenueMonth)
    GROUP BY m.RevenueMonth, pp.VehicleCategoryID
)
SELECT
    mr.RevenueMonth,
    mr.VehicleCategoryID,
    c.CategoryName,
    mr.PaymentCount,
    mr.RevenueAmount,
    DENSE_RANK() OVER
    (
        PARTITION BY mr.RevenueMonth
        ORDER BY mr.RevenueAmount DESC
    ) AS MonthlyRevenueRank,
    SUM(mr.RevenueAmount) OVER
    (
        PARTITION BY mr.VehicleCategoryID
        ORDER BY mr.RevenueMonth
        ROWS UNBOUNDED PRECEDING
    ) AS CumulativeRevenueAmount
FROM MonthlyRevenue AS mr
JOIN dbo.VehicleCategory AS c
    ON c.VehicleCategoryID = mr.VehicleCategoryID;
GO

-- V2: Completed rental history and idle time between rentals.
CREATE OR ALTER VIEW dbo.vw_VehicleRentalHistory
AS
WITH VehicleRentalHistory AS
(
    SELECT
        v.VehicleID,
        v.RegistrationPlate,
        c.CategoryName,
        r.RentalID,
        r.ActualPickupAt,
        r.ActualReturnAt,
        ri.OdometerKm - pi.OdometerKm AS DistanceDrivenKm,
        LAG(r.ActualReturnAt) OVER
        (
            PARTITION BY v.VehicleID
            ORDER BY r.ActualPickupAt, r.RentalID
        ) AS PreviousReturnAt
    FROM dbo.Rental AS r
    JOIN dbo.Reservation AS res
        ON res.ReservationID = r.ReservationID
    JOIN dbo.Vehicle AS v
        ON v.VehicleID = res.VehicleID
    JOIN dbo.VehicleCategory AS c
        ON c.VehicleCategoryID = v.VehicleCategoryID
    JOIN dbo.RentalInspection AS pi
        ON pi.RentalID = r.RentalID
       AND pi.InspectionType = N'PICKUP'
    JOIN dbo.RentalInspection AS ri
        ON ri.RentalID = r.RentalID
       AND ri.InspectionType = N'RETURN'
    WHERE r.ActualReturnAt IS NOT NULL
)
SELECT
    VehicleID,
    RegistrationPlate,
    CategoryName,
    RentalID,
    ActualPickupAt,
    ActualReturnAt,
    DistanceDrivenKm,
    PreviousReturnAt,
    DATEDIFF_BIG(SECOND, PreviousReturnAt, ActualPickupAt) / 60 AS IdleMinutes
FROM VehicleRentalHistory;
GO

-- V3: Completed maintenance expenses by month and vehicle category.
CREATE OR ALTER VIEW dbo.vw_MaintenanceExpenseSummary
AS
SELECT
    CASE
        WHEN GROUPING(m.ExpenseMonth) = 1 THEN N'GRAND_TOTAL'
        WHEN GROUPING(c.VehicleCategoryID) = 1 THEN N'MONTH_TOTAL'
        ELSE N'CATEGORY_MONTH'
    END AS SummaryLevel,
    m.ExpenseMonth,
    c.VehicleCategoryID,
    c.CategoryName,
    COUNT_BIG(*) AS CompletedMaintenanceCount,
    SUM(vm.ServiceCost) AS TotalServiceCost
FROM dbo.VehicleMaintenance AS vm
JOIN dbo.Vehicle AS v
    ON v.VehicleID = vm.VehicleID
JOIN dbo.VehicleCategory AS c
    ON c.VehicleCategoryID = v.VehicleCategoryID
CROSS APPLY
(
    VALUES (DATEFROMPARTS(YEAR(vm.ActualEndAt), MONTH(vm.ActualEndAt), 1))
) AS m (ExpenseMonth)
WHERE vm.ActualEndAt IS NOT NULL
GROUP BY GROUPING SETS
(
    (m.ExpenseMonth, c.VehicleCategoryID, c.CategoryName),
    (m.ExpenseMonth),
    ()
)
HAVING SUM(vm.ServiceCost) > 0;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- V4: Indexed summary of invoice amounts by vehicle.
CREATE OR ALTER VIEW dbo.vw_InvoicedRevenueByVehicle
WITH SCHEMABINDING
AS
SELECT
    res.VehicleID,
    COUNT_BIG(*) AS InvoiceCount,
    SUM(i.FinalTotal) AS TotalInvoicedAmount
FROM dbo.Invoice AS i
JOIN dbo.Rental AS r
    ON r.RentalID = i.RentalID
JOIN dbo.Reservation AS res
    ON res.ReservationID = r.ReservationID
GROUP BY res.VehicleID;
GO

-- V5: Invoices containing every required billing unit.
CREATE OR ALTER VIEW dbo.vw_InvoicesWithAllBillingUnits
AS
SELECT
    i.InvoiceNumber,
    i.RentalID,
    r.ReservationID,
    i.IssuedAt,
    i.FinalTotal
FROM dbo.Invoice AS i
JOIN dbo.Rental AS r
    ON r.RentalID = i.RentalID
WHERE NOT EXISTS
(
    SELECT 1
    FROM (VALUES (N'DAY'), (N'ITEM'), (N'FIXED')) AS units (BillingUnit)
    WHERE NOT EXISTS
    (
        SELECT 1
        FROM dbo.InvoiceLine AS il
        WHERE il.InvoiceNumber = i.InvoiceNumber
          AND il.BillingUnit = units.BillingUnit
    )
);
GO

-- V6: Fleet schedule with only the fields needed by fleet staff.
CREATE OR ALTER VIEW dbo.vw_FleetVehicleSchedule
AS
SELECT
    v.VehicleID,
    v.RegistrationPlate,
    v.Make,
    v.Model,
    c.CategoryName,
    v.OperationalStatus,
    res.ReservationID,
    res.ReservationStatus,
    res.PlannedPickupAt,
    res.PlannedReturnAt,
    r.ActualPickupAt,
    r.ActualReturnAt
FROM dbo.Reservation AS res
JOIN dbo.Vehicle AS v
    ON v.VehicleID = res.VehicleID
JOIN dbo.VehicleCategory AS c
    ON c.VehicleCategoryID = v.VehicleCategoryID
LEFT JOIN dbo.Rental AS r
    ON r.ReservationID = res.ReservationID
WHERE res.ReservationStatus IN (N'CONFIRMED', N'CONVERTED');
GO

-- V7: Employee reporting hierarchy with level and path.
CREATE OR ALTER VIEW dbo.vw_EmployeeHierarchy
AS
WITH EmployeeHierarchy AS
(
    SELECT
        e.EmployeeID,
        e.SupervisorID,
        e.FirstName,
        e.LastName,
        0 AS HierarchyLevel,
        CAST('/' + CONVERT(VARCHAR(11), e.EmployeeID) + '/'
             AS VARCHAR(MAX)) AS HierarchyPath
    FROM dbo.Employee AS e
    WHERE e.SupervisorID IS NULL

    UNION ALL

    SELECT
        e.EmployeeID,
        e.SupervisorID,
        e.FirstName,
        e.LastName,
        h.HierarchyLevel + 1,
        CAST(h.HierarchyPath + CONVERT(VARCHAR(11), e.EmployeeID) + '/'
             AS VARCHAR(MAX))
    FROM dbo.Employee AS e
    JOIN EmployeeHierarchy AS h
        ON h.EmployeeID = e.SupervisorID
)
SELECT
    h.EmployeeID,
    CONCAT(h.FirstName, N' ', h.LastName) AS EmployeeName,
    h.SupervisorID,
    CASE
        WHEN s.EmployeeID IS NOT NULL
        THEN CONCAT(s.FirstName, N' ', s.LastName)
    END AS SupervisorName,
    h.HierarchyLevel,
    h.HierarchyPath
FROM EmployeeHierarchy AS h
LEFT JOIN dbo.Employee AS s
    ON s.EmployeeID = h.SupervisorID;
GO

-- V8: Reservation statuses by planned pickup month and vehicle category.
CREATE OR ALTER VIEW dbo.vw_MonthlyReservationStatus
AS
SELECT
    m.PickupMonth,
    c.VehicleCategoryID,
    c.CategoryName,
    SUM(CASE WHEN res.ReservationStatus = N'CONFIRMED' THEN 1 ELSE 0 END)
        AS ConfirmedCount,
    SUM(CASE WHEN res.ReservationStatus = N'CONVERTED' THEN 1 ELSE 0 END)
        AS ConvertedCount,
    SUM(CASE WHEN res.ReservationStatus = N'CANCELLED' THEN 1 ELSE 0 END)
        AS CancelledCount,
    COUNT_BIG(*) AS TotalReservations
FROM dbo.Reservation AS res
JOIN dbo.PricingPlan AS pp
    ON pp.PricingPlanID = res.PricingPlanID
JOIN dbo.VehicleCategory AS c
    ON c.VehicleCategoryID = pp.VehicleCategoryID
CROSS APPLY
(
    VALUES (DATEFROMPARTS(YEAR(res.PlannedPickupAt), MONTH(res.PlannedPickupAt), 1))
) AS m (PickupMonth)
GROUP BY m.PickupMonth, c.VehicleCategoryID, c.CategoryName;
GO
