<%@ Page Title="Create Reservation" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="CreateReservation.aspx.cs" Inherits="CarRental.Web.CreateReservation" %>
<%@ Register TagPrefix="rental" Namespace="CarRental.Web" Assembly="CarRental.Web" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <section class="workspace-card access-denied-card" role="alert">
                <div class="access-denied-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg></div>
                <h1>Access Denied</h1>
                <p>Reservation creation is available to rental agents.</p>
                <asp:HyperLink runat="server" NavigateUrl="~/" CssClass="btn btn-primary">Back to dashboard</asp:HyperLink>
            </section>
        </asp:PlaceHolder>

        <asp:Panel ID="ReservationPanel" runat="server" Visible="false" DefaultButton="ReserveButton">
            <header class="workspace-page-heading">
                <h1>Create Reservation</h1>
                <p>Assign a customer and review the vehicle, dates and optional services.</p>
            </header>

            <asp:PlaceHolder ID="ConfirmedPanel" runat="server" Visible="false">
                <section class="alert rental-success workflow-feedback" role="status" tabindex="-1">
                    <h2 class="h5">Reservation confirmed</h2>
                    <p><asp:Literal ID="ConfirmationMessage" runat="server" Mode="Encode" /></p>
                    <asp:HyperLink ID="PickupLink" runat="server" CssClass="alert-link">Open pickup form</asp:HyperLink>
                </section>
            </asp:PlaceHolder>
            <asp:PlaceHolder ID="RolledBackPanel" runat="server" Visible="false">
                <section class="alert admin-alert workflow-feedback" role="alert" tabindex="-1">
                    <h2 class="h5">Reservation rolled back</h2>
                    <p><asp:Literal ID="RollbackReason" runat="server" Mode="Encode" /></p>
                    <p class="mb-0">No reservation or service selections were saved for this attempt.</p>
                </section>
            </asp:PlaceHolder>
            <asp:Label ID="ErrorMessage" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />

            <div class="rental-reservation-layout">
                <section class="workspace-card rental-form-card" aria-labelledby="reserve-summary">
                    <h2 id="reserve-summary">1. Dates &amp; Vehicle</h2>
                    <script id="reservation-vehicle-catalog" type="application/json"><%= VehicleCatalogJson %></script>
                    <asp:Panel runat="server" CssClass="rental-fields reservation-step-fields" DefaultButton="RefreshQuoteButton">
                        <div>
                            <asp:Label runat="server" AssociatedControlID="PickupInput" CssClass="form-label" Text="Pickup date and time" />
                            <asp:TextBox ID="PickupInput" runat="server" TextMode="DateTimeLocal" step="1" CssClass="form-control" data-reserve-pickup="true" />
                        </div>
                        <div>
                            <asp:Label runat="server" AssociatedControlID="ReturnInput" CssClass="form-label" Text="Return date and time" />
                            <asp:TextBox ID="ReturnInput" runat="server" TextMode="DateTimeLocal" step="1" CssClass="form-control" data-reserve-return="true" />
                        </div>
                        <div class="rental-field-wide">
                            <div class="picker-label-row">
                                <label class="form-label mb-0" for="vehicle-picker-search">Vehicle</label>
                                <asp:HyperLink runat="server" NavigateUrl="~/VehicleSearch" CssClass="form-text m-0">Browse available vehicles &rarr;</asp:HyperLink>
                            </div>
                            <div class="searchable-picker" data-vehicle-picker="true" hidden>
                                <div class="searchable-picker-field">
                                    <svg class="searchable-picker-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/></svg>
                                    <input id="vehicle-picker-search" type="search" class="form-control searchable-picker-input" placeholder="Search and select by plate, make or model..." autocomplete="off" data-vehicle-search="true" />
                                </div>
                                <ul class="searchable-picker-menu" data-vehicle-menu="true" hidden></ul>
                            </div>
                            <div data-vehicle-fallback="true">
                                <asp:Label runat="server" AssociatedControlID="VehicleInput" CssClass="form-label" Text="Vehicle ID" />
                                <asp:TextBox ID="VehicleInput" runat="server" inputmode="numeric" CssClass="form-control" MaxLength="10" data-reserve-vehicle-id="true" />
                            </div>
                        </div>
                        <div class="rental-field-wide reservation-refresh-row">
                            <asp:Button ID="RefreshQuoteButton" runat="server" Text="Update estimate" CssClass="btn btn-outline-secondary btn-sm" data-refresh-quote="true" />
                            <span class="form-text m-0">Estimate updates automatically when dates and vehicle are selected.</span>
                        </div>
                    </asp:Panel>

                    <asp:PlaceHolder ID="VehicleSummary" runat="server" Visible="false">
                        <div class="reservation-vehicle-preview" data-base-estimate="<%: BaseEstimateInvariant %>">
                            <rental:VehiclePhoto ID="SummaryPhoto" runat="server" />
                            <dl class="rental-reading-summary reservation-summary">
                                <div><dt>Vehicle</dt><dd><asp:Literal ID="VehicleName" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Plate</dt><dd><asp:Literal ID="VehiclePlate" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Pickup</dt><dd><asp:Literal ID="SummaryPickup" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Return</dt><dd><asp:Literal ID="SummaryReturn" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Duration</dt><dd><asp:Literal ID="SummaryDuration" runat="server" Mode="Encode" /></dd></div>
                                <div class="reservation-estimate"><dt>Estimated base total</dt><dd><asp:Literal ID="SummaryEstimate" runat="server" Mode="Encode" /></dd></div>
                            </dl>
                        </div>
                    </asp:PlaceHolder>
                    <% if (!VehicleSummary.Visible) { %>
                        <p class="rental-form-context mt-3 mb-0">Select dates and a vehicle above to preview availability and pricing.</p>
                    <% } %>
                </section>
                <section class="workspace-card rental-form-card" aria-labelledby="reserve-details">
                    <h2 id="reserve-details">2. Customer &amp; Services</h2>
                    <div class="rental-fields">
                        <div class="rental-field-wide">
                            <label class="form-label" for="customer-picker-search">Customer</label>
                            <div class="searchable-picker" data-customer-picker="true" hidden>
                                <div class="searchable-picker-field">
                                    <svg class="searchable-picker-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/></svg>
                                    <input id="customer-picker-search" type="search" class="form-control searchable-picker-input" placeholder="Search and select a customer by name..." autocomplete="off" aria-label="Search and select a customer" data-customer-search="true" />
                                    <ul class="searchable-picker-menu" data-customer-menu="true" hidden></ul>
                                </div>
                                <span class="form-text searchable-customer-count" data-customer-count="true"></span>
                            </div>
                            <div data-customer-fallback="true">
                                <asp:DropDownList ID="CustomerInput" runat="server" CssClass="form-select" AppendDataBoundItems="true"
                                    DataTextField="DisplayName" DataValueField="CustomerID" data-reserve-customer="true">
                                    <asp:ListItem Value="" Text="Choose a customer" />
                                </asp:DropDownList>
                            </div>
                        </div>
                    </div>
                    <fieldset class="rental-fieldset">
                        <legend>Optional Services</legend>
                        <script id="reservation-service-catalog" type="application/json"><%= ServiceCatalogJson %></script>
                        <div class="service-picker" data-service-picker="true" hidden>
                            <div class="service-picker-bar">
                                <select class="form-select" data-service-select="true" aria-label="Choose an optional service">
                                    <option value="">Choose a service to add...</option>
                                </select>
                                <button type="button" class="btn btn-outline-primary service-add-btn" data-service-add="true">Add to list</button>
                            </div>
                            <ul class="selected-services-list" data-service-list="true" aria-live="polite"></ul>
                            <p class="service-empty-note" data-service-empty="true">No optional services selected.</p>
                            <div class="service-subtotal-bar" data-service-subtotal-bar="true" hidden>
                                <span>Estimated services total</span>
                                <strong data-service-subtotal="true">&#8378;0,00</strong>
                            </div>
                        </div>
                        <div data-service-fallback="true">
                            <asp:Label runat="server" AssociatedControlID="ServicesInput" CssClass="form-label" Text="Service IDs and quantities" />
                            <asp:TextBox ID="ServicesInput" runat="server" TextMode="MultiLine" Rows="3" CssClass="form-control"
                                aria-describedby="reservation-services-help" data-service-input="true" />
                            <p id="reservation-services-help" class="form-text mb-0">Enter a service ID and quantity separated by a comma, one service per line (e.g. 1, 1). Leave blank if no additional services are needed.</p>
                        </div>
                    </fieldset>
                    <div>
                        <asp:Label runat="server" AssociatedControlID="ReservationNotesInput" CssClass="form-label" Text="Pickup notes (optional)" />
                        <asp:TextBox ID="ReservationNotesInput" runat="server" TextMode="MultiLine" Rows="3" CssClass="form-control"
                            aria-describedby="reservation-notes-help" />
                        <p id="reservation-notes-help" class="form-text">Prefills the pickup form in this sign-in session. Up to 500 characters.</p>
                    </div>
                    <div class="reservation-grand-total" data-reservation-summary-bar="true" hidden>
                        <div class="reservation-total-row">
                            <span>Base rental</span>
                            <span data-summary-base="true">&mdash;</span>
                        </div>
                        <div class="reservation-total-row">
                            <span>Optional services</span>
                            <span data-summary-services="true">&#8378;0,00</span>
                        </div>
                        <div class="reservation-total-row reservation-total-final">
                            <strong>Estimated total</strong>
                            <strong data-summary-grand="true">&mdash;</strong>
                        </div>
                        <p class="reservation-readiness-hint" data-reserve-hint="true" hidden>Select pickup/return dates, a vehicle and a customer to confirm.</p>
                    </div>
                    <asp:Button ID="ReserveButton" runat="server" Text="Confirm reservation" CssClass="btn btn-primary w-100" OnClick="ReserveButton_Click" data-reserve-submit="true" />
                </section>
            </div>
        </asp:Panel>
    </main>
</asp:Content>
