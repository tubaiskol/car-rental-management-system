<%@ Page Title="Create reservation" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="CreateReservation.aspx.cs" Inherits="CarRental.Web.CreateReservation" %>
<%@ Register TagPrefix="rental" Namespace="CarRental.Web" Assembly="CarRental.Web" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <h1>Access denied</h1>
            <p>Reservation creation is available to rental agents.</p>
            <asp:HyperLink runat="server" NavigateUrl="~/">Back to dashboard</asp:HyperLink>
        </asp:PlaceHolder>

        <asp:Panel ID="ReservationPanel" runat="server" Visible="false" DefaultButton="ReserveButton">
            <header class="workspace-page-heading">
                <h1>Create reservation</h1>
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
                    <h2 id="reserve-summary">Vehicle &amp; Dates Summary</h2>
                    <asp:PlaceHolder ID="VehicleSummary" runat="server" Visible="false">
                        <rental:VehiclePhoto ID="SummaryPhoto" runat="server" />
                        <dl class="rental-reading-summary reservation-summary">
                            <div><dt>Vehicle</dt><dd><asp:Literal ID="VehicleName" runat="server" Mode="Encode" /></dd></div>
                            <div><dt>Plate</dt><dd><asp:Literal ID="VehiclePlate" runat="server" Mode="Encode" /></dd></div>
                            <div><dt>Pickup</dt><dd><asp:Literal ID="SummaryPickup" runat="server" Mode="Encode" /></dd></div>
                            <div><dt>Return</dt><dd><asp:Literal ID="SummaryReturn" runat="server" Mode="Encode" /></dd></div>
                            <div><dt>Duration</dt><dd><asp:Literal ID="SummaryDuration" runat="server" Mode="Encode" /></dd></div>
                            <div class="reservation-estimate"><dt>Estimated base total</dt><dd><asp:Literal ID="SummaryEstimate" runat="server" Mode="Encode" /></dd></div>
                        </dl>
                    </asp:PlaceHolder>
                    <% if (!VehicleSummary.Visible) { %>
                        <p class="rental-form-context">Choose an available vehicle to preview its rental estimate.</p>
                    <% } %>
                    <details class="rental-reservation-dates" <%= VehicleSummary.Visible ? "" : "open" %>>
                        <summary>Vehicle ID and dates</summary>
                        <asp:Panel runat="server" CssClass="rental-fields" DefaultButton="RefreshQuoteButton">
                            <div>
                                <asp:Label runat="server" AssociatedControlID="VehicleInput" CssClass="form-label" Text="Vehicle ID" />
                                <asp:TextBox ID="VehicleInput" runat="server" inputmode="numeric" CssClass="form-control" MaxLength="10" />
                                <asp:HyperLink runat="server" NavigateUrl="~/VehicleSearch" CssClass="form-text">Find an available vehicle</asp:HyperLink>
                            </div>
                            <div>
                                <asp:Label runat="server" AssociatedControlID="PickupInput" CssClass="form-label" Text="Pickup date and time" />
                                <asp:TextBox ID="PickupInput" runat="server" TextMode="DateTimeLocal" step="1" CssClass="form-control" />
                            </div>
                            <div>
                                <asp:Label runat="server" AssociatedControlID="ReturnInput" CssClass="form-label" Text="Return date and time" />
                                <asp:TextBox ID="ReturnInput" runat="server" TextMode="DateTimeLocal" step="1" CssClass="form-control" />
                            </div>
                            <div>
                                <asp:Button ID="RefreshQuoteButton" runat="server" Text="Update estimate" CssClass="btn btn-outline-secondary" />
                            </div>
                        </asp:Panel>
                    </details>
                </section>
                <section class="workspace-card rental-form-card" aria-labelledby="reserve-details">
                    <h2 id="reserve-details">Reservation Details</h2>
                    <div class="rental-fields">
                        <div class="rental-field-wide">
                            <asp:Label runat="server" AssociatedControlID="CustomerInput" CssClass="form-label" Text="Customer" />
                            <asp:DropDownList ID="CustomerInput" runat="server" CssClass="form-select" AppendDataBoundItems="true"
                                DataTextField="DisplayName" DataValueField="CustomerID">
                                <asp:ListItem Value="" Text="Choose a customer" />
                            </asp:DropDownList>
                        </div>
                    </div>
                    <fieldset class="rental-fieldset">
                        <legend>Optional Services</legend>
                        <asp:Label runat="server" AssociatedControlID="ServicesInput" CssClass="form-label" Text="Service IDs and quantities" />
                        <asp:TextBox ID="ServicesInput" runat="server" TextMode="MultiLine" Rows="3" CssClass="form-control"
                            aria-describedby="reservation-services-help" />
                        <p id="reservation-services-help" class="form-text mb-0">Enter a service ID and quantity separated by a comma, one service per line (e.g. 1, 1). Leave blank if no additional services are needed.</p>
                    </fieldset>
                    <div>
                        <asp:Label runat="server" AssociatedControlID="ReservationNotesInput" CssClass="form-label" Text="Pickup notes (optional)" />
                        <asp:TextBox ID="ReservationNotesInput" runat="server" TextMode="MultiLine" Rows="3" CssClass="form-control"
                            aria-describedby="reservation-notes-help" />
                        <p id="reservation-notes-help" class="form-text">Prefills the pickup form in this sign-in session. Up to 500 characters.</p>
                    </div>
                    <asp:Button ID="ReserveButton" runat="server" Text="Confirm reservation" CssClass="btn btn-primary w-100" OnClick="ReserveButton_Click" />
                </section>
            </div>
        </asp:Panel>
    </main>
</asp:Content>
