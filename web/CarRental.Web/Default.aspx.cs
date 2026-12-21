using System;
using System.Data;
using System.Data.SqlClient;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class _Default : Page
    {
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
            AdminPanel.Visible = isAdmin;
            RentalPanel.Visible = authenticated && User.IsInRole("RENTAL_AGENT");
            FleetPanel.Visible = authenticated && User.IsInRole("FLEET_STAFF");
            BillingPanel.Visible = authenticated && User.IsInRole("BILLING_STAFF");
            MissingRoleMessage.Visible = authenticated && !AdminPanel.Visible && !RentalPanel.Visible &&
                !FleetPanel.Visible && !BillingPanel.Visible;
            if (isAdmin)
            {
                Response.Cache.SetNoStore();
                LoadAdminReports();
            }

            base.OnPreRender(e);
        }

        private void LoadAdminReports()
        {
            try
            {
                using (var reports = DashboardReportRepository.ReadReports())
                {
                    BindReport(MonthlyRevenueGrid, reports.Tables["Revenue"]);
                    BindReport(MaintenanceSummaryGrid, reports.Tables["Maintenance"]);
                    BindReport(EmployeeHierarchyGrid, reports.Tables["Hierarchy"]);
                    BindReport(ReservationStatusGrid, reports.Tables["Reservations"]);
                }

                AdminReports.Visible = true;
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not load the administration dashboard reports. {0}", exception);
                AdminReportError.Visible = true;
            }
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