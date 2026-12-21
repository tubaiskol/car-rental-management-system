using System;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;
using System.Linq;
using System.Web;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class VehicleSearch : Page
    {
        private const int PageSize = 10;

        private static readonly string[] DateTimeFormats =
            { "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd'T'HH:mm:ss" };

        private bool CanSearch => Request.IsAuthenticated && User.IsInRole("RENTAL_AGENT");

        private int CurrentPage
        {
            get { return (int?)ViewState[nameof(CurrentPage)] ?? 1; }
            set { ViewState[nameof(CurrentPage)] = value; }
        }

        protected override void OnInit(EventArgs e)
        {
            base.OnInit(e);
            SearchPages.PageRequested += RunSearch;
        }

        protected void SortInput_Changed(object sender, EventArgs e)
        {
            if (!string.IsNullOrEmpty(PickupInput.Text) && !string.IsNullOrEmpty(ReturnInput.Text))
            {
                var target = Request.Form["__EVENTTARGET"];
                if (target == SortInput.UniqueID)
                    RunSearch(1);
            }
        }

        protected void Page_Load(object sender, EventArgs e)
        {
            Response.Cache.SetNoStore();
            SearchPanel.Visible = CanSearch;

            if (!Request.IsAuthenticated)
            {
                Response.Redirect(ResolveUrl("~/Login.aspx"), false);
                Context.ApplicationInstance.CompleteRequest();
                return;
            }

            if (!CanSearch)
            {
                Response.StatusCode = 403;
                Response.TrySkipIisCustomErrors = true;
                AccessDenied.Visible = true;
                return;
            }

            if (!IsPostBack)
            {
                try
                {
                    using (var categories = VehicleCategoryRepository.ReadAll())
                    {
                        CategoryInput.DataSource = categories;
                        CategoryInput.DataBind();
                    }
                }
                catch (SqlException exception)
                {
                    System.Diagnostics.Trace.TraceError("Could not load vehicle categories. {0}", exception);
                    ShowError("Vehicle categories could not be loaded. You can search across all categories or refresh to try again.");
                }
            }
        }

        protected void SearchButton_Click(object sender, EventArgs e)
        {
            RunSearch(1);
        }

        protected void PreviousPageButton_Click(object sender, EventArgs e)
        {
            RunSearch(Math.Max(1, CurrentPage - 1));
        }

        protected void NextPageButton_Click(object sender, EventArgs e)
        {
            RunSearch(CurrentPage + 1);
        }

        private void RunSearch(int pageNumber)
        {
            if (!CanSearch)
            {
                return;
            }

            SearchError.Visible = false;
            ResultsPanel.Visible = false;

            if (!TryReadCriteria(out var criteria))
            {
                return;
            }

            var formValues = new[]
            {
                PickupInput.Text, ReturnInput.Text, CategoryInput.SelectedValue,
                SearchTextInput.Text.Trim(), MaxRateInput.Text, SortInput.SelectedValue
            };
            var appliedFilters = ViewState["AppliedFilters"] as string[];
            if (pageNumber > 1 && (appliedFilters == null || !formValues.SequenceEqual(appliedFilters)))
            {
                pageNumber = 1;
            }

            try
            {
                using (var results = VehicleSearchRepository.Search(criteria, pageNumber, PageSize))
                {
                    if (results.Rows.Count == 0 && pageNumber > 1)
                    {
                        // P7 returns the total on result rows, so retry from page one if availability has changed.
                        using (var firstPage = VehicleSearchRepository.Search(criteria, 1, PageSize))
                        {
                            ShowResults(firstPage, 1);
                        }
                    }
                    else
                    {
                        ShowResults(results, pageNumber);
                    }
                }

                ViewState["AppliedFilters"] = formValues;
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Vehicle search failed. {0}", exception);
                switch (exception.Number)
                {
                    case 51601:
                        ShowError("Enter a pickup time followed by a later return time.");
                        break;
                    case 51604:
                        ShowError("The maximum daily rate cannot be negative.");
                        break;
                    default:
                        ShowError("Vehicle search is temporarily unavailable. Please try again.");
                        break;
                }
            }
        }

        private bool TryReadCriteria(out VehicleSearchCriteria criteria)
        {
            criteria = null;
            var invariant = CultureInfo.InvariantCulture;
            if (!DateTime.TryParseExact(PickupInput.Text, DateTimeFormats, invariant, DateTimeStyles.None, out var pickupAt) ||
                !DateTime.TryParseExact(ReturnInput.Text, DateTimeFormats, invariant, DateTimeStyles.None, out var returnAt) ||
                returnAt <= pickupAt)
            {
                ShowError("Enter a pickup time followed by a later return time.");
                return false;
            }

            var searchText = SearchTextInput.Text.Trim();
            if (searchText.Length > 100)
            {
                ShowError("Enter no more than 100 characters for the make, model or plate.");
                return false;
            }

            decimal? maxDailyRate = null;
            var rateText = MaxRateInput.Text.Trim();
            if (rateText.Length != 0)
            {
                if (!decimal.TryParse(rateText, NumberStyles.AllowDecimalPoint, invariant, out var rate) ||
                    rate > 9999999999.99m || decimal.Round(rate, 2) != rate)
                {
                    ShowError("Enter a maximum daily rate from 0 to 9,999,999,999.99 with up to two decimal places.");
                    return false;
                }

                maxDailyRate = rate;
            }

            criteria = new VehicleSearchCriteria
            {
                PickupAt = pickupAt,
                ReturnAt = returnAt,
                CategoryId = CategoryInput.SelectedValue.Length == 0
                    ? (int?)null
                    : int.Parse(CategoryInput.SelectedValue, invariant),
                SearchText = searchText.Length == 0 ? null : searchText,
                MaxDailyRate = maxDailyRate,
                SortBy = SortInput.SelectedValue
            };
            return true;
        }

        protected string GetReservationUrl(int vehicleId)
        {
            return "~/CreateReservation?vehicleId=" + vehicleId.ToString(CultureInfo.InvariantCulture) +
                "&pickup=" + HttpUtility.UrlEncode(PickupInput.Text) + "&return=" + HttpUtility.UrlEncode(ReturnInput.Text);
        }

        private void ShowResults(DataTable results, int pageNumber)
        {
            long total = results.Rows.Count == 0 ? 0 : results.Rows[0].Field<long>("TotalMatchCount");
            var window = new RentalPage(pageNumber, PageSize, total);
            VehicleResultsGrid.DataSource = results;
            VehicleResultsGrid.DataBind();

            CurrentPage = pageNumber;
            ResultsSummary.Text = total == 0 ? "0 vehicles" : window.Range(total == 1 ? "vehicle" : "vehicles");
            PageNavigation.Visible = total > 0;
            SearchPages.Window = window;
            PreviousPageButton.Enabled = window.HasPrevious;
            NextPageButton.Enabled = window.HasNext;
            ResultsPanel.Visible = true;
        }

        private void ShowError(string message)
        {
            SearchError.Text = message;
            SearchError.Visible = true;
        }
    }
}
