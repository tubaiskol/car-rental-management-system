using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;
using System.Linq;
using System.Web.UI;
using System.Web.UI.WebControls;
using Newtonsoft.Json;

namespace CarRental.Web
{
    public partial class _Default : Page
    {
        protected string DashboardChartJson { get; private set; }
        protected string RentalChartJson { get; private set; }
        protected string FleetChartJson { get; private set; }
        protected string BillingChartJson { get; private set; }

        protected void Page_Load(object sender, EventArgs e)
        {
            if (!Request.IsAuthenticated)
            {
                Response.Redirect(ResolveUrl("~/Login.aspx"), false);
                Context.ApplicationInstance.CompleteRequest();
            }
        }

        protected override void OnPreRender(EventArgs e)
        {
            bool authenticated = Request.IsAuthenticated;
            bool isAdmin = authenticated && User.IsInRole("BRANCH_ADMINISTRATOR");
            bool isRental = authenticated && User.IsInRole("RENTAL_AGENT");
            bool isFleet = authenticated && User.IsInRole("FLEET_STAFF");
            bool isBilling = authenticated && User.IsInRole("BILLING_STAFF");
            AdminPanel.Visible = isAdmin;
            RentalPanel.Visible = isRental;
            FleetPanel.Visible = isFleet;
            BillingPanel.Visible = isBilling;
            MissingRoleMessage.Visible = authenticated && !AdminPanel.Visible && !RentalPanel.Visible &&
                !FleetPanel.Visible && !BillingPanel.Visible;
            if (isAdmin)
            {
                Response.Cache.SetNoStore();
                LoadAdminReports();
            }

            if (isRental)
            {
                Response.Cache.SetNoStore();
                LoadRentalReports();
            }

            if (isFleet)
            {
                Response.Cache.SetNoStore();
                LoadFleetReports();
            }

            if (isBilling)
            {
                Response.Cache.SetNoStore();
                LoadBillingReports();
            }

            base.OnPreRender(e);
        }

        private void LoadAdminReports()
        {
            try
            {
                using (var reports = DashboardReportRepository.ReadReports())
                {
                    var revenue = reports.Tables["Revenue"];
                    var maintenance = reports.Tables["Maintenance"];
                    var hierarchy = reports.Tables["Hierarchy"];
                    var reservations = reports.Tables["Reservations"];
                    var vehicleRevenue = reports.Tables["VehicleRevenue"];

                    BindReport(MonthlyRevenueGrid, revenue);
                    BindReport(MaintenanceSummaryGrid, maintenance);
                    BindReport(EmployeeHierarchyGrid, hierarchy);
                    BindReport(ReservationStatusGrid, reservations);
                    BindReport(TopVehicleRevenueGrid, vehicleRevenue);

                    decimal topTotal = vehicleRevenue.AsEnumerable().Sum(r => r.Field<decimal>("TotalInvoicedAmount"));
                    TopVehicleRevenueKpi.Text = "\u20BA" + topTotal.ToString("N2", CultureInfo.GetCultureInfo("en-US"));

                    DashboardChartJson = BuildChartPayload(revenue, maintenance, hierarchy, reservations);
                }

                AdminReports.Visible = true;
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not load the administration dashboard reports. {0}", exception);
                AdminReportError.Visible = true;
            }
        }

        private void LoadRentalReports()
        {
            try
            {
                using (var reports = DashboardReportRepository.ReadRentalReports(DateTime.Now))
                {
                    var pipeline = reports.Tables["Pipeline"];
                    var categories = reports.Tables["Categories"];
                    var monthly = reports.Tables["Monthly"];
                    var licenses = reports.Tables["Licenses"];

                    BindReport(RentalPipelineGrid, pipeline);
                    BindReport(RentalCategoryGrid, categories);
                    BindReport(RentalMonthlyGrid, monthly);
                    BindReport(RentalLicenseGrid, licenses);

                    RentalChartJson = BuildRentalChartPayload(pipeline, categories, monthly, licenses);
                }

                RentalReports.Visible = true;
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not load the rental desk dashboard reports. {0}", exception);
                RentalReportError.Visible = true;
            }
        }

