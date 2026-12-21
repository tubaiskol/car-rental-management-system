<%@ Page Language="C#" AutoEventWireup="true" CodeBehind="Login.aspx.cs" Inherits="CarRental.Web.Login" %>

<!DOCTYPE html>
<html lang="en">
<head runat="server">
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>Sign in | CarDone</title>
    <link rel="preconnect" href="https://fonts.googleapis.com" />
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin="anonymous" />
    <link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Montserrat:wght@700&amp;family=Plus+Jakarta+Sans:wght@400;500;600&amp;display=swap" />
    <link runat="server" href="~/Content/Images/favicon.jpeg" rel="icon" type="image/jpeg" />
    <link runat="server" href="~/Content/Images/login_page_background.jpeg" rel="preload" as="image" fetchpriority="high" />
    <link runat="server" href="~/Content/Site.css" rel="stylesheet" />
</head>
<body class="auth-page">
    <main class="auth-layout">
        <form id="LoginForm" runat="server" class="auth-form" defaultbutton="SignInButton">
            <div class="auth-logo">
                <img src="<%: ResolveUrl("~/Content/Images/car_done_logo.png") %>" alt="CarDone" width="200" height="200" />
            </div>
            <h1>Sign in</h1>
            <p class="auth-intro">Use your employee account to open your workspace.</p>
            <asp:PlaceHolder ID="SignedOutMessage" runat="server" Visible="false">
                <p class="auth-notice" role="status">You have been signed out.</p>
            </asp:PlaceHolder>
            <asp:Label ID="ErrorMessage" runat="server" role="alert" CssClass="auth-error" />
            <div class="auth-field">
                <asp:Label runat="server" AssociatedControlID="EmailInput" Text="Work email" />
                <asp:TextBox ID="EmailInput" runat="server" TextMode="Email" MaxLength="254" autocomplete="username" />
            </div>
            <div class="auth-field">
                <asp:Label runat="server" AssociatedControlID="PasswordInput" Text="Password" />
                <asp:TextBox ID="PasswordInput" runat="server" TextMode="Password" autocomplete="current-password" />
            </div>
            <asp:Button ID="SignInButton" runat="server" Text="Sign in" CssClass="auth-submit" OnClick="SignInButton_Click" />
            <p class="auth-help"><a runat="server" href="~/Contact">Workspace Help</a></p>
        </form>
    </main>
</body>
</html>
