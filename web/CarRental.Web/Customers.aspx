<%@ Page Title="Customers" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Customers.aspx.cs" Inherits="CarRental.Web.Customers" %>
<%@ Register TagPrefix="rental" Namespace="CarRental.Web" Assembly="CarRental.Web" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <section class="workspace-card access-denied-card" role="alert">
                <div class="access-denied-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg></div>
                <h1>Access Denied</h1>
                <p>Customer management is available to rental agents.</p>
                <asp:HyperLink runat="server" NavigateUrl="~/" CssClass="btn btn-primary">Back to dashboard</asp:HyperLink>
            </section>
        </asp:PlaceHolder>

        <asp:PlaceHolder ID="CustomersContent" runat="server" Visible="false">
            <header class="workspace-page-heading admin-page-heading">
                <div>
                    <h1>Customers</h1>
                    <p>Manage customer contact details and driver's licenses.</p>
                </div>
                <asp:HyperLink ID="AddCustomerLink" runat="server" NavigateUrl="~/Customers?mode=new#customer-editor" CssClass="btn btn-primary">Add customer</asp:HyperLink>
            </header>
            <asp:Label ID="StatusMessage" runat="server" Visible="false" role="status" CssClass="alert alert-success d-block" />
            <asp:Label ID="ErrorMessage" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />
            <div class="admin-workspace customer-workspace<%: HasOpenPanel ? string.Empty : " workspace-single-column" %>">
                <asp:PlaceHolder ID="ListPanel" runat="server" Visible="false">
                    <section class="workspace-card admin-list-card" aria-labelledby="customer-directory" data-server-search="true">
                        <header class="admin-card-heading directory-search-heading">
                            <h2 id="customer-directory">Customer directory</h2>
                            <asp:Panel runat="server" CssClass="directory-search-form" DefaultButton="SearchButton">
                                <asp:TextBox ID="SearchInput" runat="server" TextMode="Search" MaxLength="100" CssClass="form-control directory-search-input"
                                    placeholder="Search name, email, phone or license..." aria-label="Search customers by name, email, phone or license" />
                                <asp:Button ID="SearchButton" runat="server" Text="Search" CssClass="btn btn-outline-secondary"
                                    OnClick="SearchButton_Click" formnovalidate="formnovalidate" />
                                <asp:HyperLink ID="ClearSearchLink" runat="server" Visible="false" NavigateUrl="~/Customers" CssClass="btn btn-outline-secondary">Clear</asp:HyperLink>
                            </asp:Panel>
                        </header>
                        <div class="table-responsive admin-table-scroll" role="region" aria-labelledby="customer-directory" tabindex="0">
                            <asp:GridView ID="CustomerGrid" runat="server" AutoGenerateColumns="false" EnableViewState="false"
                                CssClass="table table-sm align-middle admin-table rental-customer-table" GridLines="None">
                                <HeaderStyle CssClass="table-light" />
                                <EmptyDataTemplate><div class="rental-empty"><h3>No matching customers</h3><p>Try a different search term or add a new customer.</p></div></EmptyDataTemplate>
                                <Columns>
                                    <asp:TemplateField HeaderText="Customer">
                                        <ItemTemplate><strong><%#: Eval("FirstName") %> <%#: Eval("LastName") %></strong></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:BoundField DataField="Email" HeaderText="Email" />
                                    <asp:BoundField DataField="PhoneNumbers" HeaderText="Phone" NullDisplayText="&#8212;" />
                                    <asp:TemplateField HeaderText="License no.">
                                        <ItemTemplate>
                                            <asp:PlaceHolder runat="server" Visible='<%# Eval("LicenseNumber") == DBNull.Value || string.IsNullOrWhiteSpace(Convert.ToString(Eval("LicenseNumber"))) %>'>
                                                <span class="admin-pill license-missing">Missing</span>
                                            </asp:PlaceHolder>
                                            <asp:Literal runat="server" Mode="Encode" Text='<%# Eval("LicenseNumber") %>' />
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:TemplateField HeaderText="Actions" HeaderStyle-CssClass="admin-action-heading">
                                        <ItemTemplate>
                                            <div class="admin-row-actions">
                                                <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-secondary"
                                                    NavigateUrl='<%# GetCustomerUrl((int)Eval("CustomerID")) %>'>Edit</asp:HyperLink>
                                            </div>
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                </Columns>
                            </asp:GridView>
                        </div>
                        <rental:RentalPagerBar ID="CustomerPager" runat="server" AriaLabel="Customer list pages" />
                    </section>
                </asp:PlaceHolder>

                <div class="rental-editor-anchor" id="customer-editor">
                <asp:Panel ID="EditorPanel" runat="server" Visible="false" CssClass="workspace-card rental-form-card" DefaultButton="SaveButton">
                    <h2><asp:Literal ID="EditorHeading" runat="server" Mode="Encode" /></h2>
                    <fieldset class="rental-fieldset">
                        <legend>Contact Information</legend>
                        <div class="rental-fields">
                        <div>
                            <asp:Label runat="server" AssociatedControlID="FirstNameInput" CssClass="form-label" Text="First name" />
                            <asp:TextBox ID="FirstNameInput" runat="server" CssClass="form-control" MaxLength="60" />
                        </div>
                        <div>
                            <asp:Label runat="server" AssociatedControlID="LastNameInput" CssClass="form-label" Text="Last name" />
                            <asp:TextBox ID="LastNameInput" runat="server" CssClass="form-control" MaxLength="60" />
                        </div>
                        <div>
                            <asp:Label runat="server" AssociatedControlID="EmailInput" CssClass="form-label" Text="Email" />
                            <asp:TextBox ID="EmailInput" runat="server" TextMode="Email" CssClass="form-control" MaxLength="254" />
                        </div>
                        <div class="rental-field-wide">
                            <asp:Label runat="server" AssociatedControlID="PhonesInput" CssClass="form-label" Text="Phone numbers (optional)" />
                            <asp:TextBox ID="PhonesInput" runat="server" TextMode="MultiLine" Rows="2" CssClass="form-control" aria-describedby="customer-phone-help" />
                            <p id="customer-phone-help" class="form-text mb-0">Separate phone numbers with commas. Clear the field to remove all phone numbers.</p>
                        </div>
                        </div>
                    </fieldset>
                    <fieldset class="rental-fieldset">
                        <legend>Driver's License (Optional)</legend>
                        <p class="form-text">Complete all three fields to save license details. Leaving them blank keeps an existing license.</p>
                        <div class="rental-fields">
                            <div>
                                <asp:Label runat="server" AssociatedControlID="LicenseInput" CssClass="form-label" Text="License number" />
                                <asp:TextBox ID="LicenseInput" runat="server" CssClass="form-control" MaxLength="40" />
                            </div>
                            <div>
                                <asp:Label runat="server" AssociatedControlID="IssueDateInput" CssClass="form-label" Text="Issue date" />
                                <asp:TextBox ID="IssueDateInput" runat="server" TextMode="Date" CssClass="form-control" />
                            </div>
                            <div>
                                <asp:Label runat="server" AssociatedControlID="ExpiryDateInput" CssClass="form-label" Text="Expiry date" />
                                <asp:TextBox ID="ExpiryDateInput" runat="server" TextMode="Date" CssClass="form-control" />
                            </div>
                        </div>
                    </fieldset>
                    <div class="admin-form-actions">
                        <asp:Button ID="SaveButton" runat="server" Text="Save customer" CssClass="btn btn-primary" OnClick="SaveButton_Click" />
                        <asp:HyperLink ID="CancelEditLink" runat="server" NavigateUrl="~/Customers" CssClass="btn btn-outline-secondary">Cancel</asp:HyperLink>
                    </div>

                    <asp:PlaceHolder ID="DeleteSection" runat="server" Visible="false">
                        <section class="danger-zone" aria-labelledby="customer-danger-zone">
                            <h3 id="customer-danger-zone">Danger zone</h3>
                            <p>Permanently delete this customer along with their phone numbers and driver&rsquo;s license. Customers with reservation history cannot be deleted.</p>
                            <asp:HyperLink ID="DeleteLink" runat="server" CssClass="btn btn-outline-danger"
                                data-open-dialog="customer-delete-dialog">Delete customer</asp:HyperLink>
                        </section>

                        <dialog id="customer-delete-dialog" class="confirm-dialog" aria-labelledby="delete-dialog-title">
                            <div class="confirm-dialog-body">
                                <h3 id="delete-dialog-title">Delete customer?</h3>
                                <p>Are you sure you want to delete <strong><asp:Literal ID="ModalDeleteCustomerName" runat="server" Mode="Encode" /></strong>? This also removes their phone numbers and driver&rsquo;s license.</p>
                                <div class="confirm-dialog-actions">
                                    <button type="button" class="btn btn-outline-secondary" data-close-dialog="customer-delete-dialog">Cancel</button>
                                    <asp:Button ID="ModalConfirmDeleteButton" runat="server" Text="Delete customer" CssClass="btn btn-danger"
                                        OnClick="ConfirmDeleteButton_Click" formnovalidate="formnovalidate" />
                                </div>
                            </div>
                        </dialog>
                    </asp:PlaceHolder>
                </asp:Panel>

                <asp:PlaceHolder ID="DeletePanel" runat="server" Visible="false">
                    <section class="workspace-card rental-form-card">
                        <h2>Delete customer?</h2>
                        <p>Are you sure you want to delete <strong><asp:Literal ID="DeleteCustomerName" runat="server" Mode="Encode" /></strong>? This also removes their phone numbers and driver&rsquo;s license.</p>
                        <div class="admin-form-actions">
                            <asp:Button ID="ConfirmDeleteButton" runat="server" Text="Delete customer" CssClass="btn btn-danger"
                                OnClick="ConfirmDeleteButton_Click" formnovalidate="formnovalidate" />
                            <asp:HyperLink ID="CancelDeleteLink" runat="server" CssClass="btn btn-outline-secondary">Cancel</asp:HyperLink>
                        </div>
                    </section>
                </asp:PlaceHolder>
                </div>
            </div>
        </asp:PlaceHolder>
    </main>
</asp:Content>
