using System;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class IssueInvoice : Page
    {
        private const string ViewStateSessionKey = "IssueInvoice.ViewStateKey";
        private const string ReceiptSessionKey = "IssueInvoice.Receipt";

        private int? _rentalId;
        private int _queuePage;
        private int _queueSize;

        private bool CanIssueInvoice => Request.IsAuthenticated && User.IsInRole("BILLING_STAFF");

        protected override void OnInit(EventArgs e)
        {
            if (CanIssueInvoice)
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
            InvoiceContent.Visible = CanIssueInvoice;

            if (!Request.IsAuthenticated)
            {
                Response.Redirect(ResolveUrl("~/Login.aspx"), false);
                Context.ApplicationInstance.CompleteRequest();
                return;
            }

            if (!CanIssueInvoice)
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

                using (var rentals = InvoiceRepository.FindRental(rentalId))
                {
                    if (rentals.Rows.Count == 0)
                    {
                        ShowRentalNotFound();
                        return;
                    }

                    var rental = rentals.Rows[0];
                    if (!IsPostBack && !rental.IsNull("InvoiceNumber"))
                    {
                        ShowError("An invoice already exists for this rental.");
                        LoadQueue();
                        return;
                    }

                    _rentalId = rentalId;
                    RentalHeading.Text = "Rental #" + rentalId.ToString(CultureInfo.CurrentCulture);
                    ReservationNumber.Text = rental.Field<int>("ReservationID").ToString(CultureInfo.CurrentCulture);
                    RegistrationPlate.Text = rental.Field<string>("RegistrationPlate");
                    ReturnedAt.Text = rental.Field<DateTime>("ActualReturnAt").ToString("dd MMM yyyy, HH:mm", CultureInfo.InvariantCulture);
                }

                FormPanel.Visible = true;
                LoadQueue();
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not load the invoice queue. {0}", exception);
                ShowError("The invoice queue could not be loaded. Please try again.");
            }
        }

        protected void IssueButton_Click(object sender, EventArgs e)
        {
            if (!CanIssueInvoice || !FormPanel.Visible || !_rentalId.HasValue)
            {
                return;
            }

            SuccessPanel.Visible = false;
            RollbackPanel.Visible = false;
            ErrorMessage.Visible = false;

            if (!TryReadRefuelingCost(RefuelingInput.Text, out var refuelingCost))
            {
                ShowError("Enter a refueling cost from 0 to 9,999,999,999.99 with up to two decimal places.");
                return;
            }

            try
            {
                var invoiceNumber = InvoiceRepository.IssueInvoice(_rentalId.Value, refuelingCost);
                if (!invoiceNumber.HasValue)
                {
                    ShowUnconfirmedOutcome();
                    return;
                }

                Session[ReceiptSessionKey] = new[] { _rentalId.Value, invoiceNumber.Value };
                Response.Redirect(ResolveUrl("~/IssueInvoice"), false);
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
                    System.Diagnostics.Trace.TraceError("The invoice result could not be confirmed. {0}", exception);
                    ShowUnconfirmedOutcome();
                }
            }
        }

        private static bool TryReadRefuelingCost(string value, out decimal? refuelingCost)
        {
            refuelingCost = null;
            var costText = value.Trim();
            if (costText.Length == 0)
            {
                return true;
            }

            if (!decimal.TryParse(costText, NumberStyles.AllowDecimalPoint, CultureInfo.InvariantCulture, out var cost) ||
                cost < 0 || cost > 9999999999.99m || decimal.Round(cost, 2) != cost)
            {
                return false;
            }

            refuelingCost = cost;
            return true;
        }

        protected override void OnPreRender(EventArgs e)
        {
            if (FormPanel.Visible && _rentalId.HasValue && !Response.IsRequestBeingRedirected)
            {
                try
                {
                    BindInvoicePreview(_rentalId.Value);
                }
                catch (SqlException exception)
                {
                    System.Diagnostics.Trace.TraceError("Could not load the invoice preview. {0}", exception);
                }
            }

            base.OnPreRender(e);
        }

        private void BindInvoicePreview(int rentalId)
        {
            using (var preview = InvoiceRepository.ReadInvoicePreview(rentalId))
            {
                if (preview.Rows.Count != 1)
                {
                    return;
                }

                var row = preview.Rows[0];
                var culture = CultureInfo.CurrentCulture;
                SelectedVehicle.Text = row.Field<string>("VehicleName");
                InvoiceCustomer.Text = row.Field<string>("CustomerName");
                ActualPickup.Text = row.Field<DateTime>("ActualPickupAt").ToString("dd MMM yyyy, HH:mm", CultureInfo.InvariantCulture);
                DistanceDriven.Text = row.Field<int?>("DistanceDrivenKm")?.ToString("N0", culture) ?? "\u2014";
                var fuelDifference = row.Field<decimal?>("FuelDifference");
                FuelDifference.Text = fuelDifference?.ToString("+0.00;-0.00;0.00", culture) ?? "\u2014";
                var baseRental = row.Field<decimal>("BaseRentalTotal");
                var serviceTotal = row.Field<decimal>("ServiceTotal");
                bool hasShortfall = fuelDifference < 0;
                BaseRentalTotal.Text = baseRental.ToString("N2", culture);
                ServiceTotal.Text = serviceTotal.ToString("N2", culture);
                var subtotal = baseRental + serviceTotal;
                if (TryReadRefuelingCost(RefuelingInput.Text, out var fee) && (fee.GetValueOrDefault() == 0 || hasShortfall))
                {
                    GrandTotal.Text = (subtotal + fee.GetValueOrDefault()).ToString("N2", culture);
                }

                FormPanel.Attributes["data-billing-base"] = subtotal.ToString("0.00", CultureInfo.InvariantCulture);
                FormPanel.Attributes["data-billing-culture"] = culture.Name;
                FormPanel.Attributes["data-billing-decimal"] = culture.NumberFormat.NumberDecimalSeparator;
                FormPanel.Attributes["data-fuel-shortfall"] = hasShortfall ? "true" : "false";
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
            return RentalPage.Url(nameof(IssueInvoice), _queuePage, _queueSize)
                + "&id=" + id.ToString(CultureInfo.InvariantCulture) + "#invoice-form";
        }

        protected void QueuePageSize_Changed(object sender, EventArgs e)
        {
            if (QueuePanel.Visible && Request.Form["__EVENTTARGET"] == QueuePageSize.UniqueID)
            {
                int size = RentalPage.ReadQueueSize(QueuePageSize.SelectedValue);
                Response.Redirect(ResolveUrl(RentalPage.Url(nameof(IssueInvoice), 1, size)), false);
                Context.ApplicationInstance.CompleteRequest();
            }
        }

        private void LoadQueue()
        {
            if (!IsPostBack && Session[ReceiptSessionKey] is int[] receipt)
            {
                Session.Remove(ReceiptSessionKey);
                var culture = CultureInfo.CurrentCulture;
                SuccessMessage.Text = string.Format(culture, "Invoice #{0} for rental #{1}.", receipt[1], receipt[0]);
                PaymentLink.NavigateUrl = "~/RecordPayment?id=" + receipt[0].ToString(CultureInfo.InvariantCulture);
                SuccessPanel.Visible = true;

                using (var rental = InvoiceRepository.FindRental(receipt[0]))
                {
                    if (rental.Rows.Count == 1 && rental.Rows[0].Field<int?>("InvoiceNumber") == receipt[1] &&
                        rental.Rows[0].Field<decimal?>("FinalTotal") is decimal total)
                    {
                        SuccessMessage.Text += " Total " + total.ToString("N2", culture) + ".";
                    }
                }
            }

            _queuePage = RentalPage.ReadNumber(Request.QueryString["page"]);
            _queueSize = RentalPage.ReadQueueSize(Request.QueryString["pageSize"]);
            if (!IsPostBack)
            {
                QueuePageSize.SelectedValue = _queueSize.ToString(CultureInfo.InvariantCulture);
            }

            using (var entries = InvoiceRepository.ReadUninvoicedRentals(_queuePage, _queueSize))
            {
                if (entries.Rows.Count == 0 && _queuePage > 1)
                {
                    Response.Redirect(ResolveUrl(RentalPage.Url(nameof(IssueInvoice), 1, _queueSize)), false);
                    Context.ApplicationInstance.CompleteRequest();
                    return;
                }

                InvoiceQueueGrid.DataSource = entries;
                InvoiceQueueGrid.DataBind();
                if (InvoiceQueueGrid.HeaderRow != null)
                {
                    InvoiceQueueGrid.HeaderRow.TableSection = TableRowSection.TableHeader;
                }

                long total = entries.Rows.Count == 0 ? 0 : entries.Rows[0].Field<long>("TotalCount");
                var page = new RentalPage(_queuePage, _queueSize, total);
                QueueRange.Text = total == 0 ? string.Empty : page.Range(total == 1 ? "rental" : "rentals");
                QueuePages.Window = page;
                QueuePages.PageUrl = number => RentalPage.Url(nameof(IssueInvoice), number, _queueSize);
            }

            QueuePanel.Visible = true;
        }

        private static string GetRollbackReason(int errorNumber)
        {
            switch (errorNumber)
            {
                case 51301:
                    return "The rental could not be found.";
                case 51302:
                    return "Complete the vehicle return before issuing an invoice.";
                case 51303:
                    return "An invoice already exists for this rental.";
                case 51304:
                    return "Both inspections are required to issue an invoice.";
                case 51305:
                    return "The actual refueling cost cannot be negative.";
                case 51306:
                    return "A refueling charge requires a documented fuel shortfall.";
                default:
                    return null;
            }
        }

        private void ShowRentalNotFound()
        {
            Response.StatusCode = 404;
            Response.TrySkipIisCustomErrors = true;
            ShowError("The returned rental was not found.");
        }

        private void ShowUnconfirmedOutcome()
        {
            ShowError("The invoice result could not be confirmed. Check whether an invoice exists before submitting again.");
        }

        private void ShowError(string message)
        {
            ErrorMessage.Text = message;
            ErrorMessage.Visible = true;
        }
    }
}
