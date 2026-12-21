using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;
using System.Linq;
using System.Web.UI;
using Newtonsoft.Json;

namespace CarRental.Web
{
    public partial class CreateReservation : Page
    {
        private const string ViewStateSessionKey = "CreateReservation.ViewStateKey";
        internal const string PickupNotesSessionKey = "CreateReservation.PickupNotes";
        private const string ReceiptSessionKey = "CreateReservation.Receipt";

        private static readonly string[] DateTimeFormats =
            { "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd'T'HH:mm:ss" };

        private bool CanCreate => Request.IsAuthenticated && User.IsInRole("RENTAL_AGENT");

        protected override void OnInit(EventArgs e)
        {
            if (CanCreate)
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
            ReservationPanel.Visible = CanCreate;

            if (!Request.IsAuthenticated)
            {
                Response.Redirect(ResolveUrl("~/Login.aspx"), false);
                Context.ApplicationInstance.CompleteRequest();
                return;
            }

            if (!CanCreate)
            {
                Response.StatusCode = 403;
                Response.TrySkipIisCustomErrors = true;
                AccessDenied.Visible = true;
                return;
            }

            if (IsPostBack)
            {
                return;
            }

            if (Session[ReceiptSessionKey] is int confirmedId)
            {
                Session.Remove(ReceiptSessionKey);
                ConfirmationMessage.Text = "Reservation #" + confirmedId.ToString(CultureInfo.CurrentCulture);
                PickupLink.NavigateUrl = "~/VehiclePickup?id=" + confirmedId.ToString(CultureInfo.InvariantCulture);
                ConfirmedPanel.Visible = true;
            }

            PopulateVehicleFromSearch();
            try
            {
                using (var customers = CustomerRepository.ReadChoices())
                {
                    CustomerInput.DataSource = customers;
                    CustomerInput.DataBind();
                }
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not load customers for a reservation. {0}", exception);
                ShowError("Customers could not be loaded. Refresh the page to try again.");
                ReserveButton.Enabled = false;
            }
        }

        protected void ReserveButton_Click(object sender, EventArgs e)
        {
            if (!CanCreate)
            {
                return;
            }

            ConfirmedPanel.Visible = false;
            RolledBackPanel.Visible = false;
            ErrorMessage.Visible = false;

            if (!TryReadPositiveInt(CustomerInput.SelectedValue, out var customerId))
            {
                ShowError("Choose a customer.");
                return;
            }

            if (!TryReadPositiveInt(VehicleInput.Text.Trim(), out var vehicleId))
            {
                ShowError("Enter a valid vehicle ID or select a vehicle from search.");
                return;
            }

            if (!TryReadTime(PickupInput.Text, out var pickupAt) || !TryReadTime(ReturnInput.Text, out var returnAt) || returnAt <= pickupAt)
            {
                ShowError("Enter a pickup time followed by a later return time.");
                return;
            }

            var notes = ReservationNotesInput.Text.Trim();
            if (notes.Length > 500)
            {
                ShowError("Enter no more than 500 characters of pickup notes.");
                return;
            }

            if (!TryReadServices(out var servicesJson))
            {
                return;
            }

            try
            {
                var reservationId = ReservationRepository.Create(customerId, vehicleId, pickupAt, returnAt, servicesJson);
                if (!reservationId.HasValue)
                {
                    ShowUnconfirmedOutcome();
                    return;
                }

                if (notes.Length > 0)
                {
                    var pickupNotes = Session[PickupNotesSessionKey] as Dictionary<int, string> ?? new Dictionary<int, string>();
                    pickupNotes[reservationId.Value] = notes;
                    Session[PickupNotesSessionKey] = pickupNotes;
                }

                Session[ReceiptSessionKey] = reservationId.Value;
                Response.Redirect(ResolveUrl("~/CreateReservation"), false);
                Context.ApplicationInstance.CompleteRequest();
            }
            catch (SqlException exception)
            {
                var reason = GetRollbackReason(exception.Number);
                if (reason != null)
                {
                    RollbackReason.Text = reason;
                    RolledBackPanel.Visible = true;
                }
                else
                {
                    System.Diagnostics.Trace.TraceError("The reservation result could not be confirmed. {0}", exception);
                    ShowUnconfirmedOutcome();
                }
            }
        }

        protected override void OnPreRender(EventArgs e)
        {
            if (CanCreate && !Response.IsRequestBeingRedirected)
            {
                BindVehicleSummary();
            }

            base.OnPreRender(e);
        }