        private string BuildRentalChartPayload(DataTable pipeline, DataTable categories, DataTable monthly, DataTable licenses)
        {
            var invariant = CultureInfo.InvariantCulture;
            var displayCulture = CultureInfo.GetCultureInfo("en-US");

            long awaitingPickup = 0;
            long overduePickups = 0;
            long openRentals = 0;
            long returned = 0;
            long cancelled = 0;
            foreach (DataRow row in pipeline.Rows)
            {
                var code = (row.Field<string>("StageCode") ?? string.Empty).Trim().ToUpperInvariant();
                long count = Convert.ToInt64(row["RecordCount"], invariant);
                overduePickups += Convert.ToInt64(row["OverdueCount"], invariant);
                switch (code)
                {
                    case "AWAITING_PICKUP": awaitingPickup += count; break;
                    case "OPEN_RENTAL": openRentals += count; break;
                    case "RETURNED": returned += count; break;
                    case "CANCELLED": cancelled += count; break;
                }
            }

            long totalPipeline = awaitingPickup + openRentals + returned + cancelled;

            long validLicenses = 0;
            long expiredLicenses = 0;
            long missingLicenses = 0;
            foreach (DataRow row in licenses.Rows)
            {
                var code = (row.Field<string>("StatusCode") ?? string.Empty).Trim().ToUpperInvariant();
                long count = Convert.ToInt64(row["CustomerCount"], invariant);
                switch (code)
                {
                    case "VALID": validLicenses += count; break;
                    case "EXPIRED": expiredLicenses += count; break;
                    default: missingLicenses += count; break;
                }
            }

            long totalCustomers = validLicenses + expiredLicenses + missingLicenses;
            int validPct = totalCustomers == 0 ? 0 : (int)Math.Round(validLicenses * 100.0 / totalCustomers);

            RentalPendingPickupsKpi.Text = awaitingPickup.ToString("N0", displayCulture);
            RentalOverduePickupsKpi.Text = overduePickups.ToString("N0", displayCulture);
            RentalOpenRentalsKpi.Text = openRentals.ToString("N0", displayCulture);
            RentalValidLicensesKpi.Text = validLicenses.ToString("N0", displayCulture);
            RentalValidLicensesSub.Text = string.Format(displayCulture, "{0}% of {1:N0} customers \u2192", validPct, totalCustomers);

            var categoryItems = categories.AsEnumerable()
                .Select(r => new
                {
                    name = r.Field<string>("CategoryName"),
                    confirmed = Convert.ToInt64(r["ConfirmedCount"], invariant),
                    converted = Convert.ToInt64(r["ConvertedCount"], invariant),
                    total = Convert.ToInt64(r["TotalBookings"], invariant)
                })
                .OrderByDescending(c => c.total)
                .ToList();
            long totalCategoryBookings = categoryItems.Sum(c => c.total);
            var topCategories = categoryItems.Take(8).ToList();

            var monthItems = monthly.AsEnumerable()
                .Where(r => !r.IsNull("ActivityMonth"))
                .OrderBy(r => r.Field<DateTime>("ActivityMonth"))
                .Select(r =>
                {
                    var m = r.Field<DateTime>("ActivityMonth");
                    return new
                    {
                        month = m.ToString("MMM yyyy", invariant),
                        shortLabel = m.ToString("MMM yy", invariant),
                        total = Convert.ToInt64(r["TotalCount"], invariant),
                        awaiting = Convert.ToInt64(r["AwaitingPickupCount"], invariant),
                        open = Convert.ToInt64(r["OpenRentalCount"], invariant),
                        returned = Convert.ToInt64(r["ReturnedCount"], invariant),
                        cancelled = Convert.ToInt64(r["CancelledCount"], invariant)
                    };
                })
                .ToList();
            if (monthItems.Count > 12)
            {
                monthItems = monthItems.Skip(monthItems.Count - 12).ToList();
            }

            long totalMonthlyBookings = monthItems.Sum(m => m.total);

            var payload = new
            {
                culture = CultureInfo.CurrentCulture.Name,
                pipeline = new
                {
                    total = totalPipeline,
                    awaitingPickup,
                    openRentals,
                    returned,
                    cancelled
                },
                categories = new
                {
                    total = totalCategoryBookings,
                    count = categoryItems.Count,
                    items = topCategories
                },
                monthly = new
                {
                    total = totalMonthlyBookings,
                    months = monthItems
                },
                licenses = new
                {
                    total = totalCustomers,
                    valid = validLicenses,
                    expired = expiredLicenses,
                    missing = missingLicenses
                }
            };

            return JsonConvert.SerializeObject(payload).Replace("</", "<\\/");
        }

        private void LoadFleetReports()
        {
            try
            {
                using (var reports = DashboardReportRepository.ReadFleetReports())
                {
                    var statuses = reports.Tables["FleetStatus"];
                    var maintenance = reports.Tables["FleetMaintenance"];
                    var rentalHistory = reports.Tables["RentalHistory"];

                    BindReport(FleetStatusGrid, statuses);
                    BindReport(FleetMaintenanceGrid, maintenance);
                    BindReport(FleetRentalHistoryGrid, rentalHistory);

                    FleetChartJson = BuildFleetChartPayload(statuses, maintenance);
                }

                FleetReports.Visible = true;
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not load the fleet dashboard reports. {0}", exception);
                FleetReportError.Visible = true;
            }
        }

