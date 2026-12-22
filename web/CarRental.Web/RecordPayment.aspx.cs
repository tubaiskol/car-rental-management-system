using System;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class RecordPayment : Page
    {
        private const string ViewStateSessionKey = "RecordPayment.ViewStateKey";
        private const string ReceiptSessionKey = "RecordPayment.Receipt";

        private int? _reservationId;
        private int _invoiceNumber;

        private int? _selectedRentalId;
        private int _queuePage;
        private int _queueSize;

        private bool CanRecordPayment => Request.IsAuthenticated && User.IsInRole("BILLING_STAFF");

        protected override void OnInit(EventArgs e)
        {
            if (CanRecordPayment)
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
            PaymentContent.Visible = CanRecordPayment;

            if (!Request.IsAuthenticated)
            {
                Response.Redirect(ResolveUrl("~/Login.aspx"), false);
                Context.ApplicationInstance.CompleteRequest();
                return;
            }

            if (!CanRecordPayment)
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
                    var invoiceNumber = rental.Field<int?>("InvoiceNumber");
                    var total = rental.Field<decimal?>("FinalTotal");
                    if (!invoiceNumber.HasValue || !total.HasValue)
                    {
                        ShowError("Issue a final invoice before recording payment.");
                        LoadQueue();
                        return;
                    }

                    if (!IsPostBack && !rental.IsNull("PaymentID"))
                    {
                        ShowError("This invoice already has a payment.");
                        LoadQueue();
                        return;
                    }

                    _invoiceNumber = invoiceNumber.Value;
                    _reservationId = rental.Field<int>("ReservationID");
                    if (!IsPostBack)
                    {
                        ViewState["AmountDue"] = total.Value;
                    }

                    InvoiceHeading.Text = "Invoice #" + _invoiceNumber.ToString(CultureInfo.CurrentCulture);
                    InvoiceSubtitle.Text = InvoiceHeading.Text;
                    ReservationNumber.Text = _reservationId.Value.ToString(CultureInfo.CurrentCulture);
                    RegistrationPlate.Text = rental.Field<string>("RegistrationPlate");
                    var culture = CultureInfo.CurrentCulture;
                    var displayedAmount = ViewState["AmountDue"] is decimal displayed ? displayed : total.Value;
                    AmountDue.Text = displayedAmount.ToString("N2", culture);
                    PaymentCustomer.Text = rental.Field<string>("CustomerName");
                    InvoiceIssuedAt.Text = rental.Field<DateTime?>("IssuedAt")?.ToString("dd MMM yyyy, HH:mm", CultureInfo.InvariantCulture) ?? "\u2014";
                    FormPanel.Attributes["data-billing-base"] = displayedAmount.ToString("0.00", CultureInfo.InvariantCulture);
                    FormPanel.Attributes["data-billing-culture"] = culture.Name;
                    FormPanel.Attributes["data-billing-decimal"] = culture.NumberFormat.NumberDecimalSeparator;
                }

                _selectedRentalId = rentalId;
                FormPanel.Visible = true;
                LoadQueue();
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not load the payment queue. {0}", exception);
                ShowError("The payment queue could not be loaded. Please try again.");
            }
        }

        protected void PaymentButton_Click(object sender, EventArgs e)
        {
            if (!CanRecordPayment || !FormPanel.Visible || !_reservationId.HasValue)
            {
                return;
            }

            SuccessPanel.Visible = false;
            RollbackPanel.Visible = false;
            ErrorMessage.Visible = false;

            if (!(ViewState["AmountDue"] is decimal amount) || amount <= 0)
            {
                ShowError("A positive final invoice total is required. Refresh the invoice and try again.");
                return;
            }

            var method = MethodInput.SelectedValue;
            decimal? cashReceived = null;
            string authorizationCode = null;
            if (method == "CASH")
            {
                var value = CashInput.Text.Trim();
                if (value.Length > 0)
                {
                    const NumberStyles style = NumberStyles.AllowDecimalPoint;
                    if (!(decimal.TryParse(value, style, CultureInfo.InvariantCulture, out var cash) ||
                          decimal.TryParse(value, style, CultureInfo.CurrentCulture, out cash)) ||
                        cash < 0 || cash > 999999999999999999999.99m || decimal.Round(cash, 2) != cash)
                    {
                        ShowError("Enter a non-negative cash amount with up to 21 whole digits and two decimal places.");
                        return;
                    }

                    cashReceived = cash;
                }
            }
            else if (method == "CARD")
            {
                authorizationCode = AuthorizationInput.Text.Trim();
                if (authorizationCode.Length > 60)
                {
                    ShowError("Enter a simulated authorization code of up to 60 characters.");
                    return;
                }
            }
            else
            {
                ShowError("Select cash or card.");
                return;
            }

            try
            {
                var paymentId = PaymentRepository.Record(_reservationId.Value, amount, method, cashReceived, authorizationCode);
                if (!paymentId.HasValue)
                {
                    ShowUnconfirmedOutcome();
                    return;
                }

                var culture = CultureInfo.CurrentCulture;
                var message = string.Format(culture, "Payment #{0} for invoice #{1}. {2} paid {3:N2}.",
                    paymentId.Value, _invoiceNumber, method == "CASH" ? "Cash" : "Simulated card", amount);
                if (cashReceived.HasValue)
                {
                    message += " Change due " + (cashReceived.Value - amount).ToString("N2", culture) + ".";
                }

                Session[ReceiptSessionKey] = message;
                Response.Redirect(ResolveUrl("~/RecordPayment"), false);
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
                    System.Diagnostics.Trace.TraceError("The payment result could not be confirmed. {0}", exception);
                    ShowUnconfirmedOutcome();
                }
            }
        }

        protected bool IsQueueSelection(int id)
        {
            return _selectedRentalId == id;
        }

        protected static string FormatDateTime(object value)
        {
            return value is DateTime dt ? dt.ToString("dd MMM yyyy, HH:mm", CultureInfo.InvariantCulture) : string.Empty;
        }

        protected string QueueSelectionUrl(int id)
        {
            return RentalPage.Url(nameof(RecordPayment), _queuePage, _queueSize)
                + "&id=" + id.ToString(CultureInfo.InvariantCulture) + "#payment-form";
        }

        protected void QueuePageSize_Changed(object sender, EventArgs e)
        {
            if (QueuePanel.Visible && Request.Form["__EVENTTARGET"] == QueuePageSize.UniqueID)
            {
                int size = RentalPage.ReadQueueSize(QueuePageSize.SelectedValue);
                Response.Redirect(ResolveUrl(RentalPage.Url(nameof(RecordPayment), 1, size)), false);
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
            {
                QueuePageSize.SelectedValue = _queueSize.ToString(CultureInfo.InvariantCulture);
            }

            using (var entries = PaymentRepository.ReadUnpaidInvoices(_queuePage, _queueSize))
            {
                if (entries.Rows.Count == 0 && _queuePage > 1)
                {
                    Response.Redirect(ResolveUrl(RentalPage.Url(nameof(RecordPayment), 1, _queueSize)), false);
                    Context.ApplicationInstance.CompleteRequest();
                    return;
                }

                PaymentQueueGrid.DataSource = entries;
                PaymentQueueGrid.DataBind();
                if (PaymentQueueGrid.HeaderRow != null)
                {
                    PaymentQueueGrid.HeaderRow.TableSection = TableRowSection.TableHeader;
                }

                long total = entries.Rows.Count == 0 ? 0 : entries.Rows[0].Field<long>("TotalCount");
                var page = new RentalPage(_queuePage, _queueSize, total);
                UnpaidCountBadge.Text = string.Format(CultureInfo.GetCultureInfo("en-US"),
                    "{0:N0} {1}", total, total == 1 ? "Unpaid Invoice" : "Unpaid Invoices");
                QueueRange.Text = total == 0 ? string.Empty : page.Range(total == 1 ? "unpaid invoice" : "unpaid invoices");
                QueuePages.Window = page;
                QueuePages.PageUrl = number => RentalPage.Url(nameof(RecordPayment), number, _queueSize);
            }

            QueuePanel.Visible = true;
        }

        private static string GetRollbackReason(int errorNumber)
        {
            switch (errorNumber)
            {
                case 51401:
                    return "Select cash or card.";
                case 51402:
                    return "Issue a final invoice before recording payment.";
                case 51403:
                    return "The payment must equal the final invoice total. Refresh the invoice before trying again.";
                case 51404:
                    return "This invoice already has a payment.";
                case 51405:
                    return "Enter enough cash to cover the full invoice total.";
                case 51406:
                    return "Enter a simulated card authorization code.";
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
            ShowError("The payment result could not be confirmed. Check whether it was recorded before submitting again.");
        }

        private void ShowError(string message)
        {
            ErrorMessage.Text = message;
            ErrorMessage.Visible = true;
        }
    }
}
