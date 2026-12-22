using System;
using System.Data;
using System.Data.SqlClient;

namespace CarRental.Web
{
    internal static class DashboardReportRepository
    {
        private const string ReportQuery = @"
SELECT RevenueMonth, CategoryName, PaymentCount, RevenueAmount, MonthlyRevenueRank, CumulativeRevenueAmount
FROM dbo.vw_MonthlyRevenueByCategory
ORDER BY RevenueMonth DESC, MonthlyRevenueRank, CategoryName;

SELECT CASE SummaryLevel
           WHEN N'GRAND_TOTAL' THEN N'Grand total'
           WHEN N'MONTH_TOTAL' THEN N'Month subtotal'
           ELSE N'Category'
       END AS SummaryLabel,
       ExpenseMonth, CategoryName, CompletedMaintenanceCount, TotalServiceCost
FROM dbo.vw_MaintenanceExpenseSummary
ORDER BY ExpenseMonth DESC,
         CASE WHEN SummaryLevel = N'CATEGORY_MONTH' THEN 1 ELSE 0 END,
         CategoryName;

SELECT EmployeeID, EmployeeName, SupervisorName, HierarchyLevel, HierarchyPath
FROM dbo.vw_EmployeeHierarchy
ORDER BY HierarchyPath;

SELECT PickupMonth, CategoryName, ConfirmedCount, ConvertedCount, CancelledCount, TotalReservations
FROM dbo.vw_MonthlyReservationStatus
ORDER BY PickupMonth DESC, CategoryName;

SELECT TOP (10)
       r.VehicleID,
       COALESCE(h.RegistrationPlate, CONCAT(N'Vehicle #', r.VehicleID)) AS RegistrationPlate,
       COALESCE(h.CategoryName, N'—') AS CategoryName,
       r.InvoiceCount,
       r.TotalInvoicedAmount
FROM dbo.vw_InvoicedRevenueByVehicle AS r
LEFT JOIN
(
    SELECT DISTINCT VehicleID, RegistrationPlate, CategoryName
    FROM dbo.vw_VehicleRentalHistory
) AS h ON h.VehicleID = r.VehicleID
ORDER BY r.TotalInvoicedAmount DESC, r.InvoiceCount DESC, r.VehicleID;";

        private const string FleetReportQuery = @"
SELECT CASE OperationalStatus
           WHEN N'ACTIVE' THEN N'Active'
           WHEN N'OUT_OF_SERVICE' THEN N'Out of service'
           WHEN N'RETIRED' THEN N'Retired'
           ELSE OperationalStatus
       END AS StatusLabel,
       OperationalStatus,
       COUNT_BIG(*) AS VehicleCount
FROM dbo.vw_FleetVehicleDirectory
GROUP BY OperationalStatus
ORDER BY CASE OperationalStatus
             WHEN N'ACTIVE' THEN 1
             WHEN N'OUT_OF_SERVICE' THEN 2
             WHEN N'RETIRED' THEN 3
             ELSE 4
         END;

SELECT CASE SummaryLevel
           WHEN N'GRAND_TOTAL' THEN N'Grand total'
           WHEN N'MONTH_TOTAL' THEN N'Month subtotal'
           ELSE N'Category'
       END AS SummaryLabel,
       ExpenseMonth, CategoryName, CompletedMaintenanceCount, TotalServiceCost
FROM dbo.vw_MaintenanceExpenseSummary
ORDER BY ExpenseMonth DESC,
         CASE WHEN SummaryLevel = N'CATEGORY_MONTH' THEN 1 ELSE 0 END,
         CategoryName;

SELECT TOP (50)
       RentalID, RegistrationPlate, CategoryName,
       ActualPickupAt, ActualReturnAt, DistanceDrivenKm, IdleMinutes
FROM dbo.vw_VehicleRentalHistory
ORDER BY ActualReturnAt DESC, RentalID DESC;";

        internal static DataSet ReadReports()
        {
            using (var connection = DBConnection.CreateConnection())
            using (var adapter = new SqlDataAdapter(ReportQuery, connection))
            {
                adapter.TableMappings.Add("Table", "Revenue");
                adapter.TableMappings.Add("Table1", "Maintenance");
                adapter.TableMappings.Add("Table2", "Hierarchy");
                adapter.TableMappings.Add("Table3", "Reservations");
                adapter.TableMappings.Add("Table4", "VehicleRevenue");

                var reports = new DataSet();
                adapter.Fill(reports);
                return reports;
            }
        }