        private static string BuildFleetChartPayload(DataTable statuses, DataTable maintenance)
        {
            var invariant = CultureInfo.InvariantCulture;
            long activeCount = 0;
            long outOfServiceCount = 0;
            long retiredCount = 0;
            foreach (DataRow row in statuses.Rows)
            {
                var code = (row.Field<string>("OperationalStatus") ?? string.Empty).Trim().ToUpperInvariant();
                long count = Convert.ToInt64(row["VehicleCount"], invariant);
                switch (code)
                {
                    case "ACTIVE":
                        activeCount += count;
                        break;
                    case "OUT_OF_SERVICE":
                        outOfServiceCount += count;
                        break;
                    case "RETIRED":
                        retiredCount += count;
                        break;
                }
            }

            long totalVehicles = activeCount + outOfServiceCount + retiredCount;

            var maintRows = maintenance.AsEnumerable().ToList();
            var grandTotalRow = maintRows.FirstOrDefault(r => string.Equals(r.Field<string>("SummaryLabel"), "Grand total", StringComparison.OrdinalIgnoreCase));
            var maintMonthRows = maintRows
                .Where(r => string.Equals(r.Field<string>("SummaryLabel"), "Month subtotal", StringComparison.OrdinalIgnoreCase) && !r.IsNull("ExpenseMonth"))
                .OrderBy(r => r.Field<DateTime>("ExpenseMonth"))
                .Select(r =>
                {
                    var month = r.Field<DateTime>("ExpenseMonth");
                    return new
                    {
                        month = month.ToString("MMM yyyy", invariant),
                        shortLabel = month.ToString("MMM yy", invariant),
                        cost = r.Field<decimal>("TotalServiceCost"),
                        visits = Convert.ToInt64(r["CompletedMaintenanceCount"], invariant)
                    };
                })
                .ToList();
            if (maintMonthRows.Count > 12)
            {
                maintMonthRows = maintMonthRows.Skip(maintMonthRows.Count - 12).ToList();
            }

            decimal totalMaintCost = grandTotalRow != null
                ? grandTotalRow.Field<decimal>("TotalServiceCost")
                : maintMonthRows.Sum(m => m.cost);
            long totalMaintVisits = grandTotalRow != null
                ? Convert.ToInt64(grandTotalRow["CompletedMaintenanceCount"], invariant)
                : maintMonthRows.Sum(m => m.visits);

            var payload = new
            {
                culture = CultureInfo.CurrentCulture.Name,
                fleetStatus = new
                {
                    total = totalVehicles,
                    active = activeCount,
                    outOfService = outOfServiceCount,
                    retired = retiredCount
                },
                maintenance = new
                {
                    total = totalMaintCost,
                    visits = totalMaintVisits,
                    months = maintMonthRows
                }
            };

            return JsonConvert.SerializeObject(payload).Replace("</", "<\\/");
        }

        private void LoadBillingReports()
        {
            try
            {
                using (var reports = DashboardReportRepository.ReadBillingReports())
                {
                    var statuses = reports.Tables["BillingStatus"];
                    var monthly = reports.Tables["BillingMonthly"];
                    var fullUnits = reports.Tables["FullUnitInvoices"];

                    BindReport(BillingStatusGrid, statuses);
                    BindReport(BillingMonthlyGrid, monthly);
                    BindReport(BillingFullUnitGrid, fullUnits);
                    BillingFullUnitCount.Text = fullUnits.Rows.Count.ToString("N0", CultureInfo.GetCultureInfo("en-US"));

                    BillingChartJson = BuildBillingChartPayload(statuses, monthly);
                }

                BillingReports.Visible = true;
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not load the billing dashboard reports. {0}", exception);
                BillingReportError.Visible = true;
            }
        }

