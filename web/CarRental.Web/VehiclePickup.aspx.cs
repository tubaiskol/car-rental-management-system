using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;
using System.Web;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class VehiclePickup : Page
    {
        private const string ViewStateSessionKey = "VehiclePickup.ViewStateKey";
        private const string ReceiptSessionKey = "VehiclePickup.Receipt";
        private const string BatchCancelSessionKey = "VehiclePickup.BatchCancel";

        private static readonly string[] DateTimeFormats =
            { "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd'T'HH:mm:ss" };

        private int? _reservationId;
        private int _queuePage = 1;
        private int _queueSize = 25;
        private string _queueBucket = "all";
        private string _queueSearch = string.Empty;
        private DateTime _now = DateTime.Now;

        private bool CanRecordPickup => Request.IsAuthenticated && User.IsInRole("RENTAL_AGENT");
        protected string SelectedLicenseClass { get; private set; } = string.Empty;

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
                PlannedPickup.Text = reservation.PlannedPickupAt.ToString("dd MMM yyyy, HH:mm", CultureInfo.InvariantCulture);
                PlannedReturn.Text = reservation.PlannedReturnAt.ToString("dd MMM yyyy, HH:mm", CultureInfo.InvariantCulture);
                RecordedOdometer.Text = reservation.CurrentOdometerKm.ToString("N0", CultureInfo.CurrentCulture) + " km";
                BindSelectedLicense(reservation);
                if (!IsPostBack && Session[CreateReservation.PickupNotesSessionKey] is Dictionary<int, string> pickupNotes &&
                    pickupNotes.TryGetValue(reservationId, out var handoverNotes))
                {
                    NotesInput.Text = handoverNotes;
                }

                FormPanel.Visible = true;
                LoadQueue();
                BackToQueueLink.NavigateUrl = BuildQueueUrl(_queuePage, _queueSize, _queueBucket, _queueSearch);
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
                Response.Redirect(ResolveUrl(BuildQueueUrl(_queuePage, _queueSize, _queueBucket, _queueSearch)), false);
                Context.ApplicationInstance.CompleteRequest();
            }
            catch (SqlException exception)
            {
                var reason = GetRollbackReason(exception.Number);
                if (reason != null)
                {
                    RollbackHeading.Text = "Pickup rolled back";
                    RollbackReason.Text = reason;
                    RollbackDetail.Text = "No rental or pickup inspection was saved for this attempt.";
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

        protected static string StatusLabel(object status)
        {
            switch ((status as string)?.Trim().ToUpperInvariant())
            {
                case "ACTIVE": return "Ready for pickup";
                case "OUT_OF_SERVICE": return "Out of service";
                case "RETIRED": return "Retired";
                default: return status as string ?? string.Empty;
            }
        }

        protected static string FormatDateTime(object value)
        {
            return value is DateTime dt ? dt.ToString("dd MMM yyyy, HH:mm", CultureInfo.InvariantCulture) : string.Empty;
        }

        protected string ScheduleLabel(object pickupObj, object returnObj)
        {
            if (!(pickupObj is DateTime pickup)) return string.Empty;
            if (returnObj is DateTime plannedReturn && plannedReturn < _now) return "Window passed";
            if (pickup < _now) return "Overdue";
            if (pickup.Date == _now.Date) return "Today";
            return "Upcoming";
        }

        protected string ScheduleClass(object pickupObj, object returnObj)
        {
            if (!(pickupObj is DateTime pickup)) return string.Empty;
            if (returnObj is DateTime plannedReturn && plannedReturn < _now) return "schedule-expired";
            if (pickup < _now) return "schedule-overdue";
            if (pickup.Date == _now.Date) return "schedule-today";
            return "schedule-upcoming";
        }

        protected void PickupQueueGrid_RowDataBound(object sender, GridViewRowEventArgs e)
        {
            if (e.Row.RowType == DataControlRowType.DataRow && e.Row.DataItem is DataRowView row)
            {
                var pickup = Convert.ToDateTime(row["PlannedPickupAt"], CultureInfo.InvariantCulture);
                if (pickup < _now)
                {
                    e.Row.CssClass = string.IsNullOrEmpty(e.Row.CssClass) ? "pickup-row-overdue" : e.Row.CssClass + " pickup-row-overdue";
                }
            }
        }

        protected void QueueSearchButton_Click(object sender, EventArgs e)
        {
            if (!CanRecordPickup)
            {
                return;
            }

            _queueBucket = ReadBucket(Request.QueryString["bucket"]);
            _queueSize = RentalPage.ReadPageSize(Request.QueryString["pageSize"]);
            var term = QueueSearchInput.Text.Trim();
            if (term.Length > 100) term = term.Substring(0, 100);
            Response.Redirect(ResolveUrl(BuildQueueUrl(1, _queueSize, _queueBucket, term)), false);
            Context.ApplicationInstance.CompleteRequest();
        }

        protected string LicenseLabel(object numberObj, object issueObj, object expiryObj)
        {
            var number = Convert.ToString(numberObj);
            if (string.IsNullOrWhiteSpace(number) || !(issueObj is DateTime issue) || !(expiryObj is DateTime expiry))
            {
                return "Missing";
            }

            var today = _now.Date;
            if (expiry.Date < today) return "Expired";
            if (issue.Date > today) return "Not yet valid";
            return "Valid";
        }

        protected string LicenseClass(object numberObj, object issueObj, object expiryObj)
        {
            switch (LicenseLabel(numberObj, issueObj, expiryObj))
            {
                case "Valid": return "license-valid";
                case "Expired": return "license-expired";
                default: return "license-missing";
            }
        }

        private void BindSelectedLicense(PickupReservation reservation)
        {
            _now = DateTime.Now;
            var label = LicenseLabel(reservation.LicenseNumber, reservation.LicenseIssueDate, reservation.LicenseExpiryDate);
            SelectedLicenseStatus.Text = label;
            SelectedLicenseClass = LicenseClass(reservation.LicenseNumber, reservation.LicenseIssueDate, reservation.LicenseExpiryDate);
            if (label == "Valid")
            {
                SelectedLicenseDetail.Text = string.Format(CultureInfo.InvariantCulture, " {0} (exp. {1:dd MMM yyyy})",
                    reservation.LicenseNumber, reservation.LicenseExpiryDate.Value);
                UpdateLicenseLink.Visible = false;
            }
            else
            {
                SelectedLicenseDetail.Text = label == "Expired" && reservation.LicenseExpiryDate.HasValue
                    ? string.Format(CultureInfo.InvariantCulture, " (expired {0:dd MMM yyyy})", reservation.LicenseExpiryDate.Value)
                    : " (required before pickup)";
                UpdateLicenseLink.NavigateUrl = "~/Customers?id=" + reservation.CustomerId.ToString(CultureInfo.InvariantCulture) + "#customer-editor";
                UpdateLicenseLink.Visible = true;
            }
        }

        protected static string StatusClass(object status)
        {
            switch ((status as string)?.Trim().ToUpperInvariant())
            {
                case "ACTIVE": return "fleet-active";
                case "OUT_OF_SERVICE": return "fleet-out-of-service";
                case "RETIRED": return "fleet-retired";
                default: return string.Empty;
            }
        }

        protected string QueueSelectionUrl(int id)
        {
            return BuildQueueUrl(_queuePage, _queueSize, _queueBucket, _queueSearch)
                + "&id=" + id.ToString(CultureInfo.InvariantCulture) + "#pickup-handover";
        }

        private static string ReadBucket(string value)
        {
            switch ((value ?? string.Empty).Trim().ToLowerInvariant())
            {
                case "overdue": return "overdue";
                case "today": return "today";
                case "upcoming": return "upcoming";
                default: return "all";
            }
        }

        private static string BuildQueueUrl(int page, int size, string bucket, string search)
        {
            var url = RentalPage.Url("VehiclePickup", page, size);
            if (!string.IsNullOrEmpty(bucket) && bucket != "all")
            {
                url += "&bucket=" + HttpUtility.UrlEncode(bucket);
            }

            if (!string.IsNullOrWhiteSpace(search))
            {
                url += "&q=" + HttpUtility.UrlEncode(search.Trim());
            }

            return url;
        }

        protected void BatchCancelConfirmButton_Click(object sender, EventArgs e)
        {
            if (!CanRecordPickup)
            {
                return;
            }

            SuccessPanel.Visible = false;
            RollbackPanel.Visible = false;
            ErrorMessage.Visible = false;

            var rawValues = Request.Form.GetValues("batchCancelIds");
            var selectedIds = new List<int>();
            var seen = new HashSet<int>();
            if (rawValues != null)
            {
                foreach (var raw in rawValues)
                {
                    if (int.TryParse(raw, NumberStyles.None, CultureInfo.InvariantCulture, out var parsed) &&
                        parsed > 0 && seen.Add(parsed))
                    {
                        selectedIds.Add(parsed);
                    }
                }
            }

            if (selectedIds.Count == 0)
            {
                ShowError("Select at least one confirmed reservation to cancel.");
                return;
            }

            try
            {
                var cancelledCount = RentalWorkflowRepository.BatchCancelReservations(selectedIds);
                if (!cancelledCount.HasValue)
                {
                    ShowError("The batch cancellation result could not be confirmed. Refresh the queue and try again.");
                    return;
                }

                Session[BatchCancelSessionKey] = cancelledCount.Value;
                Response.Redirect(ResolveUrl(BuildQueueUrl(1, _queueSize, _queueBucket, _queueSearch)), false);
                Context.ApplicationInstance.CompleteRequest();
            }
            catch (SqlException exception)
            {
                var reason = GetBatchCancelRollbackReason(exception.Number);
                if (reason != null)
                {
                    RollbackHeading.Text = "Batch cancellation rolled back";
                    RollbackReason.Text = reason;
                    RollbackDetail.Text = "No reservations were cancelled for this attempt.";
                    RollbackPanel.Visible = true;
                }
                else
                {
                    System.Diagnostics.Trace.TraceError("Batch reservation cancellation failed. {0}", exception);
                    ShowError("Could not cancel the selected reservations. Please try again.");
                }
            }
        }

        private static string GetBatchCancelRollbackReason(int errorNumber)
        {
            switch (errorNumber)
            {
                case 51501:
                case 51502:
                    return "The reservation selection was invalid.";
                case 51503:
                    return "Select at least one confirmed reservation to cancel.";
                case 51504:
                    return "One or more selected reservations are missing or no longer confirmed.";
                default:
                    return null;
            }
        }

        private void LoadQueue()
        {
            if (!IsPostBack && Session[ReceiptSessionKey] is int[] receipt)
            {
                Session.Remove(ReceiptSessionKey);
                SuccessHeading.Text = "Pickup completed";
                SuccessMessage.Text = string.Format(CultureInfo.CurrentCulture,
                    "Reservation #{0} was converted to rental #{1}. The pickup inspection was saved.", receipt[0], receipt[1]);
                SuccessPanel.Visible = true;
            }
            else if (!IsPostBack && Session[BatchCancelSessionKey] is int cancelledCount)
            {
                Session.Remove(BatchCancelSessionKey);
                SuccessHeading.Text = "Reservations cancelled";
                SuccessMessage.Text = string.Format(CultureInfo.CurrentCulture,
                    cancelledCount == 1
                        ? "1 confirmed reservation was cancelled atomically."
                        : "{0:N0} confirmed reservations were cancelled atomically.",
                    cancelledCount);
                SuccessPanel.Visible = true;
            }

            _now = DateTime.Now;
            _queuePage = RentalPage.ReadNumber(Request.QueryString["page"]);
            _queueSize = RentalPage.ReadPageSize(Request.QueryString["pageSize"]);
            _queueBucket = ReadBucket(Request.QueryString["bucket"]);
            _queueSearch = (Request.QueryString["q"] ?? string.Empty).Trim();
            if (_queueSearch.Length > 100) _queueSearch = _queueSearch.Substring(0, 100);

            if (!IsPostBack)
            {
                QueueSearchInput.Text = _queueSearch;
            }

            ClearQueueSearchLink.Visible = _queueSearch.Length > 0;
            ClearQueueSearchLink.NavigateUrl = BuildQueueUrl(1, _queueSize, _queueBucket, string.Empty);

            var counts = RentalWorkflowRepository.ReadPickupBucketCounts(_now);
            BindBucketLink(AllBucketLink, "All", counts.AllCount, "all");
            BindBucketLink(OverdueBucketLink, "Overdue", counts.OverdueCount, "overdue");
            BindBucketLink(TodayBucketLink, "Today", counts.TodayCount, "today");
            BindBucketLink(UpcomingBucketLink, "Upcoming", counts.UpcomingCount, "upcoming");

            using (var entries = RentalWorkflowRepository.ReadConfirmedPickups(_queuePage, _queueSize, _queueBucket, _queueSearch, _now))
            {
                if (entries.Rows.Count == 0 && _queuePage > 1)
                {
                    Response.Redirect(ResolveUrl(BuildQueueUrl(1, _queueSize, _queueBucket, _queueSearch)), false);
                    Context.ApplicationInstance.CompleteRequest();
                    return;
                }

                PickupQueueGrid.DataSource = entries;
                PickupQueueGrid.DataBind();
                if (PickupQueueGrid.HeaderRow != null)
                    PickupQueueGrid.HeaderRow.TableSection = TableRowSection.TableHeader;

                long total = entries.Rows.Count == 0 ? 0 : entries.Rows[0].Field<long>("TotalCount");
                var window = new RentalPage(_queuePage, _queueSize, total);
                QueuePager.Window = window;
                QueuePager.PageUrl = (page, size) => BuildQueueUrl(page, size, _queueBucket, _queueSearch);
            }

            QueuePanel.Visible = true;
        }

        private void BindBucketLink(HyperLink link, string label, int count, string bucket)
        {
            link.Text = string.Format(CultureInfo.CurrentCulture, "{0} ({1:N0})", label, count);
            link.NavigateUrl = BuildQueueUrl(1, _queueSize, bucket, _queueSearch);
            if (_queueBucket == bucket)
            {
                link.Attributes["aria-current"] = "page";
            }
            else
            {
                link.Attributes.Remove("aria-current");
            }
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
                    return "The reservation holder needs a valid driver\u2019s license at pickup.";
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