        private void BindVehicleSummary()
        {
            if (!TryReadPositiveInt(VehicleInput.Text.Trim(), out var vehicleId) ||
                !TryReadTime(PickupInput.Text, out var pickupAt) ||
                !TryReadTime(ReturnInput.Text, out var returnAt) || returnAt <= pickupAt)
            {
                return;
            }

            try
            {
                using (var results = ReservationRepository.ReadVehicleSummary(vehicleId, pickupAt, returnAt))
                {
                    if (results.Rows.Count == 0)
                        return;

                    var vehicle = results.Rows[0];
                    SummaryPhoto.Make = vehicle.Field<string>("Make");
                    SummaryPhoto.Model = vehicle.Field<string>("Model");
                    SummaryPhoto.ModelYear = Convert.ToInt32(vehicle["ModelYear"], CultureInfo.InvariantCulture);
                    SummaryPhoto.Category = vehicle.Field<string>("CategoryName");
                    VehicleName.Text = SummaryPhoto.Make + " " + SummaryPhoto.Model;
                    VehiclePlate.Text = vehicle.Field<string>("RegistrationPlate");
                    SummaryPickup.Text = pickupAt.ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture);
                    SummaryReturn.Text = returnAt.ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture);
                    SummaryDuration.Text = vehicle.IsNull("BillableDays")
                        ? "\u2014" : string.Format(CultureInfo.CurrentCulture, "{0:N0} day(s)", vehicle["BillableDays"]);
                    SummaryEstimate.Text = vehicle.IsNull("BaseRentalEstimate")
                        ? "Unavailable for these dates" : string.Format(CultureInfo.CurrentCulture, "{0:N2}", vehicle["BaseRentalEstimate"]);
                    VehicleSummary.Visible = true;
                }
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not load the reservation quote preview. {0}", exception);
            }
        }

        private void PopulateVehicleFromSearch()
        {
            if (TryReadPositiveInt(Request.QueryString["vehicleId"], out var vehicleId) &&
                TryReadTime(Request.QueryString["pickup"], out var pickupAt) &&
                TryReadTime(Request.QueryString["return"], out var returnAt) && returnAt > pickupAt)
            {
                VehicleInput.Text = vehicleId.ToString(CultureInfo.InvariantCulture);
                PickupInput.Text = pickupAt.ToString(DateTimeFormats[1], CultureInfo.InvariantCulture);
                ReturnInput.Text = returnAt.ToString(DateTimeFormats[1], CultureInfo.InvariantCulture);
            }
        }

        private bool TryReadServices(out string servicesJson)
        {
            servicesJson = null;
            var selections = new Dictionary<int, int>();

            foreach (var line in ServicesInput.Text.Split('\n'))
            {
                if (string.IsNullOrWhiteSpace(line))
                {
                    continue;
                }

                var fields = line.Split(',');
                if (fields.Length != 2 || !TryReadPositiveInt(fields[0].Trim(), out var serviceId) ||
                    !TryReadPositiveInt(fields[1].Trim(), out var quantity))
                {
                    ShowError("Enter a positive whole service ID and quantity separated by a comma on each line.");
                    return false;
                }

                if (selections.ContainsKey(serviceId))
                {
                    ShowError("List each service once.");
                    return false;
                }

                selections.Add(serviceId, quantity);
            }

            servicesJson = JsonConvert.SerializeObject(selections.Select(selection =>
                new { additionalServiceId = selection.Key, quantity = selection.Value }));
            return true;
        }

        private static bool TryReadPositiveInt(string value, out int parsed)
        {
            return int.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out parsed) && parsed > 0;
        }

        private static bool TryReadTime(string value, out DateTime time)
        {
            return DateTime.TryParseExact(value, DateTimeFormats, CultureInfo.InvariantCulture, DateTimeStyles.None, out time);
        }

        private static string GetRollbackReason(int errorNumber)
        {
            switch (errorNumber)
            {
                case 51101:
                    return "Enter a pickup time followed by a later return time.";
                case 51102:
                    return "The planned pickup time has already passed.";
                case 51103:
                    return "The customer could not be found. Refresh the page and choose an existing customer.";
                case 51104:
                    return "The vehicle could not be found. Search for an available vehicle.";
                case 51105:
                    return "The vehicle is unavailable or a valid pricing plan could not be determined for those dates.";
                case 51106:
                    return "The requested time conflicts with a rental or its preparation interval.";
                case 51107:
                case 51108:
                case 51109:
                    return "Review the service IDs and quantities and list each service once.";
                case 51110:
                    return "A selected additional service could not be found.";
                default:
                    return null;
            }
        }

        private void ShowUnconfirmedOutcome()
        {
            ShowError("The reservation result could not be confirmed. Check whether it exists before submitting again.");
        }

        private void ShowError(string message)
        {
            ErrorMessage.Text = message;
            ErrorMessage.Visible = true;
        }
    }
}
