<%@ Page Title="Record payment" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="RecordPayment.aspx.cs" Inherits="CarRental.Web.RecordPayment" %>
<%@ Register TagPrefix="rental" Namespace="CarRental.Web" Assembly="CarRental.Web" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <h1>Access denied</h1>
            <p>Payment recording is available to billing staff.</p>
            <asp:HyperLink runat="server" NavigateUrl="~/">Back to dashboard</asp:HyperLink>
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
                        <h2 id="payment-queue">Unpaid Invoices Queue</h2>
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
                            <EmptyDataTemplate><div class="rental-empty"><h3>No invoices are waiting for payment</h3></div></EmptyDataTemplate>
                            <Columns>
                                <asp:BoundField DataField="InvoiceNumber" HeaderText="Invoice number" />
                                <asp:BoundField DataField="CustomerName" HeaderText="Customer" />
                                <asp:BoundField DataField="RegistrationPlate" HeaderText="Plate" />
                                <asp:BoundField DataField="IssuedAt" HeaderText="Issued at" DataFormatString="{0:yyyy-MM-dd HH:mm}" />
                                <asp:BoundField DataField="FinalTotal" HeaderText="Amount due" DataFormatString="{0:N2}" />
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
                            <nav class="rental-pager" aria-label="Payment queue pages">
                                <rental:RentalPageNumbers ID="QueuePages" runat="server" ShowEdges="true" />
                            </nav>
                        </footer>
                    <% } %>
                </section>
            </asp:PlaceHolder>

            <div class="rental-editor-anchor" id="payment-form">
                <asp:Panel ID="FormPanel" runat="server" Visible="false" CssClass="workspace-card rental-form-card billing-form" DefaultButton="PaymentButton">
                    <h2>Payment Form</h2>
                    <div class="billing-form-layout">
                        <section class="rental-inspection-summary" aria-labelledby="selected-invoice">
                            <h3 id="selected-invoice">Selected invoice</h3>
                            <p class="rental-form-context"><asp:Literal ID="InvoiceHeading" runat="server" Mode="Encode" /></p>
                            <dl class="rental-reading-summary">
                                <div><dt>Customer</dt><dd><asp:Literal ID="PaymentCustomer" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Reservation</dt><dd>#<asp:Literal ID="ReservationNumber" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Vehicle plate</dt><dd><asp:Literal ID="RegistrationPlate" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Issued at</dt><dd><asp:Literal ID="InvoiceIssuedAt" runat="server" Mode="Encode" /></dd></div>
                            </dl>
                            <dl class="billing-amount billing-fixed-total">
                                <dt>Amount due (full payment)</dt>
                                <dd><asp:Literal ID="AmountDue" runat="server" Mode="Encode" /></dd>
                            </dl>
                        </section>
                        <div>
                            <div data-payment-method-fallback>
                                <asp:Label runat="server" AssociatedControlID="MethodInput" CssClass="form-label" Text="Payment method" />
                                <asp:DropDownList ID="MethodInput" runat="server" CssClass="form-select" data-payment-method="true">
                                    <asp:ListItem Value="CASH" Text="Cash" />
                                    <asp:ListItem Value="CARD" Text="Card (simulated)" />
                                </asp:DropDownList>
                            </div>
                            <fieldset class="billing-methods" data-payment-method-toggle hidden>
                                <legend>Payment method</legend>
                                <div class="billing-segments">
                                    <label><input type="radio" name="billing-method-display" value="CASH" class="visually-hidden" /><span>Cash</span></label>
                                    <label><input type="radio" name="billing-method-display" value="CARD" class="visually-hidden" /><span>Card (simulated)</span></label>
                                </div>
                            </fieldset>
                            <div class="billing-cash-row" data-payment-field="CASH">
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="CashInput" CssClass="form-label" Text="Cash received" />
                                    <asp:TextBox ID="CashInput" runat="server" inputmode="decimal" MaxLength="24" CssClass="form-control" data-cash-received="true" />
                                </div>
                                <div class="billing-amount billing-change">
                                    <strong>Change due</strong>
                                    <output data-change-due="true" aria-live="polite">&mdash;</output>
                                </div>
                            </div>
                            <div data-payment-field="CARD">
                                <asp:Label runat="server" AssociatedControlID="AuthorizationInput" CssClass="form-label" Text="Simulated approval code" />
                                <asp:TextBox ID="AuthorizationInput" runat="server" MaxLength="60" autocomplete="off" CssClass="form-control" />
                            </div>
                            <div class="admin-form-actions billing-actions">
                                <asp:HyperLink runat="server" NavigateUrl="~/RecordPayment" CssClass="btn btn-outline-secondary">Back to payment queue</asp:HyperLink>
                                <asp:Button ID="PaymentButton" runat="server" Text="Confirm payment" CssClass="btn btn-primary" OnClick="PaymentButton_Click" />
                            </div>
                        </div>
                    </div>
                </asp:Panel>
            </div>
        </asp:PlaceHolder>
    </main>
</asp:Content>
