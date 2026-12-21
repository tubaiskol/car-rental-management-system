(() => {
    const normalizePath = (path) => path.toLowerCase().replace(/\.aspx$/, '').replace(/\/default$/, '/').replace(/\/$/, '');
    const currentPath = normalizePath(window.location.pathname);

    for (const link of document.querySelectorAll('.workspace-link')) {
        if (normalizePath(link.pathname) === currentPath) {
            link.setAttribute('aria-current', 'page');
        }
    }

    const menu = document.querySelector('#workspace-menu-button');
    const workspaceNavigation = document.querySelector('#workspace-navigation');
    if (menu && workspaceNavigation) {
        const drawerClose = document.querySelector('#workspace-drawer-close');
        const backdrop = document.querySelector('#workspace-backdrop');
        const compact = window.matchMedia('(max-width: 760px)');
        const background = document.querySelectorAll('.skip-link, .app-header, .body-content, .app-footer');
        const navigationLinks = workspaceNavigation.querySelectorAll('a[href]');
        workspaceNavigation.closest('.app-shell').classList.add('has-workspace-drawer');

        function setMenu(open) {
            menu.hidden = !compact.matches;
            menu.setAttribute('aria-expanded', String(open));
            workspaceNavigation.hidden = compact.matches && !open;
            drawerClose.hidden = backdrop.hidden = !open;
            background.forEach((element) => { element.inert = open; });
            document.body.classList.toggle('workspace-drawer-open', open);
        }

        function closeMenu() {
            setMenu(false);
            menu.focus();
        }

        menu.addEventListener('click', () => {
            setMenu(true);
            drawerClose.focus();
        });
        drawerClose.addEventListener('click', closeMenu);
        backdrop.addEventListener('click', closeMenu);
        compact.addEventListener('change', () => {
            const restoreFocus = compact.matches && workspaceNavigation.contains(document.activeElement);
            const focusDashboard = !compact.matches && (document.activeElement === menu || document.activeElement === drawerClose);
            setMenu(false);
            if (restoreFocus) menu.focus();
            if (focusDashboard) navigationLinks[0].focus();
        });
        workspaceNavigation.addEventListener('keydown', (event) => {
            if (menu.getAttribute('aria-expanded') !== 'true') return;
            if (event.key === 'Escape') {
                event.preventDefault();
                closeMenu();
            }
            if (event.key === 'Tab') {
                const firstLink = navigationLinks[0];
                const lastLink = navigationLinks[navigationLinks.length - 1];
                if (event.shiftKey && document.activeElement === firstLink) {
                    event.preventDefault();
                    lastLink.focus();
                } else if (!event.shiftKey && document.activeElement === lastLink) {
                    event.preventDefault();
                    firstLink.focus();
                }
            }
        });
        setMenu(false);
    }

    const feedback = document.querySelector('.workflow-feedback, .admin-alert[role="alert"]');
    if (feedback) feedback.focus();


    const billingForm = document.querySelector('.billing-form');
    if (billingForm) {
        // Work in hundredths so previews retain the precision accepted by the SQL procedures.
        function readAmount(value, decimalSeparator, limit) {
            const text = value.trim();
            const [whole, fraction = '', extra] = text.split(text.includes('.') ? '.' : decimalSeparator);
            if (extra !== undefined || !/^\d*$/.test(whole) || !/^\d{0,2}$/.test(fraction) ||
                (whole.length === 0 && fraction.length === 0)) {
                return null;
            }
            const amount = BigInt(whole || '0') * 100n + BigInt(fraction.padEnd(2, '0'));
            return amount <= limit ? amount : null;
        }

        const paymentLimit = 99999999999999999999999n;
        const fuelLimit = 999999999999n;
        const decimalSeparator = billingForm.dataset.billingDecimal || '.';
        const numberFormat = new Intl.NumberFormat(billingForm.dataset.billingCulture || document.documentElement.lang || 'en');
        const baseAmount = readAmount(billingForm.dataset.billingBase || '', '.', paymentLimit);

        function formatAmount(amount) {
            return numberFormat.format(amount / 100n) + decimalSeparator + (amount % 100n).toString().padStart(2, '0');
        }

        const fuelFee = billingForm.querySelector('[data-fuel-fee]');
        if (fuelFee && baseAmount !== null) {
            const total = billingForm.querySelector('[data-invoice-total]');
            function updateInvoiceTotal() {
                const fee = fuelFee.value.trim() === '' && !fuelFee.validity.badInput ? 0n : readAmount(fuelFee.value, '.', fuelLimit);
                const allowed = fee !== null && (fee === 0n || billingForm.dataset.fuelShortfall === 'true') &&
                    baseAmount + fee <= paymentLimit;
                total.textContent = allowed ? formatAmount(baseAmount + fee) : 'Unavailable';
            }
            fuelFee.addEventListener('input', updateInvoiceTotal);
            updateInvoiceTotal();
        }

        const method = billingForm.querySelector('[data-payment-method]');
        if (method) {
            const toggle = billingForm.querySelector('[data-payment-method-toggle]');
            const choices = Array.from(toggle.querySelectorAll('input[type="radio"]'));
            const fields = billingForm.querySelectorAll('[data-payment-field]');
            const cash = billingForm.querySelector('[data-cash-received]');
            const change = billingForm.querySelector('[data-change-due]');

            function updateChange() {
                const received = readAmount(cash.value, decimalSeparator, paymentLimit);
                if (method.value !== 'CASH' || baseAmount === null || received === null) {
                    change.textContent = '\u2014';
                } else {
                    change.textContent = received < baseAmount ? 'Insufficient cash' : formatAmount(received - baseAmount);
                }
            }

            function showPaymentFields() {
                choices.forEach((choice) => { choice.checked = choice.value === method.value; });
                fields.forEach((field) => { field.hidden = field.dataset.paymentField !== method.value; });
                updateChange();
            }

            choices.forEach((choice) => choice.addEventListener('change', () => {
                if (choice.checked) {
                    method.value = choice.value;
                    showPaymentFields();
                }
            }));
            method.addEventListener('change', showPaymentFields);
            cash.addEventListener('input', updateChange);
            billingForm.querySelector('[data-payment-method-fallback]').hidden = true;
            toggle.hidden = false;
            showPaymentFields();
        }
    }

    const defaultPageSize = 15;
    for (const table of document.querySelectorAll('.paged-table')) {
        const rows = Array.from(table.tBodies).flatMap((body) => Array.from(body.rows));
        if (rows.length <= defaultPageSize) continue;

        let pageSize = defaultPageSize;

        const container = table.closest('.table-responsive') || table;
        let page = 0;
        const indexedText = rows.map((row) => row.textContent.toLocaleLowerCase());
        const toolbar = document.createElement('div');
        toolbar.className = 'table-toolbar';
        const filterLabel = document.createElement('label');
        filterLabel.textContent = 'Filter rows';
        const input = document.createElement('input');
        input.type = 'search';
        input.className = 'form-control';
        input.autocomplete = 'off';
        filterLabel.append(input);
        const sizeLabel = document.createElement('label');
        sizeLabel.textContent = 'Rows per page';
        const size = document.createElement('select');
        size.className = 'form-select';
        for (const count of [15, 25, 50]) {
            const option = document.createElement('option');
            option.value = String(count);
            option.textContent = String(count);
            size.append(option);
        }
        sizeLabel.append(size);
        toolbar.append(filterLabel, sizeLabel);
        container.before(toolbar);

        const navigation = document.createElement('nav');
        navigation.className = 'table-pagination';
        navigation.setAttribute('aria-label', 'Table pagination');
        const summary = document.createElement('span');
        summary.setAttribute('aria-live', 'polite');
        summary.setAttribute('aria-atomic', 'true');
        const previous = pageButton('Previous', -1);
        const next = pageButton('Next', 1);
        const buttons = document.createElement('div');
        buttons.append(previous, next);
        navigation.append(summary, buttons);
        container.after(navigation);

        function pageButton(label, offset) {
            const button = document.createElement('button');
            button.className = 'btn btn-outline-secondary';
            button.type = 'button';
            button.textContent = label;
            button.addEventListener('click', () => {
                page += offset;
                update();
            });
            return button;
        }

        function update() {
            const query = input.value.trim().toLocaleLowerCase();
            const matches = rows.filter((_, index) => indexedText[index].includes(query));
            const start = page * pageSize;
            const visible = new Set(matches.slice(start, start + pageSize));
            rows.forEach((row) => { row.hidden = !visible.has(row); });
            summary.textContent = matches.length
                ? `${start + 1}–${start + visible.size} of ${matches.length}`
                : 'No matching rows';
            previous.disabled = page === 0;
            next.disabled = start + pageSize >= matches.length;
        }

        input.addEventListener('input', () => {
            page = 0;
            update();
        });
        size.addEventListener('change', () => {
            pageSize = Number(size.value);
            page = 0;
            update();
        });
        input.addEventListener('keydown', (event) => {
            if (event.key === 'Enter') event.preventDefault();
        });
        update();
    }

    // Move audit details after pagination has indexed the original entry rows and values.
    for (const details of document.querySelectorAll('.audit-details')) {
        const entry = details.closest('tr');
        const summary = details.querySelector('summary');
        const comparison = details.querySelector('.audit-comparison');
        const detailRow = entry.parentNode.insertRow(entry.sectionRowIndex + 1);
        detailRow.className = 'audit-detail-row';
        detailRow.hidden = !details.open;
        const cell = detailRow.insertCell();
        cell.colSpan = entry.cells.length;
        cell.append(comparison);
        summary.setAttribute('aria-controls', comparison.id);
        details.addEventListener('toggle', () => { detailRow.hidden = !details.open; });
    }
})();
