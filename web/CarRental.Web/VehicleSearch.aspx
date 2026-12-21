<%@ Page Title="Find available vehicles" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="VehicleSearch.aspx.cs" Inherits="CarRental.Web.VehicleSearch" %>
<%@ Register TagPrefix="rental" Namespace="CarRental.Web" Assembly="CarRental.Web" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <h1>Access denied</h1>
            <p>Vehicle search is available to rental agents.</p>
            <asp:HyperLink runat="server" NavigateUrl="~/">Back to dashboard</asp:HyperLink>
        </asp:PlaceHolder>

        <asp:Panel ID="SearchPanel" runat="server" Visible="false" DefaultButton="SearchButton">
            <header class="workspace-page-heading">
                <h1>Find available vehicles</h1>
                <p>Search available fleet vehicles for the requested rental dates.</p>
            </header>
            <section class="workspace-card rental-filter-card" aria-labelledby="search-filters">
                <h2 id="search-filters">Search filters</h2>
                <div class="rental-search-filters">
                    <div>
                        <asp:Label runat="server" AssociatedControlID="PickupInput" CssClass="form-label" Text="Pickup date and time" />
                        <asp:TextBox ID="PickupInput" runat="server" TextMode="DateTimeLocal" CssClass="form-control" />
                    </div>
                    <div>
                        <asp:Label runat="server" AssociatedControlID="ReturnInput" CssClass="form-label" Text="Return date and time" />
                        <asp:TextBox ID="ReturnInput" runat="server" TextMode="DateTimeLocal" CssClass="form-control" />
                    </div>
                    <div>
                        <asp:Label runat="server" AssociatedControlID="CategoryInput" CssClass="form-label" Text="Vehicle category" />
                        <asp:DropDownList ID="CategoryInput" runat="server" CssClass="form-select"
                            AppendDataBoundItems="true" DataTextField="CategoryName" DataValueField="VehicleCategoryID">
                            <asp:ListItem Text="All categories" Value="" />
                        </asp:DropDownList>
                    </div>
                    <div>
                        <asp:Label runat="server" AssociatedControlID="SearchTextInput" CssClass="form-label" Text="Make, model or plate" />
                        <asp:TextBox ID="SearchTextInput" runat="server" CssClass="form-control" MaxLength="100" />
                    </div>
                    <div>
                        <asp:Label runat="server" AssociatedControlID="MaxRateInput" CssClass="form-label" Text="Maximum daily rate" />
                        <asp:TextBox ID="MaxRateInput" runat="server" TextMode="Number" min="0" max="9999999999.99" step="0.01" CssClass="form-control" />
                    </div>
                    <asp:Button ID="SearchButton" runat="server" Text="Search" CssClass="btn btn-primary" OnClick="SearchButton_Click" />
                </div>
                <asp:Label ID="SearchError" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />
            </section>
            <div class="rental-results-heading">
                <div>
                    <h2 id="vehicle-search-results">Search results</h2>
                    <p role="status"><asp:Literal ID="ResultsSummary" runat="server" Mode="Encode" /></p>
                </div>
                <div class="rental-sort">
                    <asp:Label runat="server" AssociatedControlID="SortInput" CssClass="form-label" Text="Sort by" />
                    <asp:DropDownList ID="SortInput" runat="server" CssClass="form-select" AutoPostBack="true" OnSelectedIndexChanged="SortInput_Changed">
                        <asp:ListItem Value="PRICE_ASC" Text="Daily rate, lowest first" />
                        <asp:ListItem Value="PRICE_DESC" Text="Daily rate, highest first" />
                        <asp:ListItem Value="NAME_ASC" Text="Make and model, A to Z" />
                    </asp:DropDownList>
                </div>
            </div>
            <asp:Panel ID="ResultsPanel" runat="server" Visible="false" role="region" aria-labelledby="vehicle-search-results">
                <asp:GridView ID="VehicleResultsGrid" runat="server" AutoGenerateColumns="false" EnableViewState="false"
                    CssClass="vehicle-result-grid" GridLines="None" ShowHeader="false" role="presentation">
                    <EmptyDataTemplate>
                        <div class="workspace-card rental-empty">
                            <h3>No vehicles found</h3>
                            <p>Try different dates or broaden the filters to see more vehicles.</p>
                        </div>
                    </EmptyDataTemplate>
                    <Columns>
                        <asp:TemplateField>
                            <ItemTemplate>
                                <article class="workspace-card vehicle-result">
                                    <rental:VehiclePhoto runat="server" Make='<%# Eval("Make") %>' Model='<%# Eval("Model") %>' Category='<%# Eval("CategoryName") %>' />
                                    <div class="vehicle-result-copy">
                                        <span class="vehicle-plate"><%#: Eval("RegistrationPlate") %></span>
                                        <h3><%#: Eval("Make") %> <%#: Eval("Model") %></h3>
                                        <p><%#: Eval("CategoryName") %></p>
                                        <div class="vehicle-result-rate"><strong><%#: Eval("DailyRate", "{0:N2}") %></strong> / day</div>
                                        <p>Estimated total <strong><%#: Eval("BaseRentalEstimate", "{0:N2}") %></strong> · <%#: Eval("BillableDays") %> billable day(s)</p>
                                        <asp:HyperLink runat="server" CssClass="btn btn-primary w-100"
                                            NavigateUrl='<%# GetReservationUrl((int)Eval("VehicleID")) %>'>Reserve</asp:HyperLink>
                                    </div>
                                </article>
                            </ItemTemplate>
                        </asp:TemplateField>
                    </Columns>
                </asp:GridView>
                <asp:PlaceHolder ID="PageNavigation" runat="server" Visible="false">
                    <nav aria-label="Vehicle search pages" class="rental-pager">
                        <asp:Button ID="PreviousPageButton" runat="server" Text="Previous" CssClass="btn btn-sm btn-outline-secondary"
                            OnClick="PreviousPageButton_Click" />
                        <rental:RentalPageNumbers ID="SearchPages" runat="server" />
                        <asp:Button ID="NextPageButton" runat="server" Text="Next" CssClass="btn btn-sm btn-outline-secondary"
                            OnClick="NextPageButton_Click" />
                    </nav>
                </asp:PlaceHolder>
            </asp:Panel>
        </asp:Panel>
    </main>
</asp:Content>
