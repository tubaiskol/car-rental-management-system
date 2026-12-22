<%@ Page Title="Audit Log" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="AuditLog.aspx.cs" Inherits="CarRental.Web.AuditLog" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <main>
        <asp:PlaceHolder ID="AccessDenied" runat="server" Visible="false">
            <section class="workspace-card access-denied-card" role="alert">
                <div class="access-denied-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg></div>
                <h1>Access Denied</h1>
                <p>The audit log is available to branch administrators.</p>
                <asp:HyperLink runat="server" NavigateUrl="~/" CssClass="btn btn-primary">Back to dashboard</asp:HyperLink>
            </section>
        </asp:PlaceHolder>

        <asp:Panel ID="AuditPanel" runat="server" Visible="false" DefaultButton="ApplyFiltersButton">
            <header class="workspace-page-heading">
                <h1>Audit Log</h1>
                <p>Review recorded updates and deletions, including the values before and after each change.</p>
            </header>

            <section class="workspace-card audit-filter-card" aria-labelledby="audit-filters-heading">
                <h2 id="audit-filters-heading">Filter records</h2>
                <div class="audit-filters">
                    <div>
                        <asp:Label runat="server" AssociatedControlID="TableInput" CssClass="form-label" Text="Table name" />
                        <asp:DropDownList ID="TableInput" runat="server" CssClass="form-select"
                            AppendDataBoundItems="true" DataTextField="TableName" DataValueField="TableName">
                            <asp:ListItem Value="" Text="All tables" />
                        </asp:DropDownList>
                    </div>
                    <div>
                        <asp:Label runat="server" AssociatedControlID="ActionInput" CssClass="form-label" Text="Action type" />
                        <asp:DropDownList ID="ActionInput" runat="server" CssClass="form-select">
                            <asp:ListItem Value="" Text="All actions" />
                            <asp:ListItem Value="UPDATE" Text="Update" />
                            <asp:ListItem Value="DELETE" Text="Delete" />
                        </asp:DropDownList>
                    </div>
                    <div>
                        <asp:Label runat="server" AssociatedControlID="FromDateInput" CssClass="form-label" Text="Start date" />
                        <asp:TextBox ID="FromDateInput" runat="server" TextMode="Date" CssClass="form-control" />
                    </div>
                    <div>
                        <asp:Label runat="server" AssociatedControlID="ThroughDateInput" CssClass="form-label" Text="End date (inclusive)" />
                        <asp:TextBox ID="ThroughDateInput" runat="server" TextMode="Date" CssClass="form-control" />
                    </div>
                    <asp:Button ID="ApplyFiltersButton" runat="server" Text="Apply filters" CssClass="btn btn-primary"
                        OnClick="ApplyFiltersButton_Click" />
                </div>
                <asp:Label ID="AuditError" runat="server" Visible="false" role="alert" tabindex="-1" CssClass="alert admin-alert d-block" />
            </section>

            <asp:PlaceHolder ID="AuditResults" runat="server" Visible="false">
                <section class="workspace-card admin-list-card audit-log-card" aria-labelledby="audit-history">
                    <header class="admin-card-heading">
                        <h2 id="audit-history">Activity history</h2>
                        <p role="status"><asp:Literal ID="ResultsSummary" runat="server" Mode="Encode" /></p>
                    </header>
                    <div class="table-responsive admin-table-scroll">
                        <asp:GridView ID="AuditGrid" runat="server" AutoGenerateColumns="false" EnableViewState="false"
                            CssClass="paged-table table table-sm align-middle admin-table audit-table" GridLines="None">
                            <HeaderStyle CssClass="table-light" />
                            <RowStyle CssClass="audit-entry" />
                            <Columns>
                                <asp:TemplateField HeaderText="Timestamp" ItemStyle-CssClass="audit-timestamp">
                                    <ItemTemplate><%#: FormatTimestamp(Eval("ChangedAt")) %></ItemTemplate>
                                </asp:TemplateField>
                                <asp:BoundField DataField="TableName" HeaderText="Table name" ItemStyle-CssClass="audit-table-name" />
                                <asp:TemplateField HeaderText="Action" ItemStyle-CssClass="audit-action">
                                    <ItemTemplate>
                                        <span class="admin-pill <%# AuditActionClass(Eval("ActionType")) %>"><%#: Eval("ActionType") %></span>
                                    </ItemTemplate>
                                </asp:TemplateField>
                                <asp:BoundField DataField="ChangedBy" HeaderText="User" ItemStyle-CssClass="audit-user" />
                                <asp:BoundField DataField="RecordKey" HeaderText="Record ID" ItemStyle-CssClass="audit-record" />
                                <asp:TemplateField HeaderText="Details" ItemStyle-CssClass="audit-detail-toggle">
                                    <ItemTemplate>
                                        <details class="audit-details">
                                            <summary>
                                                <span class="audit-details-closed">View details</span>
                                                <span class="audit-details-open">Hide details</span>
                                            </summary>
                                            <div class="audit-comparison" id='<%# Eval("AuditLogID", "audit-values-{0}") %>'>
                                                <div class="audit-value-card">
                                                    <h3>Old Values</h3>
                                                    <pre class="audit-values"><%#: Eval("OldValues") %></pre>
                                                </div>
                                                <div class="audit-value-card">
                                                    <h3>New Values</h3>
                                                    <pre class="audit-values"><%#: Eval("NewValues") == DBNull.Value ? "No values after deletion." : Eval("NewValues") %></pre>
                                                </div>
                                            </div>
                                        </details>
                                    </ItemTemplate>
                                </asp:TemplateField>
                            </Columns>
                        </asp:GridView>
                    </div>
                </section>
            </asp:PlaceHolder>
        </asp:Panel>
    </main>
</asp:Content>
