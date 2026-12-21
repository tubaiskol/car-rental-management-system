using System;
using System.Data.SqlClient;
using System.Globalization;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace CarRental.Web
{
    public partial class VehicleCategories : Page
    {
        private const string ViewStateSessionKey = "VehicleCategories.ViewStateKey";
        private const string StatusSessionKey = "VehicleCategories.Status";

        private int? _categoryId;

        private bool CanManageCategories => Request.IsAuthenticated && User.IsInRole("BRANCH_ADMINISTRATOR");

        protected override void OnInit(EventArgs e)
        {
            if (CanManageCategories)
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
            CategoryContent.Visible = CanManageCategories;

            if (!Request.IsAuthenticated)
            {
                Response.Redirect(ResolveUrl("~/Login.aspx"), false);
                Context.ApplicationInstance.CompleteRequest();
                return;
            }

            if (!CanManageCategories)
            {
                Response.StatusCode = 403;
                Response.TrySkipIisCustomErrors = true;
                AccessDenied.Visible = true;
                return;
            }

            var mode = Request.QueryString["mode"];
            var categoryIdText = Request.QueryString["id"];
            try
            {
                LoadList();
                if (categoryIdText == null)
                {
                    EditorHeading.Text = "Add category";
                    EditorPanel.Visible = true;
                    return;
                }

                if (!int.TryParse(categoryIdText, NumberStyles.None, CultureInfo.InvariantCulture, out var categoryId) || categoryId <= 0)
                {
                    ShowCategoryNotFound();
                    return;
                }

                var name = VehicleCategoryRepository.FindName(categoryId);
                if (name == null)
                {
                    ShowCategoryNotFound();
                    return;
                }

                _categoryId = categoryId;
                var categoryUrl = "~/VehicleCategories?id=" + categoryId.ToString(CultureInfo.InvariantCulture);
                if (mode == "delete")
                {
                    CategoryToDelete.Text = name;
                    CancelDeleteLink.NavigateUrl = categoryUrl + "#category-editor";
                    DeletePanel.Visible = true;
                    return;
                }

                EditorHeading.Text = "Edit category #" + categoryId.ToString(CultureInfo.CurrentCulture);
                DeleteLink.NavigateUrl = categoryUrl + "&mode=delete#category-editor";
                DeleteLink.Visible = true;
                if (!IsPostBack)
                {
                    NameInput.Text = name;
                }

                EditorPanel.Visible = true;
            }
            catch (SqlException exception)
            {
                System.Diagnostics.Trace.TraceError("Could not read the vehicle category directory. {0}", exception);
                ShowError("The vehicle category directory could not be loaded. Please try again.");
            }
        }

        protected void SaveButton_Click(object sender, EventArgs e)
        {
            if (!CanManageCategories || !EditorPanel.Visible)
            {
                return;
            }

            var name = NameInput.Text.Trim();
            if (name.Length == 0 || name.Length > 60)
            {
                ShowError("Enter a category name of up to 60 characters.");
                return;
            }

            var isUpdate = _categoryId.HasValue;
            SaveCategory(isUpdate ? "UPDATE" : "CREATE", name,
                isUpdate ? "Category #{0} updated." : "Category #{0} added.");
        }

        protected void ConfirmDeleteButton_Click(object sender, EventArgs e)
        {
            if (CanManageCategories && DeletePanel.Visible && _categoryId.HasValue)
            {
                SaveCategory("DELETE", null, "Category #{0} deleted.");
            }
        }

        protected static string CategoryPhotoUrl(object categoryName)
        {
            return VehicleImages.CategoryPhotoUrl(categoryName);
        }

        private void LoadList()
        {
            using (var categories = VehicleCategoryRepository.ReadAll())
            {
                CategoryGrid.DataSource = categories;
                CategoryGrid.DataBind();
                if (CategoryGrid.HeaderRow != null)
                {
                    CategoryGrid.HeaderRow.TableSection = TableRowSection.TableHeader;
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

        private void SaveCategory(string operation, string name, string statusFormat)
        {
            try
            {
                var savedId = VehicleCategoryRepository.Save(operation, _categoryId, name);
                Session[StatusSessionKey] = string.Format(CultureInfo.CurrentCulture, statusFormat, savedId);
                Response.Redirect(ResolveUrl("~/VehicleCategories"), false);
                Context.ApplicationInstance.CompleteRequest();
            }
            catch (SqlException exception)
            {
                switch (exception.Number)
                {
                    case 52202:
                    case 547:
                        ShowError("A category with vehicles or pricing plans cannot be deleted.");
                        break;
                    case 52203:
                        ShowCategoryNotFound();
                        break;
                    case 52204:
                        ShowError("Enter a category name.");
                        break;
                    case 2601:
                    case 2627:
                        ShowError("A vehicle category with this name already exists.");
                        break;
                    default:
                        System.Diagnostics.Trace.TraceError("Could not save the vehicle category. {0}", exception);
                        ShowError("The category change could not be saved. Please try again.");
                        break;
                }
            }
        }

        private void ShowCategoryNotFound()
        {
            Response.StatusCode = 404;
            Response.TrySkipIisCustomErrors = true;
            ShowError("The vehicle category was not found.");
        }

        private void ShowError(string message)
        {
            ErrorMessage.Text = message;
            ErrorMessage.Visible = true;
        }
    }
}