        private static string BuildBillingChartPayload(DataTable statuses, DataTable monthly)
        {
            var invariant = CultureInfo.InvariantCulture;
            long paidCount = 0;
            long unpaidCount = 0;
            long pendingCount = 0;
            decimal outstandingAmount = 0m;
            foreach (DataRow row in statuses.Rows)
            {
                var code = (row.Field<string>("StatusCode") ?? string.Empty).Trim().ToUpperInvariant();
                long count = Convert.ToInt64(row["RentalCount"], invariant);
                switch (code)
                {
                    case "PAID":
                        paidCount += count;
                        break;
                    case "UNPAID":
                        unpaidCount += count;
                        outstandingAmount += row.Field<decimal>("InvoicedAmount");
                        break;
                    case "PENDING":
                        pendingCount += count;
                        break;
                }
            }

            long totalTracked = paidCount + unpaidCount + pendingCount;

            var monthRows = monthly.AsEnumerable()
                .Where(r => !r.IsNull("BillingMonth"))
                .OrderBy(r => r.Field<DateTime>("BillingMonth"))
                .Select(r =>
                {
                    var month = r.Field<DateTime>("BillingMonth");
                    return new
                    {
                        month = month.ToString("MMM yyyy", invariant),
                        shortLabel = month.ToString("MMM yy", invariant),
                        invoices = Convert.ToInt64(r["InvoiceCount"], invariant),
                        paid = Convert.ToInt64(r["PaidCount"], invariant),
                        unpaid = Convert.ToInt64(r["UnpaidCount"], invariant),
                        invoiced = r.Field<decimal>("InvoicedTotal"),
                        collected = r.Field<decimal>("CollectedTotal")
                    };
                })
                .ToList();

            decimal totalCollected = monthRows.Sum(m => m.collected);
            long totalPaidInvoices = monthRows.Sum(m => m.paid);
            if (monthRows.Count > 12)
            {
                monthRows = monthRows.Skip(monthRows.Count - 12).ToList();
            }

            var payload = new
            {
                culture = CultureInfo.CurrentCulture.Name,
                status = new
                {
                    total = totalTracked,
                    paid = paidCount,
                    unpaid = unpaidCount,
                    pending = pendingCount,
                    outstanding = outstandingAmount
                },
                monthly = new
                {
                    collected = totalCollected,
                    paidInvoices = totalPaidInvoices,
                    months = monthRows
                }
            };

            return JsonConvert.SerializeObject(payload).Replace("</", "<\\/");
        }

        private string BuildChartPayload(DataTable revenue, DataTable maintenance, DataTable hierarchy, DataTable reservations)
        {
            var invariant = CultureInfo.InvariantCulture;

            var revenueRows = revenue.AsEnumerable().ToList();
            decimal totalRevenue = revenueRows.Sum(r => r.Field<decimal>("RevenueAmount"));
            long totalPayments = revenueRows.Sum(r => Convert.ToInt64(r["PaymentCount"], invariant));
            var revenueMonths = revenueRows
                .GroupBy(r => r.Field<DateTime>("RevenueMonth"))
                .OrderBy(g => g.Key)
                .Select(g =>
                {
                    var topRow = g.OrderBy(r => Convert.ToInt64(r["MonthlyRevenueRank"], invariant)).First();
                    return new
                    {
                        month = g.Key.ToString("MMM yyyy", invariant),
                        shortLabel = g.Key.ToString("MMM yy", invariant),
                        amount = g.Sum(r => r.Field<decimal>("RevenueAmount")),
                        payments = g.Sum(r => Convert.ToInt64(r["PaymentCount"], invariant)),
                        topCategory = topRow.Field<string>("CategoryName")
                    };
                })
                .ToList();
            if (revenueMonths.Count > 12)
            {
                revenueMonths = revenueMonths.Skip(revenueMonths.Count - 12).ToList();
            }

            var maintRows = maintenance.AsEnumerable().ToList();
            var grandTotalRow = maintRows.FirstOrDefault(r => string.Equals(r.Field<string>("SummaryLabel"), "Grand total", StringComparison.OrdinalIgnoreCase));
            var maintMonthRows = maintRows
                .Where(r => string.Equals(r.Field<string>("SummaryLabel"), "Month subtotal", StringComparison.OrdinalIgnoreCase) && !r.IsNull("ExpenseMonth"))
                .OrderBy(r => r.Field<DateTime>("ExpenseMonth"))
                .Select(r =>
                {
                    var month = r.Field<DateTime>("ExpenseMonth");
                    return new
                    {
                        month = month.ToString("MMM yyyy", invariant),
                        shortLabel = month.ToString("MMM yy", invariant),
                        cost = r.Field<decimal>("TotalServiceCost"),
                        visits = Convert.ToInt64(r["CompletedMaintenanceCount"], invariant)
                    };
                })
                .ToList();
            if (maintMonthRows.Count > 12)
            {
                maintMonthRows = maintMonthRows.Skip(maintMonthRows.Count - 12).ToList();
            }

            decimal totalMaintCost = grandTotalRow != null
                ? grandTotalRow.Field<decimal>("TotalServiceCost")
                : maintMonthRows.Sum(m => m.cost);
            long totalMaintVisits = grandTotalRow != null
                ? Convert.ToInt64(grandTotalRow["CompletedMaintenanceCount"], invariant)
                : maintMonthRows.Sum(m => m.visits);

            var hierarchyNodes = hierarchy.AsEnumerable()
                .Select(r =>
                {
                    int employeeId = r.Field<int>("EmployeeID");
                    string path = r.Field<string>("HierarchyPath");
                    int level = r.Field<int>("HierarchyLevel");
                    var roleMeta = ResolveHierarchyRole(path, level);
                    return new
                    {
                        id = employeeId,
                        name = r.Field<string>("EmployeeName"),
                        supervisor = r.IsNull("SupervisorName") ? null : r.Field<string>("SupervisorName"),
                        level,
                        path,
                        role = roleMeta.Role,
                        scope = roleMeta.Scope,
                        avatar = ResolveHierarchyAvatar(employeeId)
                    };
                })
                .ToList();
            int maxLevel = hierarchyNodes.Count == 0 ? 0 : hierarchyNodes.Max(n => n.level) + 1;

            var reservationRows = reservations.AsEnumerable().ToList();
            long confirmed = reservationRows.Sum(r => Convert.ToInt64(r["ConfirmedCount"], invariant));
            long converted = reservationRows.Sum(r => Convert.ToInt64(r["ConvertedCount"], invariant));
            long cancelled = reservationRows.Sum(r => Convert.ToInt64(r["CancelledCount"], invariant));
            long totalReservations = reservationRows.Sum(r => Convert.ToInt64(r["TotalReservations"], invariant));

            var payload = new
            {
                culture = CultureInfo.CurrentCulture.Name,
                revenue = new { total = totalRevenue, payments = totalPayments, months = revenueMonths },
                maintenance = new { total = totalMaintCost, visits = totalMaintVisits, months = maintMonthRows },
                hierarchy = new { total = hierarchyNodes.Count, levels = maxLevel, nodes = hierarchyNodes },
                reservations = new { total = totalReservations, converted, confirmed, cancelled }
            };

            return JsonConvert.SerializeObject(payload).Replace("</", "<\\/");
        }

