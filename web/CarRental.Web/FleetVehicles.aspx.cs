using System;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;
using System.Web;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class FleetVehicles : Page
    {
        private const string ViewStateSessionKey = "FleetVehicles.ViewStateKey";
        private const string StatusSessionKey = "FleetVehicles.Status";

        private int? _vehicleId;
        private int _pageNumber = 1;
        private int _pageSize = 25;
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
            FleetContent.Visible = CanManageFleet;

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

            var mode = Request.QueryString["mode"];
            var vehicleIdText = Request.QueryString["id"];
            _pageNumber = RentalPage.ReadNumber(Request.QueryString["page"]);
            _pageSize = RentalPage.ReadPageSize(Request.QueryString["pageSize"]);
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
            ClearSearchLink.NavigateUrl = BuildListUrl(1, _pageSize, string.Empty);
            RegisterVehicleLink.NavigateUrl = BuildListUrl(_pageNumber, _pageSize, _searchQuery) + "&mode=new#fleet-editor";
            CancelEditLink.NavigateUrl = BuildListUrl(_pageNumber, _pageSize, _searchQuery);

            try
            {
                LoadList();
                if (Response.IsRequestBeingRedirected)
                {
                    return;
                }

                if (vehicleIdText == null)
                {
                    ShowEditor(null);
                    return;
                }

                if (!TryReadPositiveInt(vehicleIdText, out var vehicleId))
                {
                    ShowVehicleNotFound();
                    return;
                }

                var vehicle = FleetVehicleRepository.Find(vehicleId);
                if (vehicle == null)
                {
                    ShowVehicleNotFound();
                    return;
                }

                _vehicleId = vehicleId;
                if (mode == "retire" && vehicle.OperationalStatus != "RETIRED")
                {
                    ShowEditor(vehicle);
                    EditorPanel.Enabled = false;
                    EditorPanel.DefaultButton = string.Empty;
                    EditActions.Visible = false;
                    VehicleToRetire.Text = vehicle.RegistrationPlate;
                    CancelRetireLink.NavigateUrl = VehicleUrl(vehicleId);
                    RetirePanel.Visible = true;
                }
                else
                {
                    ShowEditor(vehicle);
                }
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not read the fleet directory. {0}", exception);
                ShowError("The fleet directory could not be loaded. Please try again.");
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

            Response.Redirect(ResolveUrl(BuildListUrl(1, _pageSize, term)), false);
            Context.ApplicationInstance.CompleteRequest();
        }

        protected void SaveButton_Click(object sender, EventArgs e)
        {
            if (!CanManageFleet || !EditorPanel.Visible || !EditorPanel.Enabled || !TryReadEditor(out var details))
            {
                return;
            }

            var isUpdate = _vehicleId.HasValue;
            SaveVehicle(isUpdate ? "UPDATE" : "CREATE", details,
                isUpdate ? "Vehicle #{0} updated." : "Vehicle #{0} registered.");
        }

        protected void ConfirmRetireButton_Click(object sender, EventArgs e)
        {
            if (CanManageFleet && RetirePanel.Visible && _vehicleId.HasValue)
            {
                SaveVehicle("DELETE", null, "Vehicle #{0} retired.");
            }
        }

        private void LoadList()
        {
            using (var vehicles = FleetVehicleRepository.ReadPage(_pageNumber, _pageSize, _searchQuery))
            {
                if (vehicles.Rows.Count == 0 && _pageNumber > 1)
                {
                    Response.Redirect(ResolveUrl(BuildListUrl(1, _pageSize, _searchQuery)), false);
                    Context.ApplicationInstance.CompleteRequest();
                    return;
                }

                FleetGrid.DataSource = vehicles;
                FleetGrid.DataBind();
                if (FleetGrid.HeaderRow != null)
                {
                    FleetGrid.HeaderRow.TableSection = TableRowSection.TableHeader;
                }

                long count = vehicles.Rows.Count == 0 ? 0 : vehicles.Rows[0].Field<long>("TotalCount");
                var window = new RentalPage(_pageNumber, _pageSize, count);
                Func<int, int, string> pageUrl = (page, size) => BuildListUrl(page, size, _searchQuery);
                FleetTopBar.Window = window;
                FleetTopBar.PageUrl = pageUrl;
                FleetPager.Window = window;
                FleetPager.PageUrl = pageUrl;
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

        private void ShowEditor(FleetVehicleDetails vehicle)
        {
            if (!IsPostBack || CategoryInput.Items.Count == 0)
            {
                BindCategoryOptions(vehicle);
            }

            if (vehicle == null)
            {
                EditorHeading.Text = "Register vehicle";
                OdometerHint.Text = "Enter the current odometer reading.";
            }
            else
            {
                var vehicleId = _vehicleId.Value;
                EditorHeading.Text = "Edit vehicle #" + vehicleId.ToString(CultureInfo.CurrentCulture);
                OdometerHint.Text = "Leave blank to keep the recorded reading.";
                RetireLink.NavigateUrl = VehicleUrl(vehicleId, true);
                RetireLink.Visible = vehicle.OperationalStatus != "RETIRED";

                if (!IsPostBack)
                {
                    PlateInput.Text = vehicle.RegistrationPlate;
                    MakeInput.Text = vehicle.Make;
                    ModelInput.Text = vehicle.Model;
                    YearInput.Text = vehicle.ModelYear.ToString(CultureInfo.InvariantCulture);
                    StatusInput.SelectedValue = vehicle.OperationalStatus;
                }
            }

            EditorPanel.Visible = true;
        }

        private void BindCategoryOptions(FleetVehicleDetails vehicle)
        {
            CategoryInput.Items.Clear();
            CategoryInput.Items.Add(new ListItem("Choose a category", string.Empty));

            using (var categories = FleetVehicleRepository.ReadCategories())
            {
                foreach (DataRow row in categories.Rows)
                {
                    var idText = row.Field<int>("VehicleCategoryID").ToString(CultureInfo.InvariantCulture);
                    var name = row.Field<string>("CategoryName");
                    CategoryInput.Items.Add(new ListItem(name, idText));
                }
            }

            if (vehicle != null)
            {
                var currentId = vehicle.CategoryId.ToString(CultureInfo.InvariantCulture);
                if (CategoryInput.Items.FindByValue(currentId) == null && !string.IsNullOrWhiteSpace(vehicle.CategoryName))
                {
                    CategoryInput.Items.Add(new ListItem(vehicle.CategoryName, currentId));
                }

                CategoryInput.SelectedValue = currentId;
            }
        }

        private bool TryReadEditor(out FleetVehicleDetails details)
        {
            details = null;
            var plate = PlateInput.Text.Trim();
            var make = MakeInput.Text.Trim();
            var model = ModelInput.Text.Trim();
            if (plate.Length == 0 || plate.Length > 20 || make.Length == 0 || make.Length > 60 ||
                model.Length == 0 || model.Length > 60)
            {
                ShowError("Enter a registration plate of up to 20 characters and a make and model of up to 60 characters each.");
                return false;
            }

            if (!short.TryParse(YearInput.Text.Trim(), NumberStyles.None, CultureInfo.InvariantCulture, out var modelYear) || modelYear <= 0)
            {
                ShowError("Enter a valid positive model year.");
                return false;
            }

            if (!TryReadPositiveInt(CategoryInput.SelectedValue, out var categoryId))
            {
                ShowError("Choose a vehicle category.");
                return false;
            }

            try
            {
                if (!FleetVehicleRepository.CategoryExists(categoryId))
                {
                    ShowError("The selected vehicle category was not found. Choose an existing category.");
                    return false;
                }
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not validate the vehicle category. {0}", exception);
                ShowError("The vehicle category could not be verified. Please try again.");
                return false;
            }

            int? odometerKm = null;
            var odometerText = OdometerInput.Text.Trim();
            if (odometerText.Length != 0 || !_vehicleId.HasValue)
            {
                if (!int.TryParse(odometerText, NumberStyles.None, CultureInfo.InvariantCulture, out var reading))
                {
                    ShowError("Enter a non-negative whole odometer reading in kilometres.");
                    return false;
                }

                odometerKm = reading;
            }

            details = new FleetVehicleDetails
            {
                RegistrationPlate = plate,
                Make = make,
                Model = model,
                ModelYear = modelYear,
                CategoryId = categoryId,
                OdometerKm = odometerKm,
                OperationalStatus = StatusInput.SelectedValue
            };
            return true;
        }

        private void SaveVehicle(string operation, FleetVehicleDetails details, string statusFormat)
        {
            try
            {
                var savedId = FleetVehicleRepository.Save(operation, _vehicleId, details);
                Session[StatusSessionKey] = string.Format(CultureInfo.CurrentCulture, statusFormat, savedId);
                if (operation == "CREATE")
                {
                    Response.Redirect(ResolveUrl(BuildListUrl(1, _pageSize, string.Empty)), false);
                }
                else
                {
                    Response.Redirect(ResolveUrl(BuildListUrl(_pageNumber, _pageSize, _searchQuery)), false);
                }

                Context.ApplicationInstance.CompleteRequest();
            }
            catch (SqlException exception)
            {
                switch (exception.Number)
                {
                    case 52102:
                        ShowVehicleNotFound();
                        break;
                    case 52103:
                        ShowError("Resolve confirmed reservations and open rentals before retiring the vehicle.");
                        break;
                    case 52104:
                        ShowError("Enter valid vehicle details, an odometer reading and a fleet status.");
                        break;
                    case 52105:
                        ShowError("The selected vehicle category was not found. Choose an existing category.");
                        break;
                    case 52107:
                    case 2601:
                    case 2627:
                        ShowError("The registration plate is already assigned to a vehicle.");
                        break;
                    case 52108:
                        ShowError("A vehicle with reservation history stays in its recorded category.");
                        break;
                    case 52109:
                        ShowError("The vehicle odometer cannot decrease.");
                        break;
                    default:
                        System.Diagnostics.Trace.TraceError("Could not save the vehicle. {0}", exception);
                        ShowError("The vehicle change could not be saved. Please try again.");
                        break;
                }
            }
        }

        private static bool TryReadPositiveInt(string value, out int parsed)
        {
            return int.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out parsed) && parsed > 0;
        }

        private static string BuildListUrl(int page, int pageSize, string search)
        {
            var url = RentalPage.Url("FleetVehicles", page, pageSize);
            return string.IsNullOrWhiteSpace(search)
                ? url
                : url + "&q=" + HttpUtility.UrlEncode(search.Trim());
        }

        protected string VehicleUrl(int vehicleId, bool retire = false)
        {
            return BuildListUrl(_pageNumber, _pageSize, _searchQuery) + "&id=" + vehicleId.ToString(CultureInfo.InvariantCulture)
                + (retire ? "&mode=retire" : string.Empty) + "#fleet-editor";
        }

        protected static string StatusClass(object label)
        {
            switch (label as string)
            {
                case "Active": return "fleet-active";
                case "Out of service": return "fleet-out-of-service";
                case "Retired": return "fleet-retired";
                default: return string.Empty;
            }
        }

        private void ShowVehicleNotFound()
        {
            Response.StatusCode = 404;
            Response.TrySkipIisCustomErrors = true;
            ShowError("The vehicle was not found.");
        }

        private void ShowError(string message)
        {
            ErrorMessage.Text = message;
            ErrorMessage.Visible = true;
        }
    }
}
