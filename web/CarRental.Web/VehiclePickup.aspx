<%@ Page Title="Vehicle pickup" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="VehiclePickup.aspx.cs" Inherits="CarRental.Web.VehiclePickup" %>
<%@ Register TagPrefix="rental" Namespace="CarRental.Web" Assembly="CarRental.Web" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <h1>Access denied</h1>
            <p>Vehicle pickup is available to rental agents.</p>
            <asp:HyperLink runat="server" NavigateUrl="~/">Back to dashboard</asp:HyperLink>
        </asp:PlaceHolder>

        <asp:PlaceHolder ID="PickupContent" runat="server" Visible="false">
            <header class="workspace-page-heading">
                <h1>Vehicle pickup</h1>
                <p>Select a confirmed reservation to record the handover and start the rental.</p>
            </header>
            <asp:PlaceHolder ID="SuccessPanel" runat="server" Visible="false">
                <section class="alert rental-success workflow-feedback" role="status" tabindex="-1">
                    <h2 class="h5">Pickup completed</h2>
                    <p class="mb-0"><asp:Literal ID="SuccessMessage" runat="server" Mode="Encode" /></p>
                </section>
            </asp:PlaceHolder>
            <asp:PlaceHolder ID="RollbackPanel" runat="server" Visible="false">
                <section class="alert admin-alert workflow-feedback" role="alert" tabindex="-1">
                    <h2 class="h5">Pickup rolled back</h2>
                    <p><asp:Literal ID="RollbackReason" runat="server" Mode="Encode" /></p>
                    <p class="mb-0">No rental or pickup inspection was saved for this attempt.</p>
                </section>
            </asp:PlaceHolder>
            <asp:Label ID="ErrorMessage" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />

            <asp:PlaceHolder ID="QueuePanel" runat="server" Visible="false">
                <section class="workspace-card admin-list-card rental-queue" aria-labelledby="pickup-queue">
                    <header class="admin-card-heading rental-queue-heading">
                        <h2 id="pickup-queue">Approved Reservations Queue</h2>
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
                    <div class="table-responsive admin-table-scroll" role="region" aria-labelledby="pickup-queue" tabindex="0">
                        <asp:GridView ID="PickupQueueGrid" runat="server" AutoGenerateColumns="false" EnableViewState="false"
                            CssClass="table table-sm align-middle admin-table rental-queue-table" GridLines="None">
                            <HeaderStyle CssClass="table-light" />
                            <EmptyDataTemplate><div class="rental-empty"><h3>No reservations waiting for pickup</h3></div></EmptyDataTemplate>
                            <Columns>
                                    <asp:BoundField DataField="ReservationID" HeaderText="Reservation ID" />
                                    <asp:BoundField DataField="CustomerName" HeaderText="Customer" />
                                    <asp:BoundField DataField="RegistrationPlate" HeaderText="Plate" />
                                    <asp:BoundField DataField="PlannedPickupAt" HeaderText="Planned pickup" DataFormatString="{0:yyyy-MM-dd HH:mm}" />
                                    <asp:BoundField DataField="PlannedReturnAt" HeaderText="Planned return" DataFormatString="{0:yyyy-MM-dd HH:mm}" />
                                    <asp:BoundField DataField="OperationalStatus" HeaderText="Vehicle status" />
                                    <asp:TemplateField HeaderText="Action">
                                        <ItemTemplate>
                                            <asp:HyperLink runat="server" CssClass="btn btn-sm btn-outline-secondary queue-selection"
                                                NavigateUrl='<%# QueueSelectionUrl((int)Eval("ReservationID")) %>'
                                                aria-current='<%# IsQueueSelection((int)Eval("ReservationID")) ? "true" : "false" %>'
                                                Text='<%# IsQueueSelection((int)Eval("ReservationID")) ? "Selected" : "Select" %>' />
                                        </ItemTemplate>
                                    </asp:TemplateField>
                            </Columns>
                        </asp:GridView>
                    </div>
                    <% if (QueuePages.HasPages) { %>
                        <footer class="rental-pager-footer">
                            <p role="status"><asp:Literal ID="QueueRange" runat="server" Mode="Encode" /></p>
                            <nav class="rental-pager" aria-label="Pickup queue pages">
                                <rental:RentalPageNumbers ID="QueuePages" runat="server" ShowEdges="true" />
                            </nav>
                        </footer>
                    <% } %>
                </section>
            </asp:PlaceHolder>

            <div class="rental-editor-anchor" id="pickup-handover">
                <asp:Panel ID="FormPanel" runat="server" Visible="false" CssClass="workspace-card rental-form-card rental-handover" DefaultButton="PickupButton">
                    <h2>Pick-up Handover Form</h2>
                    <p class="rental-form-context"><asp:Literal ID="ReservationHeading" runat="server" Mode="Encode" /></p>
                    <div class="rental-inspection-layout">
                        <section class="rental-inspection-summary" aria-label="Selected vehicle and reservation">
                            <h3>Selected vehicle and reservation</h3>
                            <dl class="rental-reading-summary">
                                <div><dt>Customer</dt><dd><asp:Literal ID="CustomerName" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Vehicle plate</dt><dd><asp:Literal ID="RegistrationPlate" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Planned pickup</dt><dd><asp:Literal ID="PlannedPickup" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Planned return</dt><dd><asp:Literal ID="PlannedReturn" runat="server" Mode="Encode" /></dd></div>
                                <div><dt>Last recorded odometer</dt><dd><asp:Literal ID="RecordedOdometer" runat="server" Mode="Encode" /></dd></div>
                            </dl>
                        </section>
                        <section>
                            <h3>Handover readings</h3>
                            <div class="rental-fields">
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="OdometerInput" CssClass="form-label" Text="Pickup odometer (km)" />
                                    <asp:TextBox ID="OdometerInput" runat="server" TextMode="Number" min="0" max="2147483647" step="1" CssClass="form-control" />
                                </div>
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="FuelInput" CssClass="form-label" Text="Fuel level (%)" />
                                    <asp:TextBox ID="FuelInput" runat="server" TextMode="Number" min="0" max="100" step="0.01" CssClass="form-control" />
                                </div>
                                <div>
                                    <asp:Label runat="server" AssociatedControlID="PickupTimeInput" CssClass="form-label" Text="Actual pickup time (optional)" />
                                    <asp:TextBox ID="PickupTimeInput" runat="server" TextMode="DateTimeLocal" step="1" CssClass="form-control"
                                        aria-describedby="pickup-time-help" />
                                    <p id="pickup-time-help" class="form-text mb-0">Leave blank to record the current time.</p>
                                </div>
                                <div class="rental-field-wide">
                                    <asp:Label runat="server" AssociatedControlID="NotesInput" CssClass="form-label" Text="Condition notes (optional)" />
                                    <asp:TextBox ID="NotesInput" runat="server" TextMode="MultiLine" Rows="3" CssClass="form-control" aria-describedby="pickup-notes-help" />
                                    <p id="pickup-notes-help" class="form-text mb-0">Up to 500 characters.</p>
                                </div>
                            </div>
                        </section>
                    </div>
                    <div class="admin-form-actions">
                        <asp:Button ID="PickupButton" runat="server" Text="Confirm pickup" CssClass="btn btn-primary" OnClick="PickupButton_Click" />
                        <asp:HyperLink runat="server" NavigateUrl="~/VehiclePickup" CssClass="btn btn-outline-secondary">Back to pickup queue</asp:HyperLink>
                    </div>
                </asp:Panel>
            </div>
        </asp:PlaceHolder>
    </main>
</asp:Content>
