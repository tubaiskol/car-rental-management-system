<%@ Page Language="C#" AutoEventWireup="true" CodeBehind="Login.aspx.cs" Inherits="CarRental.Web.Login" %>

<!DOCTYPE html>
<html lang="en">
<head runat="server">
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>Sign in | CarDone</title>
    <link rel="preconnect" href="https://fonts.googleapis.com" />
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin="anonymous" />
    <link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Montserrat:wght@700;800&amp;family=Plus+Jakarta+Sans:wght@400;500;600;700&amp;display=swap" />
    <link href="<%= VersionedUrl("~/Content/Images/favicon.png") %>" rel="icon" type="image/png" />
    <link href="<%= VersionedUrl("~/favicon.ico") %>" rel="shortcut icon" sizes="any" />
    <link href="<%= VersionedUrl("~/Content/Images/favicon.jpeg") %>" rel="apple-touch-icon" />
    <link runat="server" href="~/Content/Images/login_page_background.jpeg" rel="preload" as="image" fetchpriority="high" />
    <link href="<%= VersionedUrl("~/Content/Site.css") %>" rel="stylesheet" />
</head>
<body class="auth-page">
    <main class="auth-layout">
        <section class="auth-hero" aria-label="CarDone workspace overview">
            <div class="auth-brand">
                <span class="auth-brand-mark" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M19 17h2c.6 0 1-.4 1-1v-3c0-.9-.7-1.7-1.5-1.9C18.7 10.6 16 10 16 10s-1.3-1.4-2.2-2.3c-.5-.4-1.1-.7-1.8-.7H5c-.6 0-1.1.4-1.4.9l-1.5 2.8C1.4 11.3 1 12.1 1 13v3c0 .6.4 1 1 1h2"/><circle cx="7" cy="17" r="2"/><path d="M9 17h6"/><circle cx="17" cy="17" r="2"/></svg>
                </span>
                <span class="auth-brand-name">Car<span>Done</span></span>
            </div>
            <div class="auth-hero-copy">
                <p class="auth-eyebrow"><span></span>Rentals &nbsp;/&nbsp; Fleet &nbsp;/&nbsp; Billing</p>
                <h2 class="auth-hero-title">Drive every branch<br />forward.</h2>
                <p class="auth-hero-sub">Manage reservations, vehicle handovers, maintenance, and billing from one unified workspace.</p>
            </div>
            <p class="auth-copyright">&copy; 2026 CarDone. All rights reserved.</p>
        </section>

        <div class="auth-card-slot">
            <form id="LoginForm" runat="server" class="auth-form" defaultbutton="SignInButton">
                <p class="auth-card-eyebrow">Employee access</p>
                <h1>Welcome back</h1>
                <p class="auth-intro">Sign in to open your branch workspace.</p>
                <asp:PlaceHolder ID="SignedOutMessage" runat="server" Visible="false">
                    <p class="auth-notice" role="status">You have been signed out.</p>
                </asp:PlaceHolder>
                <asp:Label ID="ErrorMessage" runat="server" role="alert" CssClass="auth-error" />
                <div class="auth-field">
                    <asp:Label runat="server" AssociatedControlID="EmailInput" Text="Work email" />
                    <asp:TextBox ID="EmailInput" runat="server" TextMode="Email" MaxLength="254" autocomplete="username" placeholder="Enter your work email" />
                </div>
                <div class="auth-field">
                    <asp:Label runat="server" AssociatedControlID="PasswordInput" Text="Password" />
                    <div class="auth-password-wrap">
                        <asp:TextBox ID="PasswordInput" runat="server" TextMode="Password" autocomplete="current-password" placeholder="Enter your password" />
                        <button type="button" class="auth-eye-btn" id="TogglePasswordBtn" aria-label="Show password" aria-pressed="false">
                            <svg class="eye-open" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12Z"/><circle cx="12" cy="12" r="3"/></svg>
                            <svg class="eye-closed" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" hidden><path d="M9.88 9.88a3 3 0 1 0 4.24 4.24"/><path d="M10.73 5.08A10.43 10.43 0 0 1 12 5c7 0 10 7 10 7a13.16 13.16 0 0 1-1.67 2.68"/><path d="M6.61 6.61A13.526 13.526 0 0 0 2 12s3 7 10 7a9.74 9.74 0 0 0 5.39-1.61"/><line x1="2" y1="2" x2="22" y2="22"/></svg>
                        </button>
                    </div>
                </div>
                <asp:Button ID="SignInButton" runat="server" Text="Sign in →" CssClass="auth-submit" OnClick="SignInButton_Click" />
                <p class="auth-help">Need assistance? <a runat="server" href="~/Contact">Contact Workspace Help</a></p>
            </form>
        </div>
    </main>
    <script>
        (function () {
            var btn = document.getElementById('TogglePasswordBtn');
            var input = document.getElementById('<%= PasswordInput.ClientID %>');
            if (!btn || !input) return;
            var openIcon = btn.querySelector('.eye-open');
            var closedIcon = btn.querySelector('.eye-closed');
            btn.addEventListener('click', function () {
                var showing = input.type === 'text';
                input.type = showing ? 'password' : 'text';
                btn.setAttribute('aria-pressed', showing ? 'false' : 'true');
                btn.setAttribute('aria-label', showing ? 'Show password' : 'Hide password');
                if (openIcon) openIcon.hidden = !showing;
                if (closedIcon) closedIcon.hidden = showing;
            });
        })();
    </script>
</body>
</html>
