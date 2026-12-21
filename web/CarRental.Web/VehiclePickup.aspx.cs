using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class VehiclePickup : Page
    {
        private const string ViewStateSessionKey = "VehiclePickup.ViewStateKey";
        private const string ReceiptSessionKey = "VehiclePickup.Receipt";

        private static readonly string[] DateTimeFormats =
            { "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd'T'HH:mm:ss" };

        private int? _reservationId;
        private int _queuePage;
        private int _queueSize;

        private bool CanRecordPickup => Request.IsAuthenticated && User.IsInRole("RENTAL_AGENT");

        protected override void OnInit(EventArgs e)
        {
            if (CanRecordPickup)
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
            PickupContent.Visible = CanRecordPickup;

            if (!Request.IsAuthenticated)
            {
                Response.Redirect(ResolveUrl("~/Login.aspx"), false);
                Context.ApplicationInstance.CompleteRequest();
                return;
            }

            if (!CanRecordPickup)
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

                if (!int.TryParse(idText, NumberStyles.None, CultureInfo.InvariantCulture, out var reservationId) || reservationId <= 0)
                {
                    ShowReservationNotFound();
                    return;
                }

                var reservation = RentalWorkflowRepository.FindPickup(reservationId);
                if (reservation == null)
                {
                    ShowReservationNotFound();
                    return;
                }

                if (!IsPostBack && reservation.Status != "CONFIRMED")
                {
                    ShowError("Only a confirmed reservation can start a rental.");
                    LoadQueue();
                    return;
                }

                _reservationId = reservationId;
                ReservationHeading.Text = "Reservation #" + reservationId.ToString(CultureInfo.CurrentCulture);
                CustomerName.Text = reservation.CustomerName;
                RegistrationPlate.Text = reservation.RegistrationPlate;
                PlannedPickup.Text = reservation.PlannedPickupAt.ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture);
                PlannedReturn.Text = reservation.PlannedReturnAt.ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture);
                RecordedOdometer.Text = reservation.CurrentOdometerKm.ToString("N0", CultureInfo.CurrentCulture) + " km";
                if (!IsPostBack && Session[CreateReservation.PickupNotesSessionKey] is Dictionary<int, string> pickupNotes &&
                    pickupNotes.TryGetValue(reservationId, out var handoverNotes))
                {
                    NotesInput.Text = handoverNotes;
                }

                FormPanel.Visible = true;
                LoadQueue();
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not load the pickup queue. {0}", exception);
                ShowError("The pickup queue could not be loaded. Please try again.");
            }
        }

        protected void PickupButton_Click(object sender, EventArgs e)
        {
            if (!CanRecordPickup || !FormPanel.Visible || !_reservationId.HasValue)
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

            DateTime? actualPickupAt = null;
            if (!string.IsNullOrEmpty(PickupTimeInput.Text))
            {
                if (!DateTime.TryParseExact(PickupTimeInput.Text, DateTimeFormats, invariant, DateTimeStyles.None, out var pickupAt))
                {
                    ShowError("Enter a valid actual pickup time or leave it blank.");
                    return;
                }

                actualPickupAt = pickupAt;
            }

            var notes = NotesInput.Text.Trim();
            if (notes.Length > 500)
            {
                ShowError("Enter no more than 500 characters of condition notes.");
                return;
            }

            EmployeeLoginData employee;
            try
            {
                employee = EmployeeAccountRepository.FindByEmail(User.Identity.Name);
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not look up the signed-in pickup employee. {0}", exception);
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
                var rentalId = RentalWorkflowRepository.StartRental(_reservationId.Value, employee.EmployeeId,
                    odometerKm, fuelPercent, actualPickupAt, notes.Length == 0 ? null : notes);
                if (!rentalId.HasValue)
                {
                    ShowUnconfirmedOutcome();
                    return;
                }

                if (Session[CreateReservation.PickupNotesSessionKey] is Dictionary<int, string> pickupNotes)
                {
                    pickupNotes.Remove(_reservationId.Value);
                    Session[CreateReservation.PickupNotesSessionKey] = pickupNotes;
                }

                Session[ReceiptSessionKey] = new[] { _reservationId.Value, rentalId.Value };
                Response.Redirect(ResolveUrl("~/VehiclePickup"), false);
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
                    System.Diagnostics.Trace.TraceError("The pickup result could not be confirmed. {0}", exception);
                    ShowUnconfirmedOutcome();
                }
            }
        }

        protected bool IsQueueSelection(int id)
        {
            return _reservationId == id;
        }

        protected string QueueSelectionUrl(int id)
        {
            return RentalPage.Url("VehiclePickup", _queuePage, _queueSize)
                + "&id=" + id.ToString(CultureInfo.InvariantCulture) + "#pickup-handover";
        }

        protected void QueuePageSize_Changed(object sender, EventArgs e)
        {
            if (QueuePanel.Visible && Request.Form["__EVENTTARGET"] == QueuePageSize.UniqueID)
            {
                int size = RentalPage.ReadQueueSize(QueuePageSize.SelectedValue);
                Response.Redirect(ResolveUrl(RentalPage.Url("VehiclePickup", 1, size)), false);
                Context.ApplicationInstance.CompleteRequest();
            }
        }

        private void LoadQueue()
        {
            if (!IsPostBack && Session[ReceiptSessionKey] is int[] receipt)
            {
                Session.Remove(ReceiptSessionKey);
                SuccessMessage.Text = string.Format(CultureInfo.CurrentCulture,
                    "Reservation #{0} was converted to rental #{1}. The pickup inspection was saved.", receipt[0], receipt[1]);
                SuccessPanel.Visible = true;
            }

            _queuePage = RentalPage.ReadNumber(Request.QueryString["page"]);
            _queueSize = RentalPage.ReadQueueSize(Request.QueryString["pageSize"]);
            if (!IsPostBack)
                QueuePageSize.SelectedValue = _queueSize.ToString(CultureInfo.InvariantCulture);

            using (var entries = RentalWorkflowRepository.ReadConfirmedPickups(_queuePage, _queueSize))
            {
                if (entries.Rows.Count == 0 && _queuePage > 1)
                {
                    Response.Redirect(ResolveUrl(RentalPage.Url("VehiclePickup", 1, _queueSize)), false);
                    Context.ApplicationInstance.CompleteRequest();
                    return;
                }

                PickupQueueGrid.DataSource = entries;
                PickupQueueGrid.DataBind();
                if (PickupQueueGrid.HeaderRow != null)
                    PickupQueueGrid.HeaderRow.TableSection = TableRowSection.TableHeader;

                long total = entries.Rows.Count == 0 ? 0 : entries.Rows[0].Field<long>("TotalCount");
                var window = new RentalPage(_queuePage, _queueSize, total);
                QueueRange.Text = total == 0 ? string.Empty : window.Range(total == 1 ? "reservation" : "reservations");
                QueuePages.Window = window;
                QueuePages.PageUrl = page => RentalPage.Url("VehiclePickup", page, _queueSize);
            }

            QueuePanel.Visible = true;
        }

        private static string GetRollbackReason(int errorNumber)
        {
            switch (errorNumber)
            {
                case 51701:
                    return "The reservation could not be found.";
                case 51702:
                    return "Only a confirmed reservation can start a rental.";
                case 51703:
                    return "The vehicle must be active at pickup.";
                case 51704:
                    return "The employee recording the pickup must have the Rental Agent role.";
                case 51705:
                    return "Pickup time must be between reservation creation and the current time.";
                case 51706:
                    return "The reservation holder needs a valid driver’s license at pickup.";
                case 51707:
                    return "The vehicle is already out on a rental.";
                case 51708:
                    return "Another confirmed booking has this vehicle at the pickup time.";
                case 51709:
                    return "The vehicle has maintenance that is incomplete at pickup.";
                case 51710:
                    return "The pickup odometer cannot be lower than the recorded reading.";
                case 51711:
                    return "Enter a fuel level from 0 to 100 percent.";
                case 52302:
                    return "The pickup odometer conflicts with the inspection history.";
                default:
                    return null;
            }
        }

        private void ShowReservationNotFound()
        {
            Response.StatusCode = 404;
            Response.TrySkipIisCustomErrors = true;
            ShowError("The reservation was not found.");
        }

        private void ShowUnconfirmedOutcome()
        {
            ShowError("The pickup result could not be confirmed. Check the reservation status before submitting again.");
        }

        private void ShowError(string message)
        {
            ErrorMessage.Text = message;
            ErrorMessage.Visible = true;
        }
    }
}
