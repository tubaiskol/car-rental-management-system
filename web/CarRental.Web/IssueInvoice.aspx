<%@ Page Title="Issue Invoice" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="IssueInvoice.aspx.cs" Inherits="CarRental.Web.IssueInvoice" %>
<%@ Register TagPrefix="rental" Namespace="CarRental.Web" Assembly="CarRental.Web" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <section class="workspace-card access-denied-card" role="alert">
                <div class="access-denied-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg></div>
                <h1>Access Denied</h1>
                <p>Invoice issuance is available to billing staff.</p>
                <asp:HyperLink runat="server" NavigateUrl="~/" CssClass="btn btn-primary">Back to dashboard</asp:HyperLink>
            </section>
        </asp:PlaceHolder>

        <asp:PlaceHolder ID="InvoiceContent" runat="server" Visible="false">
            <header class="workspace-page-heading">
                <h1>Issue Invoice</h1>
                <p>Review returned rentals and calculate the final invoice.</p>
            </header>
            <asp:PlaceHolder ID="SuccessPanel" runat="server" Visible="false">
                <section class="alert rental-success billing-success workflow-feedback" role="status" tabindex="-1">
                    <div class="billing-receipt">
                        <div>
                            <h2 class="h5">Invoice issued</h2>
                            <p class="mb-0"><asp:Literal ID="SuccessMessage" runat="server" Mode="Encode" /></p>
                        </div>
                        <asp:HyperLink ID="PaymentLink" runat="server" CssClass="btn btn-light">Open payment form &rarr;</asp:HyperLink>
                    </div>
                </section>
            </asp:PlaceHolder>
            <asp:PlaceHolder ID="RollbackPanel" runat="server" Visible="false">
                <section class="alert admin-alert workflow-feedback" role="alert" tabindex="-1">
                    <h2 class="h5">Invoice transaction rolled back</h2>
                    <p><asp:Literal ID="RollbackReason" runat="server" Mode="Encode" /></p>
                    <p class="mb-0">No invoice or invoice lines were saved for this attempt.</p>
                </section>
            </asp:PlaceHolder>
            <asp:Label ID="ErrorMessage" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />

            <asp:PlaceHolder ID="QueuePanel" runat="server" Visible="false">
                <section class="workspace-card admin-list-card rental-queue" aria-labelledby="invoice-queue">
                    <header class="admin-card-heading rental-queue-heading">
                        <h2 id="invoice-queue">Returned Uninvoiced Rentals Queue</h2>
                        <div class="rental-size">
                            <asp:Label runat="server" AssociatedControlID="QueuePageSize" CssClass="form-label" Text="Rows per page" />
                            <asp:DropDownList ID="QueuePageSize" runat="server" CssClass="form-select" AutoPostBack="true"
                                OnSelectedIndexChanged="QueuePageSize_Changed">
                                <asp:ListItem Value="15" Text="15" />
                                <asp:ListItem Value="25" Text="25" />
                                <asp:ListItem Value="50" Text="50" />
                            </asp:DropDownList>
                        </div>
                    </header>
                    <div class="table-responsive admin-table-scroll" role="region" aria-labelledby="invoice-queue" tabindex="0">
                        <asp:GridView ID="InvoiceQueueGrid" runat="server" AutoGenerateColumns="false" EnableViewState="false"
                            CssClass="table table-sm align-middle admin-table rental-queue-table billing-queue-table" GridLines="None">
                            <HeaderStyle CssClass="table-light" />
                            <EmptyDataTemplate><div class="rental-empty"><h3>No returned rentals are waiting for an invoice</h3></div></EmptyDataTemplate>
                            <Columns>
                                <asp:BoundField DataField="RentalID" HeaderText="Rental ID" />
                                <asp:BoundField DataField="ReservationID" HeaderText="Reservation ID" />
                                <asp:BoundField DataField="CustomerName" HeaderText="Customer" />
                                <asp:BoundField DataField="RegistrationPlate" HeaderText="Plate" />
                                <asp:TemplateField HeaderText="Returned at">
                                    <ItemTemplate><%#: FormatDateTime(Eval("ActualReturnAt")) %></ItemTemplate>
                                </asp:TemplateField>
                                <asp:TemplateField HeaderText="Action">
                                    <ItemTemplate>
                                        <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-secondary queue-selection"
                                            NavigateUrl='<%# QueueSelectionUrl((int)Eval("RentalID")) %>'
                                            aria-current='<%# IsQueueSelection((int)Eval("RentalID")) ? "true" : "false" %>'
                                            Text='<%# IsQueueSelection((int)Eval("RentalID")) ? "Selected" : "Select" %>' />
                                    </ItemTemplate>
                                </asp:TemplateField>
                            </Columns>
                        </asp:GridView>
                    </div>
                    <% if (QueuePages.HasPages) { %>
                        <footer class="rental-pager-footer">
                            <p role="status"><asp:Literal ID="QueueRange" runat="server" Mode="Encode" /></p>
                            <nav class="rental-pager" aria-label="Invoice queue pages">
                                <rental:RentalPageNumbers ID="QueuePages" runat="server" ShowEdges="true" />
                            </nav>
                        </footer>
                    <% } %>
                </section>
            </asp:PlaceHolder>

            <div class="rental-editor-anchor" id="invoice-form">
                <asp:Panel ID="FormPanel" runat="server" Visible="false" CssClass="workspace-card rental-form-card billing-form" DefaultButton="IssueButton">
                    <h2>Invoice Generation Form</h2>
                    <p class="rental-form-context"><asp:Literal ID="RentalHeading" runat="server" Mode="Encode" /></p>
                    <div class="billing-form-layout">
                        <section class="rental-inspection-summary" aria-labelledby="selected-rental">
                            <h3 id="selected-rental">Selected rental</h3>
                            <dl class="rental-reading-summary">
                                <div><dt>Selected vehicle</dt><dd><asp:Literal ID="SelectedVehicle" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Vehicle plate</dt><dd><asp:Literal ID="RegistrationPlate" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Customer</dt><dd><asp:Literal ID="InvoiceCustomer" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Reservation</dt><dd>#<asp:Literal ID="ReservationNumber" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Rental period</dt><dd><asp:Literal ID="ActualPickup" runat="server" Mode="Encode" /> &ndash; <asp:Literal ID="ReturnedAt" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Distance driven (km)</dt><dd><asp:Literal ID="DistanceDriven" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Fuel difference (percentage points)</dt><dd><asp:Literal ID="FuelDifference" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Base rental total</dt><dd><asp:Literal ID="BaseRentalTotal" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Additional services</dt><dd><asp:Literal ID="ServiceTotal" runat="server" Mode="Encode" /></dd></div>
                            </dl>
                        </section>
                        <section aria-labelledby="billing-inputs">
                            <h3 id="billing-inputs">Billing inputs</h3>
                            <div>
                                <asp:Label runat="server" AssociatedControlID="RefuelingInput" CssClass="form-label" Text="Fuel fee (optional)" />
                                <asp:TextBox ID="RefuelingInput" runat="server" TextMode="Number" min="0" max="9999999999.99" step="0.01"
                                    CssClass="form-control" aria-describedby="invoice-fuel-help" data-fuel-fee="true" />
                                <p id="invoice-fuel-help" class="form-text">Enter the actual refueling cost only when the inspections show a fuel shortfall.</p>
                            </div>
                            <div class="billing-amount">
                                <strong>Calculated Grand Total</strong>
                                <output data-invoice-total="true" aria-live="polite"><asp:Literal ID="GrandTotal" runat="server" Mode="Encode" Text="Unavailable" /></output>
                            </div>
                            <div class="admin-form-actions billing-actions">
                                <asp:HyperLink runat="server" NavigateUrl="~/IssueInvoice" CssClass="btn btn-outline-secondary">Back to invoice queue</asp:HyperLink>
                                <asp:Button ID="IssueButton" runat="server" Text="Issue invoice" CssClass="btn btn-primary" OnClick="IssueButton_Click" />
                            </div>
                        </section>
                    </div>
                </asp:Panel>
            </div>
        </asp:PlaceHolder>
    </main>
</asp:Content>
