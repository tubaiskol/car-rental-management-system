using System;
using System.ComponentModel.DataAnnotations;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;
using System.Linq;
using System.Web;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class Customers : Page
    {
        private const string ViewStateSessionKey = "Customers.ViewStateKey";
        private const string StatusSessionKey = "Customers.Status";

        private int? _customerId;
        private CustomerDetails _existingCustomer;
        private int _pageNumber = 1;
        private int _pageSize = 25;
        private string _searchQuery = string.Empty;

        private bool CanManageCustomers => Request.IsAuthenticated && User.IsInRole("RENTAL_AGENT");
        protected bool HasOpenPanel => EditorPanel.Visible || DeletePanel.Visible;

        protected override void OnInit(EventArgs e)
        {
            if (CanManageCustomers)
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
            CustomersContent.Visible = CanManageCustomers;

            if (!Request.IsAuthenticated)
            {
                Response.Redirect(ResolveUrl("~/Login.aspx"), false);
                Context.ApplicationInstance.CompleteRequest();
                return;
            }

            if (!CanManageCustomers)
            {
                Response.StatusCode = 403;
                Response.TrySkipIisCustomErrors = true;
                AccessDenied.Visible = true;
                return;
            }

            var mode = Request.QueryString["mode"];
            var customerIdText = Request.QueryString["id"];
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
            AddCustomerLink.NavigateUrl = BuildListUrl(_pageNumber, _pageSize, _searchQuery) + "&mode=new#customer-editor";
            CancelEditLink.NavigateUrl = BuildListUrl(_pageNumber, _pageSize, _searchQuery);

            try
            {
                LoadList();
                if (Response.IsRequestBeingRedirected)
                {
                    return;
                }

                if (customerIdText == null)
                {
                    if (mode == "new")
                    {
                        EditorHeading.Text = "Add customer";
                        DeleteSection.Visible = false;
                        EditorPanel.Visible = true;
                    }

                    return;
                }

                if (!int.TryParse(customerIdText, NumberStyles.None, CultureInfo.InvariantCulture, out var customerId) ||
                    customerId <= 0)
                {
                    ShowCustomerNotFound();
                    return;
                }

                _existingCustomer = CustomerRepository.Find(customerId);
                if (_existingCustomer == null)
                {
                    ShowCustomerNotFound();
                    return;
                }

                _customerId = customerId;
                var customerDisplay = FormatCustomerLabel(_existingCustomer, customerId);
                var customerUrl = GetCustomerUrl(customerId);
                if (mode == "delete")
                {
                    DeleteCustomerName.Text = customerDisplay;
                    CancelDeleteLink.NavigateUrl = customerUrl;
                    DeletePanel.Visible = true;
                    return;
                }

                EditorHeading.Text = "Edit customer #" + customerId.ToString(CultureInfo.CurrentCulture);
                DeleteLink.NavigateUrl = GetCustomerUrl(customerId, true);
                ModalDeleteCustomerName.Text = customerDisplay;
                DeleteSection.Visible = true;
                if (!IsPostBack)
                {
                    PopulateEditor(_existingCustomer);
                }

                EditorPanel.Visible = true;
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not read the customer directory. {0}", exception);
                ShowError("The customer directory could not be loaded. Please try again.");
            }
        }

        protected void SearchButton_Click(object sender, EventArgs e)
        {
            if (!CanManageCustomers)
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
            if (!CanManageCustomers || !EditorPanel.Visible || !TryReadEditor(out var details))
            {
                return;
            }

            var isUpdate = _customerId.HasValue;
            SaveCustomer(isUpdate ? "UPDATE" : "CREATE", details,
                isUpdate ? "Customer #{0} updated." : "Customer #{0} added.");
        }

        protected void ConfirmDeleteButton_Click(object sender, EventArgs e)
        {
            if (CanManageCustomers && _customerId.HasValue && (DeletePanel.Visible || (EditorPanel.Visible && DeleteSection.Visible)))
            {
                SaveCustomer("DELETE", null, "Customer #{0} deleted.");
            }
        }

        protected string GetCustomerUrl(int customerId, bool delete = false)
        {
            return BuildListUrl(_pageNumber, _pageSize, _searchQuery) + "&id=" + customerId.ToString(CultureInfo.InvariantCulture)
                + (delete ? "&mode=delete" : string.Empty) + "#customer-editor";
        }

        private static string BuildListUrl(int page, int pageSize, string search)
        {
            var baseUrl = RentalPage.Url("Customers", page, pageSize);
            return string.IsNullOrWhiteSpace(search)
                ? baseUrl
                : baseUrl + "&q=" + HttpUtility.UrlEncode(search.Trim());
        }

        private static string FormatCustomerLabel(CustomerDetails customer, int customerId)
        {
            if (customer == null)
            {
                return "this customer";
            }

            return string.Format(CultureInfo.CurrentCulture, "{0} {1}",
                customer.FirstName, customer.LastName);
        }

        private void LoadList()
        {
            using (var customers = CustomerRepository.ReadPage(_pageNumber, _pageSize, _searchQuery))
            {
                if (customers.Rows.Count == 0 && _pageNumber > 1)
                {
                    Response.Redirect(ResolveUrl(BuildListUrl(1, _pageSize, _searchQuery)), false);
                    Context.ApplicationInstance.CompleteRequest();
                    return;
                }

                CustomerGrid.DataSource = customers;
                CustomerGrid.DataBind();
                if (CustomerGrid.HeaderRow != null)
                {
                    CustomerGrid.HeaderRow.TableSection = TableRowSection.TableHeader;
                }

                long count = customers.Rows.Count == 0 ? 0 : customers.Rows[0].Field<long>("TotalCount");
                var window = new RentalPage(_pageNumber, _pageSize, count);
                CustomerPager.Window = window;
                CustomerPager.PageUrl = (page, size) => BuildListUrl(page, size, _searchQuery);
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

        private void PopulateEditor(CustomerDetails customer)
        {
            FirstNameInput.Text = customer.FirstName;
            LastNameInput.Text = customer.LastName;
            EmailInput.Text = customer.Email;
            PhonesInput.Text = customer.PhoneNumbers;
            LicenseInput.Text = customer.LicenseNumber;
            IssueDateInput.Text = customer.LicenseIssueDate?.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
            ExpiryDateInput.Text = customer.LicenseExpiryDate?.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        }

        private bool TryReadEditor(out CustomerDetails details)
        {
            details = null;
            var firstName = FirstNameInput.Text.Trim();
            var lastName = LastNameInput.Text.Trim();
            var email = EmailInput.Text.Trim();
            if (firstName.Length == 0 || firstName.Length > 60 || lastName.Length == 0 || lastName.Length > 60)
            {
                ShowError("Enter a first and last name with up to 60 characters each.");
                return false;
            }

            if (email.Length == 0 || email.Length > 254 || !new EmailAddressAttribute().IsValid(email))
            {
                ShowError("Enter a valid email address with up to 254 characters.");
                return false;
            }

            var phones = PhonesInput.Text.Trim();
            if (_existingCustomer != null && phones == (_existingCustomer.PhoneNumbers ?? string.Empty))
            {
                // P1 keeps the current phone set when this parameter is NULL.
                phones = null;
            }
            else if (phones.Length > 1000 || phones.Split(',').Any(phone => phone.Trim().Length > 25))
            {
                ShowError("Use up to 25 characters per phone number and up to 1,000 characters in total.");
                return false;
            }

            var license = LicenseInput.Text.Trim();
            DateTime? issueDate = null;
            DateTime? expiryDate = null;
            if (license.Length != 0 || IssueDateInput.Text.Length != 0 || ExpiryDateInput.Text.Length != 0)
            {
                if (license.Length == 0 || license.Length > 40 ||
                    !DateTime.TryParseExact(IssueDateInput.Text, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var issued) ||
                    !DateTime.TryParseExact(ExpiryDateInput.Text, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var expires) ||
                    expires <= issued)
                {
                    ShowError("Enter a license number of up to 40 characters, an issue date and a later expiry date.");
                    return false;
                }

                issueDate = issued;
                expiryDate = expires;
            }

            details = new CustomerDetails
            {
                FirstName = firstName,
                LastName = lastName,
                Email = email,
                PhoneNumbers = phones,
                LicenseNumber = license.Length == 0 ? null : license,
                LicenseIssueDate = issueDate,
                LicenseExpiryDate = expiryDate
            };
            return true;
        }

        private void SaveCustomer(string operation, CustomerDetails details, string statusFormat)
        {
            try
            {
                var savedId = CustomerRepository.Save(operation, _customerId, details);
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
                    case 51002:
                        ShowError(string.Format(CultureInfo.CurrentCulture,
                            "Cannot delete {0} because this customer has existing reservation history.",
                            FormatCustomerLabel(_existingCustomer, _customerId ?? 0)));
                        break;
                    case 51003:
                        ShowCustomerNotFound();
                        break;
                    case 51004:
                        ShowError("First name, last name and email are required.");
                        break;
                    case 51006:
                        ShowError("Each phone number must be at most 25 characters.");
                        break;
                    case 51007:
                        ShowError("Enter a license number, an issue date and a later expiry date.");
                        break;
                    case 2601:
                    case 2627:
                        ShowError("That license number is already registered to another customer.");
                        break;
                    case 547:
                        ShowError(operation == "DELETE"
                            ? string.Format(CultureInfo.CurrentCulture,
                                "Cannot delete {0} because related records (such as reservations or rentals) still reference this customer.",
                                FormatCustomerLabel(_existingCustomer, _customerId ?? 0))
                            : "This change conflicts with a database rule or a related record.");
                        break;
                    default:
                        System.Diagnostics.Trace.TraceError("Could not save the customer. {0}", exception);
                        ShowError("The change could not be saved. Please try again.");
                        break;
                }
            }
        }

        private void ShowCustomerNotFound()
        {
            Response.StatusCode = 404;
            Response.TrySkipIisCustomErrors = true;
            ShowError("The customer was not found. Return to the customer list and try again.");
        }

        private void ShowError(string message)
        {
            ErrorMessage.Text = message;
            ErrorMessage.Visible = true;
        }
    }
}
