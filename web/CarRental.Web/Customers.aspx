<%@ Page Title="Customers" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Customers.aspx.cs" Inherits="CarRental.Web.Customers" %>
<%@ Register TagPrefix="rental" Namespace="CarRental.Web" Assembly="CarRental.Web" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <h1>Access denied</h1>
            <p>Customer management is available to rental agents.</p>
            <asp:HyperLink runat="server" NavigateUrl="~/">Back to dashboard</asp:HyperLink>
        </asp:PlaceHolder>

        <asp:PlaceHolder ID="CustomersContent" runat="server" Visible="false">
            <header class="workspace-page-heading admin-page-heading">
                <div>
                    <h1>Customers</h1>
                    <p>Manage customer contact details and driver's licenses.</p>
                </div>
                <asp:HyperLink runat="server" NavigateUrl="~/Customers?mode=new#customer-editor" CssClass="btn btn-primary">Add customer</asp:HyperLink>
            </header>
            <asp:Label ID="StatusMessage" runat="server" Visible="false" role="status" CssClass="alert alert-success d-block" />
            <asp:Label ID="ErrorMessage" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />
            <div class="admin-workspace customer-workspace">
                <asp:PlaceHolder ID="ListPanel" runat="server" Visible="false">
                    <section class="workspace-card admin-list-card" aria-labelledby="customer-directory">
                        <header class="admin-card-heading"><h2 id="customer-directory">Customer directory</h2></header>
                        <div class="table-responsive admin-table-scroll" role="region" aria-labelledby="customer-directory" tabindex="0">
                            <asp:GridView ID="CustomerGrid" runat="server" AutoGenerateColumns="false" EnableViewState="false"
                                CssClass="table table-sm align-middle admin-table rental-customer-table" GridLines="None">
                                <HeaderStyle CssClass="table-light" />
                                <EmptyDataTemplate><div class="rental-empty"><h3>No customers to display</h3><p>Add a customer to get started.</p></div></EmptyDataTemplate>
                                <Columns>
                                    <asp:TemplateField HeaderText="Customer">
                                        <ItemTemplate><strong><%#: Eval("FirstName") %> <%#: Eval("LastName") %></strong><span class="rental-record-id">#<%#: Eval("CustomerID") %></span></ItemTemplate>
                                    </asp:TemplateField>
                                    <asp:BoundField DataField="Email" HeaderText="Email" />
                                    <asp:BoundField DataField="PhoneNumbers" HeaderText="Phone" NullDisplayText="—" />
                                    <asp:BoundField DataField="LicenseNumber" HeaderText="License no." NullDisplayText="—" />
                                    <asp:TemplateField HeaderText="Actions" HeaderStyle-CssClass="admin-action-heading">
                                        <ItemTemplate>
                                            <div class="admin-row-actions">
                                                <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-secondary"
                                                    NavigateUrl='<%# GetCustomerUrl((int)Eval("CustomerID")) %>'>Edit</asp:HyperLink>
                                                <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-danger"
                                                    NavigateUrl='<%# GetCustomerUrl((int)Eval("CustomerID"), true) %>'>Delete</asp:HyperLink>
                                            </div>
                                        </ItemTemplate>
                                    </asp:TemplateField>
                                </Columns>
                            </asp:GridView>
                        </div>
                        <footer class="rental-pager-footer">
                            <p role="status"><asp:Literal ID="ListSummary" runat="server" Mode="Encode" /></p>
                            <% if (CustomerPages.HasPages) { %>
                                <nav aria-label="Customer list pages" class="rental-pager">
                                    <asp:HyperLink ID="PreviousPageLink" runat="server" CssClass="btn btn-sm btn-outline-secondary">Previous</asp:HyperLink>
                                    <rental:RentalPageNumbers ID="CustomerPages" runat="server" />
                                    <asp:HyperLink ID="NextPageLink" runat="server" CssClass="btn btn-sm btn-outline-secondary">Next</asp:HyperLink>
                                </nav>
                            <% } %>
                        </footer>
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
                        <asp:HyperLink runat="server" NavigateUrl="~/Customers" CssClass="btn btn-outline-secondary">Cancel</asp:HyperLink>
                        <asp:HyperLink ID="DeleteLink" runat="server" Visible="false" CssClass="btn btn-outline-danger">Delete customer</asp:HyperLink>
                    </div>
                </asp:Panel>

                <asp:PlaceHolder ID="DeletePanel" runat="server" Visible="false">
                    <section class="workspace-card rental-form-card">
                        <h2>Delete customer?</h2>
                    <p>Delete <strong><asp:Literal ID="DeleteCustomerName" runat="server" Mode="Encode" /></strong>? This also removes their phone numbers and driver’s license.</p>
                    <asp:Button ID="ConfirmDeleteButton" runat="server" Text="Confirm deletion" CssClass="btn btn-danger" OnClick="ConfirmDeleteButton_Click" />
                    <asp:HyperLink ID="CancelDeleteLink" runat="server" CssClass="btn btn-outline-secondary">Cancel</asp:HyperLink>
                    </section>
                </asp:PlaceHolder>
                </div>
            </div>
        </asp:PlaceHolder>
    </main>
</asp:Content>
