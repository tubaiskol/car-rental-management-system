using System;
using System.Data.SqlClient;
using System.Globalization;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class PricingPlans : Page
    {
        private const string DateFormat = "yyyy-MM-dd";
        private const string ViewStateSessionKey = "PricingPlans.ViewStateKey";
        private const string StatusSessionKey = "PricingPlans.Status";

        private int? _planId;
        private PricingPlanDetails _existingPlan;

        private bool CanManagePricing => Request.IsAuthenticated && User.IsInRole("BRANCH_ADMINISTRATOR");

        protected override void OnInit(EventArgs e)
        {
            if (CanManagePricing)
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
            PricingContent.Visible = CanManagePricing;

            if (!Request.IsAuthenticated)
            {
                Response.Redirect(ResolveUrl("~/Login.aspx"), false);
                Context.ApplicationInstance.CompleteRequest();
                return;
            }

            if (!CanManagePricing)
            {
                Response.StatusCode = 403;
                Response.TrySkipIisCustomErrors = true;
                AccessDenied.Visible = true;
                return;
            }

            var mode = Request.QueryString["mode"];
            var planIdText = Request.QueryString["id"];
            try
            {
                LoadList();
                if (planIdText == null)
                {
                    ShowNewPlanForm();
                    return;
                }

                if (!int.TryParse(planIdText, NumberStyles.None, CultureInfo.InvariantCulture, out var planId) || planId <= 0)
                {
                    ShowPlanNotFound();
                    return;
                }

                _existingPlan = PricingPlanRepository.Find(planId);
                if (_existingPlan == null)
                {
                    ShowPlanNotFound();
                    return;
                }

                _planId = planId;
                var planUrl = "~/PricingPlans?id=" + planId.ToString(CultureInfo.InvariantCulture);
                if (mode == "delete")
                {
                    PlanToDelete.Text = string.Format(CultureInfo.InvariantCulture, "plan #{0} for {1} starting {2:dd MMM yyyy}",
                        planId, _existingPlan.CategoryName, _existingPlan.StartDate);
                    CancelDeleteLink.NavigateUrl = planUrl + "#pricing-editor";
                    DeletePanel.Visible = true;
                }
                else
                {
                    ShowEditPlanForm(planId, planUrl);
                }
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not read the pricing plan directory. {0}", exception);
                ShowError("The pricing plan directory could not be loaded. Please try again.");
            }
        }

        protected static string FormatDate(object value)
        {
            return value is DateTime dt ? dt.ToString("dd MMM yyyy", CultureInfo.InvariantCulture) : string.Empty;
        }

        protected void SaveButton_Click(object sender, EventArgs e)
        {
            if (!CanManagePricing || !EditorPanel.Visible || !TryReadEditor(out var details))
            {
                return;
            }

            var isUpdate = _planId.HasValue;
            SavePlan(isUpdate ? "UPDATE" : "CREATE", details,
                isUpdate ? "Pricing plan #{0} updated." : "Pricing plan #{0} added.");
        }

        protected void ConfirmDeleteButton_Click(object sender, EventArgs e)
        {
            if (CanManagePricing && DeletePanel.Visible && _planId.HasValue)
            {
                SavePlan("DELETE", null, "Pricing plan #{0} deleted.");
            }
        }

        private void LoadList()
        {
            using (var plans = PricingPlanRepository.ReadAll())
            {
                PricingGrid.DataSource = plans;
                PricingGrid.DataBind();
                if (PricingGrid.HeaderRow != null)
                {
                    PricingGrid.HeaderRow.TableSection = TableRowSection.TableHeader;
                }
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

        private void ShowNewPlanForm()
        {
            if (!IsPostBack)
            {
                using (var categories = VehicleCategoryRepository.ReadAll())
                {
                    CategoryInput.DataSource = categories;
                    CategoryInput.DataBind();
                }
            }

            EditorHeading.Text = "Add pricing plan";
            CategoryPicker.Visible = true;
            ClosePreviousOption.Visible = true;
            EditorPanel.Visible = true;
        }

        private void ShowEditPlanForm(int planId, string planUrl)
        {
            EditorHeading.Text = "Edit pricing plan #" + planId.ToString(CultureInfo.CurrentCulture);
            CategoryName.Text = _existingPlan.CategoryName;
            FixedCategory.Visible = true;
            DeleteLink.NavigateUrl = planUrl + "&mode=delete#pricing-editor";
            DeleteLink.Visible = true;
            if (!IsPostBack)
            {
                var invariant = CultureInfo.InvariantCulture;
                RateInput.Text = _existingPlan.DailyRate.ToString("0.00", invariant);
                StartDateInput.Text = _existingPlan.StartDate.ToString(DateFormat, invariant);
                EndDateInput.Text = _existingPlan.EndDate?.ToString(DateFormat, invariant);
            }

            EditorPanel.Visible = true;
        }

        private bool TryReadEditor(out PricingPlanDetails details)
        {
            details = null;
            var invariant = CultureInfo.InvariantCulture;
            int categoryId;
            if (_existingPlan != null)
            {
                categoryId = _existingPlan.CategoryId;
            }
            else if (!int.TryParse(CategoryInput.SelectedValue, NumberStyles.None, invariant, out categoryId) || categoryId <= 0)
            {
                ShowError("Choose a vehicle category.");
                return false;
            }

            if (!decimal.TryParse(RateInput.Text.Trim(), NumberStyles.AllowDecimalPoint, invariant, out var rate) ||
                rate <= 0 || rate > 9999999999.99m || decimal.Round(rate, 2) != rate)
            {
                ShowError("Enter a daily rate from 0.01 to 9,999,999,999.99 with up to two decimal places.");
                return false;
            }

            if (!DateTime.TryParseExact(StartDateInput.Text, DateFormat, invariant, DateTimeStyles.None, out var startDate))
            {
                ShowError("Enter a valid start date.");
                return false;
            }

            DateTime? endDate = null;
            if (!string.IsNullOrEmpty(EndDateInput.Text))
            {
                if (!DateTime.TryParseExact(EndDateInput.Text, DateFormat, invariant, DateTimeStyles.None, out var end) || end <= startDate)
                {
                    ShowError("Enter an end date later than the start date or leave it blank.");
                    return false;
                }

                endDate = end;
            }

            details = new PricingPlanDetails
            {
                CategoryId = categoryId,
                DailyRate = rate,
                StartDate = startDate,
                EndDate = endDate,
                ClosePreviousOpenPlan = !_planId.HasValue && ClosePreviousInput.Checked
            };
            return true;
        }

        private void SavePlan(string operation, PricingPlanDetails details, string statusFormat)
        {
            try
            {
                var savedId = PricingPlanRepository.Save(operation, _planId, details);
                Session[StatusSessionKey] = string.Format(CultureInfo.CurrentCulture, statusFormat, savedId);
                Response.Redirect(ResolveUrl("~/PricingPlans"), false);
                Context.ApplicationInstance.CompleteRequest();
            }
            catch (SqlException exception)
            {
                switch (exception.Number)
                {
                    case 51803:
                        ShowPlanNotFound();
                        break;
                    case 51804:
                        ShowError("A pricing plan stays in its original category.");
                        break;
                    case 51805:
                        ShowError("The vehicle category was not found. Choose an existing category.");
                        break;
                    case 51806:
                    case 547 when operation == "DELETE":
                        ShowError("A pricing plan used in a reservation cannot be deleted.");
                        break;
                    case 51807:
                        ShowError("Enter a positive daily rate and a valid pricing period.");
                        break;
                    case 51808:
                        ShowError("This change would exclude a pickup date from an existing reservation.");
                        break;
                    case 51809:
                    case 52301:
                        ShowError("The pricing period overlaps another plan for this vehicle category.");
                        break;
                    default:
                        System.Diagnostics.Trace.TraceError("Could not save the pricing plan. {0}", exception);
                        ShowError("The pricing plan change could not be saved. Please try again.");
                        break;
                }
            }
        }

        private void ShowPlanNotFound()
        {
            Response.StatusCode = 404;
            Response.TrySkipIisCustomErrors = true;
            ShowError("The pricing plan was not found.");
        }

        private void ShowError(string message)
        {
            ErrorMessage.Text = message;
            ErrorMessage.Visible = true;
        }
    }
}
