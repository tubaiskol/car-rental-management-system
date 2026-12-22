using System;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;
using System.Web;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class VehicleMaintenance : Page
    {
        private const string ViewStateSessionKey = "VehicleMaintenance.ViewStateKey";
        private const string StatusSessionKey = "VehicleMaintenance.Status";

        private static readonly string[] DateTimeFormats =
            { "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd'T'HH:mm:ss" };

        private int? _maintenanceId;
        private MaintenanceDetails _existingVisit;
        private int _pageNumber = 1;
        private int _pageSize = 25;
        private string _statusFilter = "all";
        private string _searchQuery = string.Empty;

        private bool CanManageFleet => Request.IsAuthenticated && User.IsInRole("FLEET_STAFF");

        protected override void OnInit(EventArgs e)
        {
            if (CanManageFleet)
            {
                var sessionKey = Session[ViewStateSessionKey] as string;
                if (sessionKey == null)
                {
                    sessionKey = Guid.NewGuid().ToString("N");
                    Session[ViewStateSessionKey] = sessionKey;
                }

                ViewStateUserKey = User.Identity.Name + ":" + sessionKey;
            }

            base.OnInit(e);
        }

        protected void Page_Load(object sender, EventArgs e)
        {
            Response.Cache.SetNoStore();
            MaintenanceContent.Visible = CanManageFleet;

            if (!Request.IsAuthenticated)
            {
                Response.Redirect(ResolveUrl("~/Login.aspx"), false);
                Context.ApplicationInstance.CompleteRequest();
                return;
            }

            if (!CanManageFleet)
            {
                Response.StatusCode = 403;
                Response.TrySkipIisCustomErrors = true;
                AccessDenied.Visible = true;
                return;
            }

            var mode = (Request.QueryString["mode"] ?? string.Empty).Trim().ToLowerInvariant();
            var visitIdText = Request.QueryString["id"];
            _pageNumber = RentalPage.ReadNumber(Request.QueryString["page"]);
            _pageSize = RentalPage.ReadPageSize(Request.QueryString["pageSize"]);
            _statusFilter = ReadStatusFilter(Request.QueryString["status"]);
            _searchQuery = (Request.QueryString["q"] ?? string.Empty).Trim();
            if (_searchQuery.Length > 100)
            {
                _searchQuery = _searchQuery.Substring(0, 100);
            }

            if (!IsPostBack)
            {
                SearchInput.Text = _searchQuery;
            }

            ClearSearchLink.Visible = _searchQuery.Length > 0;
            ClearSearchLink.NavigateUrl = BuildListUrl(1, _pageSize, _statusFilter, string.Empty);
            ScheduleVisitLink.NavigateUrl = BuildListUrl(_pageNumber, _pageSize, _statusFilter, _searchQuery) + "&mode=new#maintenance-editor";
            CancelEditLink.NavigateUrl = BuildListUrl(_pageNumber, _pageSize, _statusFilter, _searchQuery);

            try
            {
                LoadList();
                if (Response.IsRequestBeingRedirected)
                {
                    return;
                }

                if (visitIdText == null)
                {
                    ShowNewForm();
                    return;
                }

                if (!TryReadPositiveInt(visitIdText, out var maintenanceId))
                {
                    ShowVisitNotFound();
                    return;
                }

                _existingVisit = MaintenanceRepository.Find(maintenanceId);
                if (_existingVisit == null)
                {
                    ShowVisitNotFound();
                    return;
                }

                _maintenanceId = maintenanceId;
                if (_existingVisit.ActualEndAt.HasValue)
                {
                    ShowError("Visit #" + maintenanceId.ToString(CultureInfo.CurrentCulture) + " is already completed and retained in the service history.");
                    ShowNewForm();
                    return;
                }

                if (mode == "complete")
                {
                    CompleteVisitSummary.Text = string.Format(CultureInfo.CurrentCulture,
                        "Visit #{0} \u00b7 {1} \u00b7 {2}", maintenanceId, _existingVisit.RegistrationPlate, _existingVisit.Reason);
                    CancelCompleteLink.NavigateUrl = BuildListUrl(_pageNumber, _pageSize, _statusFilter, _searchQuery);
                    CompletePanel.Visible = true;
                    return;
                }

                if (mode == "delete")
                {
                    VisitToDelete.Text = string.Format(CultureInfo.CurrentCulture,
                        "visit #{0} for {1} ({2})", maintenanceId, _existingVisit.RegistrationPlate, _existingVisit.Reason);
                    CancelDeleteLink.NavigateUrl = VisitUrl(maintenanceId);
                    DeletePanel.Visible = true;
                    return;
                }

                ShowEditForm(_existingVisit);
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not read the maintenance directory. {0}", exception);
                ShowError("The maintenance directory could not be loaded. Please try again.");
            }
        }

        protected void SearchButton_Click(object sender, EventArgs e)
        {
            if (!CanManageFleet)
            {
                return;
            }

            var term = SearchInput.Text.Trim();
            if (term.Length > 100)
            {
                term = term.Substring(0, 100);
            }

            Response.Redirect(ResolveUrl(BuildListUrl(1, _pageSize, _statusFilter, term)), false);
            Context.ApplicationInstance.CompleteRequest();
        }

        protected void SaveButton_Click(object sender, EventArgs e)
        {
            if (!CanManageFleet || !EditorPanel.Visible || !TryReadEditor(out var details))
            {
                return;
            }

            bool isUpdate = _maintenanceId.HasValue;
            SaveVisit(isUpdate ? "UPDATE" : "CREATE", details,
                isUpdate ? "Maintenance visit #{0} updated." : "Maintenance visit #{0} scheduled.");
        }

        protected void ConfirmCompleteButton_Click(object sender, EventArgs e)
        {
            if (!CanManageFleet || !CompletePanel.Visible || !_maintenanceId.HasValue)
            {
                return;
            }

            var invariant = CultureInfo.InvariantCulture;
            if (!decimal.TryParse(ServiceCostInput.Text.Trim(), NumberStyles.AllowDecimalPoint, invariant, out var cost) ||
                cost < 0 || cost > 9999999999.99m || decimal.Round(cost, 2) != cost)
            {
                ShowError("Enter a non-negative service cost with up to two decimal places.");
                return;
            }

            DateTime? actualEndAt = null;
            if (!string.IsNullOrWhiteSpace(ActualEndInput.Text))
            {
                if (!DateTime.TryParseExact(ActualEndInput.Text, DateTimeFormats, invariant, DateTimeStyles.None, out var parsedEnd))
                {
                    ShowError("Enter a valid completion time or leave it blank.");
                    return;
                }

                actualEndAt = parsedEnd;
            }

            var details = new MaintenanceDetails
            {
                ActualEndAt = actualEndAt,
                ServiceCost = cost
            };
            SaveVisit("COMPLETE", details, "Maintenance visit #{0} completed.");
        }

        protected void ConfirmDeleteButton_Click(object sender, EventArgs e)
        {
            if (CanManageFleet && DeletePanel.Visible && _maintenanceId.HasValue)
            {
                SaveVisit("DELETE", null, "Maintenance visit #{0} deleted.");
            }
        }

        protected static string FormatDateTime(object value)
        {
            return value is DateTime dt ? dt.ToString("dd MMM yyyy, HH:mm", CultureInfo.InvariantCulture) : string.Empty;
        }

        protected static string FormatCurrency(object value)
        {
            if (value == null || value == DBNull.Value)
            {
                return "\u2014";
            }

            return string.Format(CultureInfo.GetCultureInfo("en-US"), "\u20BA{0:N2}", Convert.ToDecimal(value, CultureInfo.InvariantCulture));
        }

        protected string VisitUrl(int maintenanceId, string mode = null)
        {
            var url = BuildListUrl(_pageNumber, _pageSize, _statusFilter, _searchQuery) + "&id=" + maintenanceId.ToString(CultureInfo.InvariantCulture);
            if (!string.IsNullOrEmpty(mode))
            {
                url += "&mode=" + HttpUtility.UrlEncode(mode);
            }

            return url + "#maintenance-editor";
        }

        private void LoadList()
        {
            var counts = MaintenanceRepository.ReadStatusCounts();
            BindStatusLink(AllStatusLink, "All", counts.AllCount, "all");
            BindStatusLink(OpenStatusLink, "Scheduled", counts.OpenCount, "open");
            BindStatusLink(CompletedStatusLink, "Completed", counts.CompletedCount, "completed");

            using (var visits = MaintenanceRepository.ReadPage(_pageNumber, _pageSize, _statusFilter, _searchQuery))
            {
                if (visits.Rows.Count == 0 && _pageNumber > 1)
                {
                    Response.Redirect(ResolveUrl(BuildListUrl(1, _pageSize, _statusFilter, _searchQuery)), false);
                    Context.ApplicationInstance.CompleteRequest();
                    return;
                }

                MaintenanceGrid.DataSource = visits;
                MaintenanceGrid.DataBind();
                if (MaintenanceGrid.HeaderRow != null)
                {
                    MaintenanceGrid.HeaderRow.TableSection = TableRowSection.TableHeader;
                }

                long count = visits.Rows.Count == 0 ? 0 : visits.Rows[0].Field<long>("TotalCount");
                var window = new RentalPage(_pageNumber, _pageSize, count);
                Func<int, int, string> pageUrl = (page, size) => BuildListUrl(page, size, _statusFilter, _searchQuery);
                MaintenanceTopBar.Window = window;
                MaintenanceTopBar.PageUrl = pageUrl;
                MaintenancePager.Window = window;
                MaintenancePager.PageUrl = pageUrl;
            }

            var status = Session[StatusSessionKey] as string;
            if (status != null)
            {
                Session.Remove(StatusSessionKey);
                StatusMessage.Text = status;
                StatusMessage.Visible = true;
            }

            ListPanel.Visible = true;
        }

        private void BindStatusLink(HyperLink link, string label, int count, string status)
        {
            link.Text = string.Format(CultureInfo.CurrentCulture, "{0} ({1:N0})", label, count);
            link.NavigateUrl = BuildListUrl(1, _pageSize, status, _searchQuery);
            if (_statusFilter == status)
            {
                link.Attributes["aria-current"] = "page";
            }
            else
            {
                link.Attributes.Remove("aria-current");
            }
        }

        private void ShowNewForm()
        {
            if (!IsPostBack || VehicleInput.Items.Count == 0)
            {
                VehicleInput.Items.Clear();
                VehicleInput.Items.Add(new ListItem("Choose a vehicle", string.Empty));
                using (var vehicles = MaintenanceRepository.ReadVehicleChoices())
                {
                    foreach (DataRow row in vehicles.Rows)
                    {
                        var idText = row.Field<int>("VehicleID").ToString(CultureInfo.InvariantCulture);
                        VehicleInput.Items.Add(new ListItem(row.Field<string>("DisplayName"), idText));
                    }
                }
            }

            EditorHeading.Text = "Schedule maintenance";
            SaveButton.Text = "Schedule visit";
            VehiclePicker.Visible = true;
            FixedVehicle.Visible = false;
            CompleteVisitLink.Visible = false;
            DeleteVisitLink.Visible = false;
            EditorPanel.Visible = true;
        }

        private void ShowEditForm(MaintenanceDetails visit)
        {
            EditorHeading.Text = "Edit visit #" + visit.MaintenanceId.ToString(CultureInfo.CurrentCulture);
            SaveButton.Text = "Save changes";
            FixedVehiclePlate.Text = visit.RegistrationPlate;
            VehiclePicker.Visible = false;
            FixedVehicle.Visible = true;
            CompleteVisitLink.NavigateUrl = VisitUrl(visit.MaintenanceId, "complete");
            CompleteVisitLink.Visible = true;
            DeleteVisitLink.NavigateUrl = VisitUrl(visit.MaintenanceId, "delete");
            DeleteVisitLink.Visible = true;

            if (!IsPostBack)
            {
                ReasonInput.Text = visit.Reason;
                PlannedStartInput.Text = visit.PlannedStartAt.ToString(DateTimeFormats[0], CultureInfo.InvariantCulture);
                PlannedEndInput.Text = visit.PlannedEndAt.ToString(DateTimeFormats[0], CultureInfo.InvariantCulture);
            }

            EditorPanel.Visible = true;
        }

        private bool TryReadEditor(out MaintenanceDetails details)
        {
            details = null;
            int vehicleId = 0;
            if (!_maintenanceId.HasValue)
            {
                if (!TryReadPositiveInt(VehicleInput.SelectedValue, out vehicleId))
                {
                    ShowError("Choose a vehicle for the maintenance visit.");
                    return false;
                }

                try
                {
                    if (!MaintenanceRepository.VehicleExists(vehicleId))
                    {
                        ShowError("The selected vehicle was not found.");
                        return false;
                    }
                }
                catch (SqlException exception)
                {
                    System.Diagnostics.Trace.TraceError("Could not validate the maintenance vehicle. {0}", exception);
                    ShowError("The vehicle could not be verified. Please try again.");
                    return false;
                }
            }

            var reason = ReasonInput.Text.Trim();
            if (reason.Length == 0 || reason.Length > 250)
            {
                ShowError("Enter a maintenance reason of up to 250 characters.");
                return false;
            }

            var invariant = CultureInfo.InvariantCulture;
            if (!DateTime.TryParseExact(PlannedStartInput.Text, DateTimeFormats, invariant, DateTimeStyles.None, out var startAt) ||
                !DateTime.TryParseExact(PlannedEndInput.Text, DateTimeFormats, invariant, DateTimeStyles.None, out var endAt) ||
                endAt <= startAt)
            {
                ShowError("Enter a valid planned start time followed by a later planned end time.");
                return false;
            }

            details = new MaintenanceDetails
            {
                VehicleId = vehicleId,
                Reason = reason,
                PlannedStartAt = startAt,
                PlannedEndAt = endAt
            };
            return true;
        }

        private void SaveVisit(string operation, MaintenanceDetails details, string statusFormat)
        {
            try
            {
                var savedId = MaintenanceRepository.Save(operation, _maintenanceId, details);
                Session[StatusSessionKey] = string.Format(CultureInfo.CurrentCulture, statusFormat, savedId);
                if (operation == "CREATE")
                {
                    Response.Redirect(ResolveUrl(BuildListUrl(1, _pageSize, _statusFilter, string.Empty)), false);
                }
                else
                {
                    Response.Redirect(ResolveUrl(BuildListUrl(_pageNumber, _pageSize, _statusFilter, _searchQuery)), false);
                }

                Context.ApplicationInstance.CompleteRequest();
            }
            catch (SqlException exception)
            {
                switch (exception.Number)
                {
                    case 52003:
                        ShowVisitNotFound();
                        break;
                    case 52004:
                        ShowError("A maintenance visit stays with its original vehicle.");
                        break;
                    case 52005:
                        ShowError("The selected vehicle was not found.");
                        break;
                    case 52006:
                        ShowError("A completed maintenance visit is retained in the service history and cannot be edited or deleted.");
                        break;
                    case 52007:
                        ShowError("Enter a non-future completion time and a non-negative service cost.");
                        break;
                    case 52008:
                        ShowError("Enter a maintenance reason and a valid planned start and end time.");
                        break;
                    case 52009:
                        ShowError("Maintenance overlaps an active or confirmed reservation for this vehicle.");
                        break;
                    case 52010:
                        ShowError("Maintenance overlaps an active rental for this vehicle.");
                        break;
                    case 52011:
                        ShowError("Maintenance overlaps another scheduled service appointment for this vehicle.");
                        break;
                    case 52012:
                        ShowError("The damage report must belong to the maintenance vehicle.");
                        break;
                    case 547:
                        ShowError("This maintenance change conflicts with a related database record.");
                        break;
                    default:
                        System.Diagnostics.Trace.TraceError("Could not save the maintenance visit. {0}", exception);
                        ShowError("The maintenance change could not be saved. Please try again.");
                        break;
                }
            }
        }

        private static string ReadStatusFilter(string value)
        {
            switch ((value ?? string.Empty).Trim().ToLowerInvariant())
            {
                case "open": return "open";
                case "completed": return "completed";
                default: return "all";
            }
        }

        private static string BuildListUrl(int page, int pageSize, string status, string search)
        {
            var url = RentalPage.Url("VehicleMaintenance", page, pageSize);
            if (!string.IsNullOrEmpty(status) && status != "all")
            {
                url += "&status=" + HttpUtility.UrlEncode(status);
            }

            if (!string.IsNullOrWhiteSpace(search))
            {
                url += "&q=" + HttpUtility.UrlEncode(search.Trim());
            }

            return url;
        }

        private static bool TryReadPositiveInt(string value, out int parsed)
        {
            return int.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out parsed) && parsed > 0;
        }

        private void ShowVisitNotFound()
        {
            Response.StatusCode = 404;
            Response.TrySkipIisCustomErrors = true;
            ShowError("The maintenance visit was not found.");
        }

        private void ShowError(string message)
        {
            ErrorMessage.Text = message;
            ErrorMessage.Visible = true;
        }
    }
}
