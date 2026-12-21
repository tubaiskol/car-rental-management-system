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
ORDER BY PickupMonth DESC, CategoryName;";

        internal static DataSet ReadReports()
        {
            using (var connection = DBConnection.CreateConnection())
            using (var adapter = new SqlDataAdapter(ReportQuery, connection))
            {
                adapter.TableMappings.Add("Table", "Revenue");
                adapter.TableMappings.Add("Table1", "Maintenance");
                adapter.TableMappings.Add("Table2", "Hierarchy");
                adapter.TableMappings.Add("Table3", "Reservations");

                var reports = new DataSet();
                adapter.Fill(reports);
                return reports;
            }
        }
    }
}
