using System;
using System.Data.SqlClient;
using System.Globalization;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class AuditLog : Page
    {
        private bool CanViewAuditLog => Request.IsAuthenticated && User.IsInRole("BRANCH_ADMINISTRATOR");

        protected void Page_Load(object sender, EventArgs e)
        {
            Response.Cache.SetNoStore();
            AuditPanel.Visible = CanViewAuditLog;

            if (!Request.IsAuthenticated)
            {
                Response.Redirect(ResolveUrl("~/Login.aspx"), false);
                Context.ApplicationInstance.CompleteRequest();
                return;
            }

            if (!CanViewAuditLog)
            {
                Response.StatusCode = 403;
                Response.TrySkipIisCustomErrors = true;
                AccessDenied.Visible = true;
                return;
            }

            if (!IsPostBack)
            {
                LoadEntries();
            }
        }

        protected void ApplyFiltersButton_Click(object sender, EventArgs e)
        {
            LoadEntries();
        }

        protected static string FormatTimestamp(object value)
        {
            return value is DateTime dt ? dt.ToString("dd MMM yyyy, HH:mm:ss", CultureInfo.InvariantCulture) : string.Empty;
        }

        private void LoadEntries()
        {
            if (!CanViewAuditLog)
            {
                return;
            }

            AuditResults.Visible = false;
            AuditError.Visible = false;

            if (!TryReadDate(FromDateInput.Text, out var fromDate) ||
                !TryReadDate(ThroughDateInput.Text, out var throughDate) || fromDate > throughDate)
            {
                ShowError("Enter valid dates with the from date on or before the through date.");
                return;
            }

            // The timestamp comparison includes the whole through date, including fractional seconds.
            var untilDate = throughDate < DateTime.MaxValue.Date ? throughDate.Value.AddDays(1) : (DateTime?)null;

            try
            {
                if (!IsPostBack)
                {
                    using (var tableNames = AuditLogRepository.ReadTableNames())
                    {
                        TableInput.DataSource = tableNames;
                        TableInput.DataBind();
                    }
                }

                var tableName = TableInput.SelectedValue.Length == 0 ? null : TableInput.SelectedValue;
                var actionType = ActionInput.SelectedValue.Length == 0 ? null : ActionInput.SelectedValue;
                using (var entries = AuditLogRepository.ReadEntries(tableName, actionType, fromDate, untilDate))
                {
                    AuditGrid.DataSource = entries;
                    AuditGrid.DataBind();
                    if (AuditGrid.HeaderRow != null)
                    {
                        AuditGrid.HeaderRow.TableSection = TableRowSection.TableHeader;
                    }

                    ResultsSummary.Text = entries.Rows.Count == 0
                        ? "No audit entries match the selected filters."
                        : string.Format(CultureInfo.CurrentCulture, "Audit entries: {0:N0}", entries.Rows.Count);
                }

                AuditResults.Visible = true;
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not load the audit log. {0}", exception);
                ShowError("The audit log could not be loaded. Please try again.");
            }
        }

        protected static string AuditActionClass(object action)
        {
            switch (action as string)
            {
                case "UPDATE":
                    return "audit-update";
                case "DELETE":
                    return "audit-delete";
                default:
                    return string.Empty;
            }
        }

        private static bool TryReadDate(string value, out DateTime? date)
        {
            date = null;
            if (string.IsNullOrWhiteSpace(value))
            {
                return true;
            }

            if (DateTime.TryParseExact(value, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var parsed))
            {
                date = parsed;
                return true;
            }

            return false;
        }

        private void ShowError(string message)
        {
            AuditError.Text = message;
            AuditError.Visible = true;
        }
    }
}
