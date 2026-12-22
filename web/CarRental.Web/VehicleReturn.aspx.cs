using System;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class VehicleReturn : Page
    {
        private const string ViewStateSessionKey = "VehicleReturn.ViewStateKey";
        private const string ReceiptSessionKey = "VehicleReturn.Receipt";

        private static readonly string[] DateTimeFormats =
            { "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd'T'HH:mm:ss" };

        private int? _rentalId;
        private decimal? _pickupFuelPercent;
        private int _queuePage;
        private int _queueSize;

        private bool CanRecordReturn => Request.IsAuthenticated && User.IsInRole("RENTAL_AGENT");

        protected override void OnInit(EventArgs e)
        {
            if (CanRecordReturn)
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
            ReturnContent.Visible = CanRecordReturn;

            if (!Request.IsAuthenticated)
            {
                Response.Redirect(ResolveUrl("~/Login.aspx"), false);
                Context.ApplicationInstance.CompleteRequest();
                return;
            }

            if (!CanRecordReturn)
            {
                Response.StatusCode = 403;
                Response.TrySkipIisCustomErrors = true;
                AccessDenied.Visible = true;
                return;
            }

            var idText = Request.QueryString["id"];
            try
            {
                if (idText == null)
                {
                    LoadQueue();
                    return;
                }

                if (!int.TryParse(idText, NumberStyles.None, CultureInfo.InvariantCulture, out var rentalId) || rentalId <= 0)
                {
                    ShowRentalNotFound();
                    return;
                }

                using (var rentals = RentalReturnRepository.FindRental(rentalId))
                {
                    if (rentals.Rows.Count == 0)
                    {
                        ShowRentalNotFound();
                        return;
                    }

                    var rental = rentals.Rows[0];
                    if (!IsPostBack && !rental.IsNull("ActualReturnAt"))
                    {
                        ShowError("This rental already has a return.");
                        LoadQueue();
                        return;
                    }

                    _rentalId = rentalId;
                    RentalHeading.Text = "Rental #" + rentalId.ToString(CultureInfo.CurrentCulture);
                    CustomerName.Text = rental.Field<string>("CustomerName");
                    RegistrationPlate.Text = rental.Field<string>("RegistrationPlate");
                    ActualPickup.Text = rental.Field<DateTime>("ActualPickupAt").ToString("dd MMM yyyy, HH:mm", CultureInfo.InvariantCulture);
                    PlannedReturn.Text = rental.Field<DateTime>("PlannedReturnAt").ToString("dd MMM yyyy, HH:mm", CultureInfo.InvariantCulture);
                    var pickupOdometerKm = rental.Field<int?>("PickupOdometerKm");
                    PickupOdometer.Text = pickupOdometerKm?.ToString("N0", CultureInfo.CurrentCulture) ?? "Unavailable";
                    _pickupFuelPercent = rental.Field<decimal?>("PickupFuelLevelPercent");
                    PickupFuel.Text = _pickupFuelPercent?.ToString("N2", CultureInfo.CurrentCulture) ?? "Unavailable";
                    FormPanel.Attributes["data-pickup-odometer"] = pickupOdometerKm?.ToString(CultureInfo.InvariantCulture) ?? string.Empty;
                    FormPanel.Attributes["data-pickup-fuel"] = _pickupFuelPercent?.ToString("0.00", CultureInfo.InvariantCulture) ?? string.Empty;
                    FormPanel.Attributes["data-return-culture"] = CultureInfo.CurrentCulture.Name;
                }

                FormPanel.Visible = true;
                LoadQueue();
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not load the return queue. {0}", exception);
                ShowError("The return queue could not be loaded. Please try again.");
            }
        }

        protected void ReturnButton_Click(object sender, EventArgs e)
        {
            if (!CanRecordReturn || !FormPanel.Visible || !_rentalId.HasValue)
            {
                return;
            }

            SuccessPanel.Visible = false;
            RollbackPanel.Visible = false;
            ErrorMessage.Visible = false;

            var invariant = CultureInfo.InvariantCulture;
            if (!int.TryParse(OdometerInput.Text.Trim(), NumberStyles.None, invariant, out var odometerKm))
            {
                ShowError("Enter a non-negative whole odometer reading in kilometres.");
                return;
            }

            if (!decimal.TryParse(FuelInput.Text.Trim(), NumberStyles.AllowDecimalPoint, invariant, out var fuelPercent) ||
                fuelPercent < 0 || fuelPercent > 100 || decimal.Round(fuelPercent, 2) != fuelPercent)
            {
                ShowError("Enter a fuel level from 0 to 100 percent with up to two decimal places.");
                return;
            }

            DateTime? actualReturnAt = null;
            if (!string.IsNullOrEmpty(ReturnTimeInput.Text))
            {
                if (!DateTime.TryParseExact(ReturnTimeInput.Text, DateTimeFormats, invariant, DateTimeStyles.None, out var returnAt))
                {
                    ShowError("Enter a valid actual return time or leave it blank.");
                    return;
                }

                actualReturnAt = returnAt;
            }

            var notes = NotesInput.Text.Trim();
            if (notes.Length > 500)
            {
                ShowError("Enter no more than 500 characters of condition notes.");
                return;
            }

            var damage = DamageInput.Text.Trim();
            if (damage.Length > 1000)
            {
                ShowError("Enter no more than 1,000 characters for the damage description.");
                return;
            }

            EmployeeLoginData employee;
            try
            {
                employee = EmployeeAccountRepository.FindByEmail(User.Identity.Name);
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not look up the signed-in return employee. {0}", exception);
                ShowError("The employee account could not be verified. Please try again.");
                return;
            }

            if (employee == null)
            {
                ShowError("The employee account could not be verified. Sign out and sign in again.");
                return;
            }

            try
            {
                var receipt = RentalReturnRepository.RecordReturn(_rentalId.Value, employee.EmployeeId, odometerKm,
                    fuelPercent, actualReturnAt, notes.Length == 0 ? null : notes, damage.Length == 0 ? null : damage);
                if (receipt == null)
                {
                    ShowUnconfirmedOutcome();
                    return;
                }

                decimal fuelDifference = _pickupFuelPercent.HasValue ? fuelPercent - _pickupFuelPercent.Value : -receipt.FuelShortfall;
                var message = string.Format(CultureInfo.CurrentCulture,
                    "Rental #{0} closed at {1}. Distance {2:N0} km. Fuel difference (return minus pickup): {3:+0.00;-0.00;0.00} percentage points.",
                    _rentalId.Value, receipt.ReturnedAt.ToString("dd MMM yyyy, HH:mm", invariant), receipt.DistanceKm, fuelDifference);
                if (receipt.DamageReportId.HasValue)
                {
                    message += " Damage report #" + receipt.DamageReportId.Value.ToString(CultureInfo.CurrentCulture) + " saved.";
                }

                Session[ReceiptSessionKey] = message;
                Response.Redirect(ResolveUrl("~/VehicleReturn"), false);
                Context.ApplicationInstance.CompleteRequest();
            }
            catch (SqlException exception)
            {
                var reason = GetRollbackReason(exception.Number);
                if (reason != null)
                {
                    RollbackReason.Text = reason;
                    RollbackPanel.Visible = true;
                }
                else
                {
                    System.Diagnostics.Trace.TraceError("The return result could not be confirmed. {0}", exception);
                    ShowUnconfirmedOutcome();
                }
            }
        }

        protected bool IsQueueSelection(int id)
        {
            return _rentalId == id;
        }

        protected static string FormatDateTime(object value)
        {
            return value is DateTime dt ? dt.ToString("dd MMM yyyy, HH:mm", CultureInfo.InvariantCulture) : string.Empty;
        }

        protected string QueueSelectionUrl(int id)
        {
            return RentalPage.Url("VehicleReturn", _queuePage, _queueSize)
                + "&id=" + id.ToString(CultureInfo.InvariantCulture) + "#return-inspection";
        }

        protected void QueuePageSize_Changed(object sender, EventArgs e)
        {
            if (QueuePanel.Visible && Request.Form["__EVENTTARGET"] == QueuePageSize.UniqueID)
            {
                int size = RentalPage.ReadQueueSize(QueuePageSize.SelectedValue);
                Response.Redirect(ResolveUrl(RentalPage.Url("VehicleReturn", 1, size)), false);
                Context.ApplicationInstance.CompleteRequest();
            }
        }

        private void LoadQueue()
        {
            if (!IsPostBack && Session[ReceiptSessionKey] is string receipt)
            {
                Session.Remove(ReceiptSessionKey);
                SuccessMessage.Text = receipt;
                SuccessPanel.Visible = true;
            }

            _queuePage = RentalPage.ReadNumber(Request.QueryString["page"]);
            _queueSize = RentalPage.ReadQueueSize(Request.QueryString["pageSize"]);
            if (!IsPostBack)
                QueuePageSize.SelectedValue = _queueSize.ToString(CultureInfo.InvariantCulture);

            using (var entries = RentalReturnRepository.ReadOpenRentals(_queuePage, _queueSize))
            {
                if (entries.Rows.Count == 0 && _queuePage > 1)
                {
                    Response.Redirect(ResolveUrl(RentalPage.Url("VehicleReturn", 1, _queueSize)), false);
                    Context.ApplicationInstance.CompleteRequest();
                    return;
                }

                ReturnQueueGrid.DataSource = entries;
                ReturnQueueGrid.DataBind();
                if (ReturnQueueGrid.HeaderRow != null)
                    ReturnQueueGrid.HeaderRow.TableSection = TableRowSection.TableHeader;

                long total = entries.Rows.Count == 0 ? 0 : entries.Rows[0].Field<long>("TotalCount");
                var window = new RentalPage(_queuePage, _queueSize, total);
                QueueRange.Text = total == 0 ? string.Empty : window.Range(total == 1 ? "rental" : "rentals");
                QueuePages.Window = window;
                QueuePages.PageUrl = page => RentalPage.Url("VehicleReturn", page, _queueSize);
            }

            QueuePanel.Visible = true;
        }

        private static string GetRollbackReason(int errorNumber)
        {
            switch (errorNumber)
            {
                case 51201:
                    return "The rental or its vehicle could not be found.";
                case 51202:
                    return "This rental already has a return.";
                case 51203:
                    return "The employee recording the return must have the Rental Agent role.";
                case 51204:
                    return "Return time must be between pickup and the current time.";
                case 51205:
                    return "The pickup inspection could not be found.";
                case 51206:
                case 52302:
                    return "The return odometer cannot be lower than the pickup odometer.";
                case 51207:
                    return "Enter a fuel level from 0 to 100 percent.";
                default:
                    return null;
            }
        }

        private void ShowRentalNotFound()
        {
            Response.StatusCode = 404;
            Response.TrySkipIisCustomErrors = true;
            ShowError("The rental was not found.");
        }

        private void ShowUnconfirmedOutcome()
        {
            ShowError("The return result could not be confirmed. Check the rental status before submitting again.");
        }

        private void ShowError(string message)
        {
            ErrorMessage.Text = message;
            ErrorMessage.Visible = true;
        }
    }
}