        private const string BillingReportQuery = @"
SELECT CASE
           WHEN PaymentID IS NOT NULL THEN N'Paid'
           WHEN InvoiceNumber IS NOT NULL THEN N'Unpaid'
           ELSE N'Pending invoice'
       END AS StatusLabel,
       CASE
           WHEN PaymentID IS NOT NULL THEN N'PAID'
           WHEN InvoiceNumber IS NOT NULL THEN N'UNPAID'
           ELSE N'PENDING'
       END AS StatusCode,
       COUNT_BIG(*) AS RentalCount,
       CONVERT(DECIMAL(23,2), COALESCE(SUM(FinalTotal), 0)) AS InvoicedAmount,
       CONVERT(DECIMAL(23,2), COALESCE(SUM(PaidAmount), 0)) AS CollectedAmount
FROM dbo.vw_BillingWorkflowQueue
GROUP BY CASE
             WHEN PaymentID IS NOT NULL THEN N'Paid'
             WHEN InvoiceNumber IS NOT NULL THEN N'Unpaid'
             ELSE N'Pending invoice'
         END,
         CASE
             WHEN PaymentID IS NOT NULL THEN N'PAID'
             WHEN InvoiceNumber IS NOT NULL THEN N'UNPAID'
             ELSE N'PENDING'
         END
ORDER BY CASE
             WHEN CASE
                      WHEN PaymentID IS NOT NULL THEN N'PAID'
                      WHEN InvoiceNumber IS NOT NULL THEN N'UNPAID'
                      ELSE N'PENDING'
                  END = N'PAID' THEN 1
             WHEN CASE
                      WHEN PaymentID IS NOT NULL THEN N'PAID'
                      WHEN InvoiceNumber IS NOT NULL THEN N'UNPAID'
                      ELSE N'PENDING'
                  END = N'UNPAID' THEN 2
             ELSE 3
         END;

SELECT DATEFROMPARTS(YEAR(IssuedAt), MONTH(IssuedAt), 1) AS BillingMonth,
       COUNT_BIG(*) AS InvoiceCount,
       SUM(CASE WHEN PaymentID IS NOT NULL THEN 1 ELSE 0 END) AS PaidCount,
       SUM(CASE WHEN PaymentID IS NULL THEN 1 ELSE 0 END) AS UnpaidCount,
       CONVERT(DECIMAL(23,2), COALESCE(SUM(FinalTotal), 0)) AS InvoicedTotal,
       CONVERT(DECIMAL(23,2), COALESCE(SUM(PaidAmount), 0)) AS CollectedTotal
FROM dbo.vw_BillingWorkflowQueue
WHERE InvoiceNumber IS NOT NULL AND IssuedAt IS NOT NULL
GROUP BY DATEFROMPARTS(YEAR(IssuedAt), MONTH(IssuedAt), 1)
ORDER BY BillingMonth DESC;

SELECT TOP (50)
       u.InvoiceNumber, u.RentalID, u.ReservationID,
       COALESCE(b.RegistrationPlate, N'—') AS RegistrationPlate,
       u.IssuedAt, u.FinalTotal,
       CASE WHEN b.PaymentID IS NOT NULL THEN N'Paid' ELSE N'Unpaid' END AS PaymentStatus
FROM dbo.vw_InvoicesWithAllBillingUnits AS u
LEFT JOIN dbo.vw_BillingWorkflowQueue AS b ON b.RentalID = u.RentalID
ORDER BY u.IssuedAt DESC, u.InvoiceNumber DESC;";

        internal static DataSet ReadFleetReports()
        {
            using (var connection = DBConnection.CreateConnection())
            using (var adapter = new SqlDataAdapter(FleetReportQuery, connection))
            {
                adapter.TableMappings.Add("Table", "FleetStatus");
                adapter.TableMappings.Add("Table1", "FleetMaintenance");
                adapter.TableMappings.Add("Table2", "RentalHistory");

                var reports = new DataSet();
                adapter.Fill(reports);
                return reports;
            }
        }

