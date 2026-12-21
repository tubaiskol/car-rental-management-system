using System;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class FleetVehicles : Page
    {
        private const int PageSize = 25;
        private const string ViewStateSessionKey = "FleetVehicles.ViewStateKey";
        private const string StatusSessionKey = "FleetVehicles.Status";

        private int? _vehicleId;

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
            int pageNumber = RentalPage.ReadNumber(Request.QueryString["page"]);

            using (var vehicles = FleetVehicleRepository.ReadPage(pageNumber, PageSize))
            {
                if (vehicles.Rows.Count == 0 && pageNumber > 1)
                {
                    RedirectToList();
                    return;
                }

                FleetGrid.DataSource = vehicles;
                FleetGrid.DataBind();
                if (FleetGrid.HeaderRow != null)
                {
                    FleetGrid.HeaderRow.TableSection = TableRowSection.TableHeader;
                }

                long count = vehicles.Rows.Count == 0 ? 0 : vehicles.Rows[0].Field<long>("TotalCount");
                var window = new RentalPage(pageNumber, PageSize, count);
                ListSummary.Text = count == 0 ? string.Empty : window.Range(count == 1 ? "vehicle" : "vehicles");
                FleetPages.Window = window;
                FleetPages.PageUrl = page => RentalPage.Url("FleetVehicles", page);
                PreviousPageLink.Enabled = window.HasPrevious;
                PreviousPageLink.NavigateUrl = window.HasPrevious ? FleetPages.PageUrl(pageNumber - 1) : null;
                PreviousPageLink.Attributes["aria-disabled"] = window.HasPrevious ? null : "true";
                NextPageLink.Enabled = window.HasNext;
                NextPageLink.NavigateUrl = window.HasNext ? FleetPages.PageUrl(pageNumber + 1) : null;
                NextPageLink.Attributes["aria-disabled"] = window.HasNext ? null : "true";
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
            using (var categories = FleetVehicleRepository.ReadCategorySuggestions())
            {
                CategoryOptions.DataSource = categories;
                CategoryOptions.DataBind();
            }

            CategoryHint.Text = "Choose a suggestion or enter the ID of an existing category.";
            if (vehicle == null)
            {
                EditorHeading.Text = "Register vehicle";
                OdometerHint.Text = "Enter the current odometer reading.";
            }
            else
            {
                var vehicleId = _vehicleId.Value;
                EditorHeading.Text = "Edit vehicle #" + vehicleId.ToString(CultureInfo.CurrentCulture);
                CategoryHint.Text = "Current category is " + vehicle.CategoryName + ". " + CategoryHint.Text;
                OdometerHint.Text = "Leave blank to keep the recorded reading.";
                RetireLink.NavigateUrl = VehicleUrl(vehicleId, true);
                RetireLink.Visible = vehicle.OperationalStatus != "RETIRED";

                if (!IsPostBack)
                {
                    PlateInput.Text = vehicle.RegistrationPlate;
                    MakeInput.Text = vehicle.Make;
                    ModelInput.Text = vehicle.Model;
                    YearInput.Text = vehicle.ModelYear.ToString(CultureInfo.InvariantCulture);
                    CategoryInput.Text = vehicle.CategoryId.ToString(CultureInfo.InvariantCulture);
                    StatusInput.SelectedValue = vehicle.OperationalStatus;
                }
            }

            EditorPanel.Visible = true;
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

            if (!TryReadPositiveInt(CategoryInput.Text.Trim(), out var categoryId))
            {
                ShowError("Choose or enter a positive vehicle category ID.");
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
                RedirectToList();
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
                        ShowError("The vehicle category was not found. Choose or enter an existing category ID.");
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

        protected string VehicleUrl(int vehicleId, bool retire = false)
        {
            int page = RentalPage.ReadNumber(Request.QueryString["page"]);
            return RentalPage.Url("FleetVehicles", page) + "&id=" + vehicleId.ToString(CultureInfo.InvariantCulture)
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

        private void RedirectToList()
        {
            Response.Redirect(ResolveUrl("~/FleetVehicles"), false);
            Context.ApplicationInstance.CompleteRequest();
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
