<%@ Page Title="Record Payment" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="RecordPayment.aspx.cs" Inherits="CarRental.Web.RecordPayment" %>
<%@ Register TagPrefix="rental" Namespace="CarRental.Web" Assembly="CarRental.Web" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <section class="workspace-card access-denied-card" role="alert">
                <div class="access-denied-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg></div>
                <h1>Access Denied</h1>
                <p>Payment recording is available to billing staff.</p>
                <asp:HyperLink runat="server" NavigateUrl="~/" CssClass="btn btn-primary">Back to dashboard</asp:HyperLink>
            </section>
        </asp:PlaceHolder>

        <asp:PlaceHolder ID="PaymentContent" runat="server" Visible="false">
            <header class="workspace-page-heading">
                <h1>Record Payment</h1>
                <p>Settle an unpaid invoice in full by cash or simulated card.</p>
            </header>
            <asp:PlaceHolder ID="SuccessPanel" runat="server" Visible="false">
                <section class="alert rental-success billing-success workflow-feedback" role="status" tabindex="-1">
                    <div class="billing-receipt">
                        <div>
                            <h2 class="h5">Payment recorded</h2>
                            <p class="mb-0"><asp:Literal ID="SuccessMessage" runat="server" Mode="Encode" /></p>
                        </div>
                    </div>
                </section>
            </asp:PlaceHolder>
            <asp:PlaceHolder ID="RollbackPanel" runat="server" Visible="false">
                <section class="alert admin-alert workflow-feedback" role="alert" tabindex="-1">
                    <h2 class="h5">Payment transaction rolled back</h2>
                    <p><asp:Literal ID="RollbackReason" runat="server" Mode="Encode" /></p>
                    <p class="mb-0">No payment was saved for this attempt.</p>
                </section>
            </asp:PlaceHolder>
            <asp:Label ID="ErrorMessage" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />

            <asp:PlaceHolder ID="QueuePanel" runat="server" Visible="false">
                <section class="workspace-card admin-list-card rental-queue" aria-labelledby="payment-queue">
                    <header class="admin-card-heading rental-queue-heading">
                        <div class="billing-heading-title">
                            <h2 id="payment-queue">Unpaid Invoices</h2>
                            <span class="billing-count-pill"><asp:Literal ID="UnpaidCountBadge" runat="server" Mode="Encode" /></span>
                        </div>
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
                    <div class="table-responsive admin-table-scroll" role="region" aria-labelledby="payment-queue" tabindex="0">
                        <asp:GridView ID="PaymentQueueGrid" runat="server" AutoGenerateColumns="false" EnableViewState="false"
                            CssClass="table table-sm align-middle admin-table rental-queue-table billing-queue-table" GridLines="None">
                            <HeaderStyle CssClass="table-light" />
                            <EmptyDataTemplate><div class="rental-empty"><h3>No unpaid invoices</h3><p>All issued invoices have been settled.</p></div></EmptyDataTemplate>
                            <Columns>
                                <asp:TemplateField HeaderText="Invoice #">
                                    <ItemTemplate><strong class="billing-invoice-num">#<%#: Eval("InvoiceNumber") %></strong></ItemTemplate>
                                </asp:TemplateField>
                                <asp:BoundField DataField="CustomerName" HeaderText="Customer" />
                                <asp:BoundField DataField="RegistrationPlate" HeaderText="Plate" ItemStyle-CssClass="fleet-plate-col" />
                                <asp:TemplateField HeaderText="Issued Date">
                                    <ItemTemplate><%#: FormatDateTime(Eval("IssuedAt")) %></ItemTemplate>
                                </asp:TemplateField>
                                <asp:TemplateField HeaderText="Amount Due">
                                    <ItemTemplate><strong class="billing-amount-cell">&#8378;<%#: Eval("FinalTotal", "{0:N2}") %></strong></ItemTemplate>
                                </asp:TemplateField>
                                <asp:TemplateField HeaderText="Status">
                                    <ItemTemplate><span class="admin-pill billing-unpaid-pill">Unpaid</span></ItemTemplate>
                                </asp:TemplateField>
                                <asp:TemplateField HeaderText="Action" HeaderStyle-CssClass="admin-action-heading">
                                    <ItemTemplate>
                                        <div class="admin-row-actions">
                                            <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-secondary queue-selection"
                                                NavigateUrl='<%# QueueSelectionUrl((int)Eval("RentalID")) %>'
                                                aria-current='<%# IsQueueSelection((int)Eval("RentalID")) ? "true" : "false" %>'
                                                Text='<%# IsQueueSelection((int)Eval("RentalID")) ? "Selected \u2713" : "Select" %>' />
                                        </div>
                                    </ItemTemplate>
                                </asp:TemplateField>
                            </Columns>
                        </asp:GridView>
                    </div>
                    <% if (QueuePages.HasPages) { %>
                        <footer class="rental-pager-footer">
                            <p role="status"><asp:Literal ID="QueueRange" runat="server" Mode="Encode" /></p>
                            <nav class="rental-pager" aria-label="Unpaid invoices pages">
                                <rental:RentalPageNumbers ID="QueuePages" runat="server" ShowEdges="true" />
                            </nav>
                        </footer>
                    <% } %>
                </section>
            </asp:PlaceHolder>

            <div class="rental-editor-anchor" id="payment-form">
                <asp:Panel ID="FormPanel" runat="server" Visible="false" CssClass="workspace-card rental-form-card billing-form" DefaultButton="PaymentButton">
                    <header class="billing-form-header">
                        <h2>Payment Form</h2>
                        <p class="billing-form-subtitle">Record transaction for <asp:Literal ID="InvoiceSubtitle" runat="server" Mode="Encode" /></p>
                    </header>
                    <div class="billing-form-layout">
                        <section class="billing-invoice-summary" aria-labelledby="selected-invoice">
                            <h3 id="selected-invoice" class="billing-summary-eyebrow">Selected Invoice</h3>
                            <p class="billing-invoice-code"><asp:Literal ID="InvoiceHeading" runat="server" Mode="Encode" /></p>
                            <dl class="billing-summary-rows">
                                <div><dt>Customer</dt><dd><asp:Literal ID="PaymentCustomer" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Reservation Ref</dt><dd>#<asp:Literal ID="ReservationNumber" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Vehicle Plate</dt><dd><asp:Literal ID="RegistrationPlate" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Issued Date</dt><dd><asp:Literal ID="InvoiceIssuedAt" runat="server" Mode="Encode" /></dd></div>
                            </dl>
                            <div class="billing-fixed-card">
                                <span class="billing-fixed-label">Amount Due (Fixed Full Payment)</span>
                                <div class="billing-fixed-value">
                                    <strong>&#8378;<asp:Literal ID="AmountDue" runat="server" Mode="Encode" /></strong>
                                    <span class="billing-fixed-note">Read-only &middot; Full Amount</span>
                                </div>
                            </div>
                        </section>
                        <div class="billing-input-panel">
                            <div data-payment-method-fallback>
                                <asp:Label runat="server" AssociatedControlID="MethodInput" CssClass="form-label" Text="Payment Method" />
                                <asp:DropDownList ID="MethodInput" runat="server" CssClass="form-select" data-payment-method="true">
                                    <asp:ListItem Value="CASH" Text="Cash" />
                                    <asp:ListItem Value="CARD" Text="Card (simulated)" />
                                </asp:DropDownList>
                            </div>
                            <fieldset class="billing-methods" data-payment-method-toggle hidden>
                                <legend>Payment Method</legend>
                                <div class="billing-segments">
                                    <label>
                                        <input type="radio" name="billing-method-display" value="CASH" class="visually-hidden" />
                                        <span>
                                            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="2" y="6" width="20" height="12" rx="2"/><circle cx="12" cy="12" r="2"/><path d="M6 12h.01M18 12h.01"/></svg>
                                            Cash
                                        </span>
                                    </label>
                                    <label>
                                        <input type="radio" name="billing-method-display" value="CARD" class="visually-hidden" />
                                        <span>
                                            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="2" y="5" width="20" height="14" rx="2"/><line x1="2" y1="10" x2="22" y2="10"/></svg>
                                            Card (simulated)
                                        </span>
                                    </label>
                                </div>
                            </fieldset>
                            <div class="billing-cash-row" data-payment-field="CASH">
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="CashInput" CssClass="form-label" Text="Cash Received (&#8378;)" />
                                    <asp:TextBox ID="CashInput" runat="server" inputmode="decimal" MaxLength="24" CssClass="form-control" data-cash-received="true" />
                                </div>
                                <div class="billing-amount billing-change">
                                    <strong>Change Due:</strong>
                                    <output data-change-due="true" aria-live="polite">&mdash;</output>
                                </div>
                            </div>
                            <div data-payment-field="CARD">
                                <asp:Label runat="server" AssociatedControlID="AuthorizationInput" CssClass="form-label" Text="Simulated approval code" />
                                <asp:TextBox ID="AuthorizationInput" runat="server" MaxLength="60" autocomplete="off" CssClass="form-control" placeholder="e.g. APP-042" />
                            </div>
                            <p class="billing-method-hint">Card mode requires entering the simulated terminal approval code (e.g. APP-042).</p>
                            <div class="billing-submit-stack">
                                <asp:Button ID="PaymentButton" runat="server" Text="Record Payment" CssClass="btn btn-primary billing-submit-btn" OnClick="PaymentButton_Click" />
                                <asp:HyperLink runat="server" NavigateUrl="~/RecordPayment" CssClass="btn btn-outline-secondary">Back to unpaid invoices</asp:HyperLink>
                            </div>
                        </div>
                    </div>
                </asp:Panel>
            </div>
        </asp:PlaceHolder>
    </main>
</asp:Content>