        private const string RentalReportQuery = @"
SELECT CASE
           WHEN ReservationStatus = N'CANCELLED' THEN N'Cancelled'
           WHEN RentalID IS NULL THEN N'Awaiting pickup'
           WHEN ActualReturnAt IS NULL THEN N'Open rental'
           ELSE N'Returned'
       END AS StageLabel,
       CASE
           WHEN ReservationStatus = N'CANCELLED' THEN N'CANCELLED'
           WHEN RentalID IS NULL THEN N'AWAITING_PICKUP'
           WHEN ActualReturnAt IS NULL THEN N'OPEN_RENTAL'
           ELSE N'RETURNED'
       END AS StageCode,
       COUNT_BIG(*) AS RecordCount,
       SUM(CASE WHEN ReservationStatus = N'CONFIRMED' AND RentalID IS NULL AND PlannedPickupAt < @Now THEN 1 ELSE 0 END) AS OverdueCount,
       CONVERT(DECIMAL(23,2), COALESCE(SUM(EstimatedTotal), 0)) AS EstimatedValue
FROM dbo.vw_RentalWorkflowQueue
GROUP BY CASE
             WHEN ReservationStatus = N'CANCELLED' THEN N'Cancelled'
             WHEN RentalID IS NULL THEN N'Awaiting pickup'
             WHEN ActualReturnAt IS NULL THEN N'Open rental'
             ELSE N'Returned'
         END,
         CASE
             WHEN ReservationStatus = N'CANCELLED' THEN N'CANCELLED'
             WHEN RentalID IS NULL THEN N'AWAITING_PICKUP'
             WHEN ActualReturnAt IS NULL THEN N'OPEN_RENTAL'
             ELSE N'RETURNED'
         END
ORDER BY RecordCount DESC;

SELECT CategoryName,
       SUM(CASE WHEN ReservationStatus = N'CONFIRMED' THEN 1 ELSE 0 END) AS ConfirmedCount,
       SUM(CASE WHEN ReservationStatus = N'CONVERTED' THEN 1 ELSE 0 END) AS ConvertedCount,
       COUNT_BIG(*) AS TotalBookings
FROM dbo.vw_FleetVehicleSchedule
GROUP BY CategoryName
ORDER BY TotalBookings DESC, CategoryName;

SELECT DATEFROMPARTS(YEAR(PlannedPickupAt), MONTH(PlannedPickupAt), 1) AS ActivityMonth,
       COUNT_BIG(*) AS TotalCount,
       SUM(CASE WHEN ReservationStatus = N'CONFIRMED' AND RentalID IS NULL THEN 1 ELSE 0 END) AS AwaitingPickupCount,
       SUM(CASE WHEN RentalID IS NOT NULL AND ActualReturnAt IS NULL THEN 1 ELSE 0 END) AS OpenRentalCount,
       SUM(CASE WHEN ActualReturnAt IS NOT NULL THEN 1 ELSE 0 END) AS ReturnedCount,
       SUM(CASE WHEN ReservationStatus = N'CANCELLED' THEN 1 ELSE 0 END) AS CancelledCount
FROM dbo.vw_RentalWorkflowQueue
GROUP BY DATEFROMPARTS(YEAR(PlannedPickupAt), MONTH(PlannedPickupAt), 1)
ORDER BY ActivityMonth DESC;

SELECT CASE
           WHEN LicenseNumber IS NULL OR IssueDate IS NULL OR ExpiryDate IS NULL THEN N'Missing'
           WHEN ExpiryDate < @Today THEN N'Expired'
           WHEN IssueDate > @Today THEN N'Not yet valid'
           ELSE N'Valid'
       END AS LicenseStatus,
       CASE
           WHEN LicenseNumber IS NULL OR IssueDate IS NULL OR ExpiryDate IS NULL THEN N'MISSING'
           WHEN ExpiryDate < @Today THEN N'EXPIRED'
           WHEN IssueDate > @Today THEN N'NOT_YET_VALID'
           ELSE N'VALID'
       END AS StatusCode,
       COUNT_BIG(*) AS CustomerCount
FROM dbo.vw_CustomerDirectory
GROUP BY CASE
             WHEN LicenseNumber IS NULL OR IssueDate IS NULL OR ExpiryDate IS NULL THEN N'Missing'
             WHEN ExpiryDate < @Today THEN N'Expired'
             WHEN IssueDate > @Today THEN N'Not yet valid'
             ELSE N'Valid'
         END,
         CASE
             WHEN LicenseNumber IS NULL OR IssueDate IS NULL OR ExpiryDate IS NULL THEN N'MISSING'
             WHEN ExpiryDate < @Today THEN N'EXPIRED'
             WHEN IssueDate > @Today THEN N'NOT_YET_VALID'
             ELSE N'VALID'
         END
ORDER BY CustomerCount DESC;";

        internal static DataSet ReadBillingReports()
        {
            using (var connection = DBConnection.CreateConnection())
            using (var adapter = new SqlDataAdapter(BillingReportQuery, connection))
            {
                adapter.TableMappings.Add("Table", "BillingStatus");
                adapter.TableMappings.Add("Table1", "BillingMonthly");
                adapter.TableMappings.Add("Table2", "FullUnitInvoices");

                var reports = new DataSet();
                adapter.Fill(reports);
                return reports;
            }
        }

        internal static DataSet ReadRentalReports(DateTime now)
        {
            using (var connection = DBConnection.CreateConnection())
            using (var command = new SqlCommand(RentalReportQuery, connection))
            using (var adapter = new SqlDataAdapter(command))
            {
                command.Parameters.Add("@Now", SqlDbType.DateTime2).Value = now;
                command.Parameters.Add("@Today", SqlDbType.Date).Value = now.Date;
                adapter.TableMappings.Add("Table", "Pipeline");
                adapter.TableMappings.Add("Table1", "Categories");
                adapter.TableMappings.Add("Table2", "Monthly");
                adapter.TableMappings.Add("Table3", "Licenses");

                var reports = new DataSet();
                adapter.Fill(reports);
                return reports;
            }
        }
    }
}