        private static (string Role, string Scope) ResolveHierarchyRole(string hierarchyPath, int level)
        {
            if (level == 0)
            {
                return ("Branch Administrator", "Admin / Full Access");
            }

            if (!string.IsNullOrEmpty(hierarchyPath))
            {
                var segments = hierarchyPath.Split(new[] { '/' }, StringSplitOptions.RemoveEmptyEntries);
                if (segments.Length >= 2)
                {
                    switch (segments[1])
                    {
                        case "2":
                        case "3":
                            return ("Rental Agent", "Customer & Keys");
                        case "4":
                            return ("Fleet Staff", "Maintenance & Prep");
                        case "5":
                            return ("Billing Staff", "Finance & Payments");
                    }
                }
            }

            return ("Branch Staff", null);
        }

        private string ResolveHierarchyAvatar(int employeeId)
        {
            switch (employeeId)
            {
                case 1:
                    return ResolveUrl("~/Content/Images/branch_administrator_photo.jpeg");
                case 2:
                    return ResolveUrl("~/Content/Images/rental_agent_photo.jpeg");
                case 4:
                    return ResolveUrl("~/Content/Images/fleet_staff_photo.jpeg");
                case 5:
                    return ResolveUrl("~/Content/Images/billing_staff_photo.jpeg");
                default:
                    return null;
            }
        }

        protected static string FormatDateTime(object value)
        {
            return value is DateTime dt ? dt.ToString("dd MMM yyyy, HH:mm", CultureInfo.InvariantCulture) : string.Empty;
        }

        protected static string FormatIdleDuration(object value)
        {
            if (value == null || value == DBNull.Value)
            {
                return "First rental";
            }

            long minutes = Convert.ToInt64(value, CultureInfo.InvariantCulture);
            if (minutes < 0)
            {
                return "\u2014";
            }

            long days = minutes / 1440;
            long hours = (minutes % 1440) / 60;
            long mins = minutes % 60;
            if (days > 0)
            {
                return string.Format(CultureInfo.InvariantCulture, "{0}d {1}h", days, hours);
            }

            if (hours > 0)
            {
                return string.Format(CultureInfo.InvariantCulture, "{0}h {1}m", hours, mins);
            }

            return string.Format(CultureInfo.InvariantCulture, "{0}m", mins);
        }

        private static void BindReport(GridView grid, DataTable results)
        {
            grid.DataSource = results;
            grid.DataBind();

            if (grid.HeaderRow != null)
            {
                grid.HeaderRow.TableSection = TableRowSection.TableHeader;
            }
        }
    }
}