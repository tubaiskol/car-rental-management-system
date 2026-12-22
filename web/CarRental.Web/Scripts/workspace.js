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

    // Role-scoped quick search in top header bar.
    const headerSearch = document.querySelector('[data-header-search]');
    if (headerSearch) {
        const searchInput = headerSearch.querySelector('[data-header-search-input]');
        const searchMenu = headerSearch.querySelector('[data-header-search-menu]');
        const navItems = Array.from(document.querySelectorAll('#workspace-navigation a.workspace-link[href]')).map((a) => ({
            label: a.textContent.trim(),
            href: a.getAttribute('href'),
            path: normalizePath(a.pathname)
        }));

        const searchableTargets = [
            { path: '/customers', label: 'Search Customers' },
            { path: '/vehiclepickup', label: 'Search Vehicle Pickup' },
            { path: '/fleetvehicles', label: 'Search Fleet Vehicles' },
            { path: '/vehiclemaintenance', label: 'Search Maintenance' }
        ].filter((target) => navItems.some((item) => item.path === target.path))
            .map((target) => ({
                ...target,
                href: navItems.find((item) => item.path === target.path).href
            }));

        function renderHeaderResults(raw) {
            const q = (raw || '').trim();
            const lower = q.toLocaleLowerCase();
            searchMenu.textContent = '';
            const items = [];

            if (q.length > 0) {
                for (const target of searchableTargets) {
                    const sep = target.href.includes('?') ? '&' : '?';
                    items.push({
                        label: `${target.label}: "${q}"`,
                        tag: 'Search',
                        href: `${target.href}${sep}q=${encodeURIComponent(q)}`
                    });
                }
            }

            for (const nav of navItems) {
                if (!lower || nav.label.toLocaleLowerCase().includes(lower)) {
                    items.push({ label: nav.label, tag: 'Page', href: nav.href });
                }
            }

            if (!items.length) {
                const li = document.createElement('li');
                li.className = 'p-2 text-muted small';
                li.textContent = 'No matching workspace pages.';
                searchMenu.append(li);
            } else {
                for (const item of items.slice(0, 8)) {
                    const li = document.createElement('li');
                    const link = document.createElement('a');
                    link.href = item.href;
                    const text = document.createElement('span');
                    text.textContent = item.label;
                    const tag = document.createElement('span');
                    tag.className = 'header-search-tag';
                    tag.textContent = item.tag;
                    link.append(text, tag);
                    li.append(link);
                    searchMenu.append(li);
                }
            }

            searchMenu.hidden = false;
        }

        if (searchInput && searchMenu) {
            searchInput.addEventListener('focus', () => renderHeaderResults(searchInput.value));
            searchInput.addEventListener('input', () => renderHeaderResults(searchInput.value));
            searchInput.addEventListener('keydown', (event) => {
                if (event.key === 'Enter') {
                    event.preventDefault();
                    const firstLink = searchMenu.querySelector('a[href]');
                    if (firstLink) window.location.assign(firstLink.href);
                } else if (event.key === 'Escape') {
                    searchMenu.hidden = true;
                    searchInput.blur();
                }
            });
            document.addEventListener('click', (event) => {
                if (!headerSearch.contains(event.target)) searchMenu.hidden = true;
            });
        }
    }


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

    // Format AuditLog JSON snapshots into clean key-value diffs before moving rows.
    function formatAuditKey(key) {
        return key.replace(/([a-z])([A-Z])/g, '$1 $2').replace(/ID\b/, 'ID');
    }

    function parseJsonObject(text) {
        const trimmed = (text || '').trim();
        if (!trimmed.startsWith('{')) return null;
        try {
            const parsed = JSON.parse(trimmed);
            return parsed && typeof parsed === 'object' && !Array.isArray(parsed) ? parsed : null;
        } catch (error) {
            return null;
        }
    }

    for (const comparison of document.querySelectorAll('.audit-comparison')) {
        const cards = comparison.querySelectorAll('.audit-value-card');
        if (cards.length < 2) continue;
        const oldPre = cards[0].querySelector('.audit-values');
        const newPre = cards[1].querySelector('.audit-values');
        if (!oldPre || !newPre) continue;

        const oldObj = parseJsonObject(oldPre.textContent);
        const newObj = parseJsonObject(newPre.textContent);
        if (!oldObj) continue;

        const keys = Array.from(new Set([...Object.keys(oldObj), ...(newObj ? Object.keys(newObj) : [])]));
        const renderDiffList = (obj, otherObj, highlightClass) => {
            if (!obj) {
                const p = document.createElement('p');
                p.className = 'audit-diff-empty';
                p.textContent = 'Record deleted \u2014 no values after deletion.';
                return p;
            }
            const dl = document.createElement('dl');
            dl.className = 'audit-diff-list';
            for (const key of keys) {
                const val = obj[key];
                const changed = otherObj && JSON.stringify(val) !== JSON.stringify(otherObj[key]);
                const row = document.createElement('div');
                row.className = 'audit-diff-row' + (changed ? ' ' + highlightClass : '');
                const dt = document.createElement('dt');
                dt.textContent = formatAuditKey(key);
                const dd = document.createElement('dd');
                dd.textContent = val === null || val === undefined ? '\u2014' : String(val);
                row.append(dt, dd);
                dl.append(row);
            }
            return dl;
        };

        oldPre.replaceWith(renderDiffList(oldObj, newObj, 'audit-field-old'));
        newPre.replaceWith(renderDiffList(newObj, oldObj, 'audit-field-new'));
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

    const chartDataNode = document.querySelector('#dashboard-chart-data');
    if (chartDataNode) {
        try {
            const data = JSON.parse(chartDataNode.textContent || '{}');
            const locale = data.culture || document.documentElement.lang || 'en';
            const moneyFmt = new Intl.NumberFormat(locale, { minimumFractionDigits: 2, maximumFractionDigits: 2 });
            const intFmt = new Intl.NumberFormat(locale, { maximumFractionDigits: 0 });
            const compactFmt = new Intl.NumberFormat(locale, { notation: 'compact', maximumFractionDigits: 1 });
            const svgNS = 'http://www.w3.org/2000/svg';

            function svgEl(tag, attrs, text) {
                const node = document.createElementNS(svgNS, tag);
                if (attrs) {
                    for (const [k, v] of Object.entries(attrs)) node.setAttribute(k, String(v));
                }
                if (text !== undefined) node.textContent = String(text);
                return node;
            }

            function niceMax(value) {
                if (!value || value <= 0) return 100;
                const exp = Math.pow(10, Math.floor(Math.log10(value)));
                const frac = value / exp;
                const nice = frac <= 1 ? 1 : frac <= 2 ? 2 : frac <= 5 ? 5 : 10;
                return nice * exp;
            }

            function bindTooltip(panel) {
                const tip = document.createElement('div');
                tip.className = 'chart-tooltip';
                tip.hidden = true;
                panel.append(tip);
                return {
                    show(target, title, lines) {
                        tip.textContent = '';
                        const heading = document.createElement('strong');
                        heading.textContent = title;
                        tip.append(heading);
                        for (const line of lines) {
                            const div = document.createElement('div');
                            div.textContent = line;
                            tip.append(div);
                        }
                        tip.hidden = false;
                        const panelRect = panel.getBoundingClientRect();
                        const rect = target.getBoundingClientRect();
                        const left = Math.min(
                            Math.max(8, rect.left - panelRect.left + rect.width / 2 - tip.offsetWidth / 2),
                            Math.max(8, panelRect.width - tip.offsetWidth - 8)
                        );
                        const top = Math.max(4, rect.top - panelRect.top - tip.offsetHeight - 8);
                        tip.style.left = `${left}px`;
                        tip.style.top = `${top}px`;
                    },
                    hide() { tip.hidden = true; }
                };
            }

            function setKpi(key, valueText, subText, positive) {
                const slot = document.querySelector(`[data-kpi="${key}"]`);
                if (!slot) return;
                slot.textContent = '';
                const strong = document.createElement('strong');
                strong.textContent = valueText;
                const sub = document.createElement('span');
                sub.textContent = subText;
                if (positive) sub.className = 'kpi-positive';
                slot.append(strong, sub);
            }

            function renderRevenueChart(panel, rev) {
                setKpi('revenue', moneyFmt.format(rev.total || 0), `${intFmt.format(rev.payments || 0)} payments total`, true);
                const months = rev.months || [];
                if (!months.length) {
                    panel.innerHTML = '<div class="chart-empty">No monthly revenue records are available.</div>';
                    return;
                }

                const W = 540, H = 228, padL = 48, padR = 14, padT = 22, padB = 34;
                const plotW = W - padL - padR, plotH = H - padT - padB;
                const maxVal = niceMax(Math.max(...months.map((m) => m.amount)));
                const peakVal = Math.max(...months.map((m) => m.amount));

                const svg = svgEl('svg', { viewBox: `0 0 ${W} ${H}`, class: 'report-chart-svg', role: 'img', 'aria-label': 'Monthly revenue bar chart' });
                const defs = svgEl('defs');
                const grad = svgEl('linearGradient', { id: 'revBarGrad', x1: '0', y1: '0', x2: '0', y2: '1' });
                grad.append(svgEl('stop', { offset: '0%', 'stop-color': '#38bdf8' }), svgEl('stop', { offset: '100%', 'stop-color': '#0284c7' }));
                defs.append(grad);
                svg.append(defs);

                for (let i = 0; i <= 4; i++) {
                    const y = padT + (plotH * i) / 4;
                    const tickVal = maxVal * (1 - i / 4);
                    svg.append(svgEl('line', { x1: padL, y1: y, x2: W - padR, y2: y, class: 'chart-grid-line' }));
                    svg.append(svgEl('text', { x: padL - 7, y: y + 3.5, 'text-anchor': 'end', class: 'chart-axis-label' }, compactFmt.format(tickVal)));
                }

                const tip = bindTooltip(panel);
                const step = plotW / months.length;
                const barW = Math.min(30, Math.max(12, step * 0.58));

                months.forEach((m, idx) => {
                    const barH = Math.max(2, (m.amount / maxVal) * plotH);
                    const x = padL + idx * step + (step - barW) / 2;
                    const y = padT + plotH - barH;
                    const isPeak = m.amount === peakVal;
                    const rect = svgEl('rect', {
                        x, y, width: barW, height: barH, rx: 4,
                        fill: isPeak ? 'url(#revBarGrad)' : '#38bdf8',
                        class: 'chart-bar', tabindex: '0'
                    });
                    const show = () => tip.show(rect, m.month, [
                        `Revenue: ${moneyFmt.format(m.amount)}`,
                        `Payments: ${intFmt.format(m.payments)}`,
                        `Top category: ${m.topCategory}`
                    ]);
                    rect.addEventListener('mouseenter', show);
                    rect.addEventListener('focus', show);
                    rect.addEventListener('mouseleave', tip.hide);
                    rect.addEventListener('blur', tip.hide);
                    svg.append(rect);

                    if (isPeak || months.length <= 8) {
                        svg.append(svgEl('text', {
                            x: x + barW / 2, y: y - 5, 'text-anchor': 'middle', class: 'chart-bar-value'
                        }, compactFmt.format(m.amount)));
                    }

                    const labelParts = m.shortLabel.split(' ');
                    svg.append(svgEl('text', {
                        x: x + barW / 2, y: H - 12, 'text-anchor': 'middle', class: 'chart-axis-label'
                    }, months.length > 9 ? labelParts[0] : m.shortLabel));
                });

                panel.prepend(svg);
            }

            function renderMaintenanceChart(panel, maint) {
                setKpi('maintenance', moneyFmt.format(maint.total || 0), `${intFmt.format(maint.visits || 0)} completed visits`, false);
                const months = maint.months || [];
                if (!months.length) {
                    panel.innerHTML = '<div class="chart-empty">No maintenance expenses are available.</div>';
                    return;
                }

                const W = 540, H = 228, padL = 48, padR = 16, padT = 22, padB = 34;
                const plotW = W - padL - padR, plotH = H - padT - padB;
                const maxVal = niceMax(Math.max(...months.map((m) => m.cost)));

                const svg = svgEl('svg', { viewBox: `0 0 ${W} ${H}`, class: 'report-chart-svg', role: 'img', 'aria-label': 'Maintenance expense trend chart' });
                const defs = svgEl('defs');
                const grad = svgEl('linearGradient', { id: 'maintAreaGrad', x1: '0', y1: '0', x2: '0', y2: '1' });
                grad.append(svgEl('stop', { offset: '0%', 'stop-color': '#f59e0b', 'stop-opacity': '0.28' }), svgEl('stop', { offset: '100%', 'stop-color': '#f59e0b', 'stop-opacity': '0.02' }));
                defs.append(grad);
                svg.append(defs);

                for (let i = 0; i <= 4; i++) {
                    const y = padT + (plotH * i) / 4;
                    const tickVal = maxVal * (1 - i / 4);
                    svg.append(svgEl('line', { x1: padL, y1: y, x2: W - padR, y2: y, class: 'chart-grid-line' }));
                    svg.append(svgEl('text', { x: padL - 7, y: y + 3.5, 'text-anchor': 'end', class: 'chart-axis-label' }, compactFmt.format(tickVal)));
                }

                const pts = months.map((m, idx) => ({
                    ...m,
                    x: months.length === 1 ? padL + plotW / 2 : padL + (idx * plotW) / (months.length - 1),
                    y: padT + plotH - (m.cost / maxVal) * plotH
                }));

                function smoothPath(points) {
                    if (points.length === 1) return `M ${points[0].x} ${points[0].y}`;
                    let d = `M ${points[0].x} ${points[0].y}`;
                    for (let i = 0; i < points.length - 1; i++) {
                        const p0 = points[i], p1 = points[i + 1];
                        const midX = (p0.x + p1.x) / 2;
                        d += ` C ${midX} ${p0.y}, ${midX} ${p1.y}, ${p1.x} ${p1.y}`;
                    }
                    return d;
                }

                const lineD = smoothPath(pts);
                const areaD = `${lineD} L ${pts[pts.length - 1].x} ${padT + plotH} L ${pts[0].x} ${padT + plotH} Z`;
                svg.append(svgEl('path', { d: areaD, fill: 'url(#maintAreaGrad)' }));
                svg.append(svgEl('path', { d: lineD, fill: 'none', stroke: '#111827', 'stroke-width': '2.4', 'stroke-linecap': 'round' }));

                const tip = bindTooltip(panel);
                pts.forEach((p) => {
                    const dot = svgEl('circle', {
                        cx: p.x, cy: p.y, r: 4.5,
                        fill: '#fff', stroke: '#0284c7', 'stroke-width': '2.4',
                        class: 'chart-point', tabindex: '0'
                    });
                    const show = () => tip.show(dot, p.month, [
                        `Total cost: ${moneyFmt.format(p.cost)}`,
                        `Completed visits: ${intFmt.format(p.visits)}`
                    ]);
                    dot.addEventListener('mouseenter', show);
                    dot.addEventListener('focus', show);
                    dot.addEventListener('mouseleave', tip.hide);
                    dot.addEventListener('blur', tip.hide);
                    svg.append(dot);

                    const labelParts = p.shortLabel.split(' ');
                    svg.append(svgEl('text', {
                        x: p.x, y: H - 12, 'text-anchor': 'middle', class: 'chart-axis-label'
                    }, pts.length > 9 ? labelParts[0] : p.shortLabel));
                });

                panel.prepend(svg);
            }

            function renderHierarchyTree(panel, hier) {
                setKpi('hierarchy', intFmt.format(hier.total || 0), `${hier.levels || 0} hierarchy levels`, false);
                const nodes = hier.nodes || [];
                if (!nodes.length) {
                    panel.innerHTML = '<div class="chart-empty">No employee hierarchy records are available.</div>';
                    return;
                }

                const byId = new Map();
                const childrenByParent = new Map();
                const roots = [];
                for (const n of nodes) {
                    byId.set(n.id, n);
                    childrenByParent.set(n.id, []);
                }
                for (const n of nodes) {
                    const segments = (n.path || '').split('/').filter(Boolean).map(Number);
                    const parentId = segments.length >= 2 ? segments[segments.length - 2] : null;
                    if (parentId && childrenByParent.has(parentId)) {
                        childrenByParent.get(parentId).push(n);
                    } else {
                        roots.push(n);
                    }
                }

                function initials(name) {
                    return (name || '?').split(/\s+/).filter(Boolean).slice(0, 2).map((w) => w[0].toUpperCase()).join('');
                }

                const controls = document.createElement('div');
                controls.className = 'hierarchy-controls';
                const search = document.createElement('input');
                search.type = 'search';
                search.className = 'form-control hierarchy-search';
                search.placeholder = 'Filter employee, role or path...';
                search.setAttribute('aria-label', 'Filter employee hierarchy');
                controls.append(search);

                const scroll = document.createElement('div');
                scroll.className = 'hierarchy-tree-scroll';
                panel.append(controls, scroll);

                function buildBranch(list, isRootList, query) {
                    const ul = document.createElement('ul');
                    ul.className = isRootList ? 'hierarchy-list' : 'hierarchy-children';
                    let anyMatch = false;

                    for (const item of list) {
                        const kids = childrenByParent.get(item.id) || [];
                        const selfText = `${item.name} #${item.id} ${item.role || ''} ${item.scope || ''} ${item.supervisor || ''} ${item.path || ''}`.toLowerCase();
                        const selfMatch = !query || selfText.includes(query);
                        const childResult = kids.length ? buildBranch(kids, false, query) : { ul: null, matched: false };

                        if (query && !selfMatch && !childResult.matched) continue;
                        anyMatch = true;

                        const li = document.createElement('li');
                        const row = document.createElement('div');
                        const levelClass = item.level === 0 ? 'hierarchy-node-root' : item.level === 1 ? 'hierarchy-node-l1' : 'hierarchy-node-l2';
                        row.className = `hierarchy-node ${levelClass}`;

                        const main = document.createElement('div');
                        main.className = 'hierarchy-node-main';

                        let avatar;
                        if (item.avatar) {
                            avatar = document.createElement('img');
                            avatar.className = 'hierarchy-avatar';
                            avatar.src = item.avatar;
                            avatar.alt = '';
                            avatar.width = 38;
                            avatar.height = 38;
                        } else {
                            avatar = document.createElement('span');
                            avatar.className = 'hierarchy-initials';
                            avatar.setAttribute('aria-hidden', 'true');
                            avatar.textContent = initials(item.name);
                        }

                        const copy = document.createElement('div');
                        copy.className = 'hierarchy-copy';
                        const title = document.createElement('strong');
                        title.textContent = item.name;
                        copy.append(title);

                        if (item.role) {
                            const roleLine = document.createElement('span');
                            roleLine.className = 'hierarchy-role';
                            roleLine.textContent = item.role;
                            copy.append(roleLine);
                        }

                        const sub = document.createElement('span');
                        sub.className = 'hierarchy-meta';
                        sub.textContent = item.supervisor ? `Reports to ${item.supervisor} \u00b7 ${item.path}` : `Top level \u00b7 ${item.path}`;
                        copy.append(sub);
                        main.append(avatar, copy);

                        const actions = document.createElement('div');
                        actions.className = 'hierarchy-actions';
                        if (item.scope) {
                            const scopeBadge = document.createElement('span');
                            scopeBadge.className = 'hierarchy-scope-pill';
                            scopeBadge.textContent = item.scope;
                            actions.append(scopeBadge);
                        }
                        const badge = document.createElement('span');
                        badge.className = 'hierarchy-badge';
                        badge.textContent = `L${item.level}`;
                        actions.append(badge);

                        if (childResult.ul && childResult.ul.childElementCount > 0) {
                            const expanded = Boolean(query) || item.level === 0;
                            childResult.ul.hidden = !expanded;
                            const toggle = document.createElement('button');
                            toggle.type = 'button';
                            toggle.className = 'hierarchy-toggle';
                            toggle.setAttribute('aria-expanded', String(expanded));
                            const labelFor = (open) => open ? `Hide (${kids.length})` : `+${kids.length} team`;
                            toggle.textContent = labelFor(expanded);
                            toggle.addEventListener('click', () => {
                                const open = childResult.ul.hidden;
                                childResult.ul.hidden = !open;
                                toggle.setAttribute('aria-expanded', String(open));
                                toggle.textContent = labelFor(open);
                            });
                            actions.append(toggle);
                        }

                        row.append(main, actions);
                        li.append(row);
                        if (childResult.ul && childResult.ul.childElementCount > 0) {
                            li.append(childResult.ul);
                        }
                        ul.append(li);
                    }

                    return { ul, matched: anyMatch };
                }

                function updateTree() {
                    scroll.textContent = '';
                    const q = search.value.trim().toLowerCase();
                    const res = buildBranch(roots, true, q);
                    if (!res.matched) {
                        const empty = document.createElement('div');
                        empty.className = 'chart-empty';
                        empty.textContent = 'No employees match this filter.';
                        scroll.append(empty);
                    } else {
                        scroll.append(res.ul);
                    }
                }

                search.addEventListener('input', updateTree);
                search.addEventListener('keydown', (e) => { if (e.key === 'Enter') e.preventDefault(); });
                updateTree();
            }

            function renderReservationDonut(panel, res) {
                const total = res.total || 0;
                setKpi('reservations', intFmt.format(total), 'All reservation statuses', false);
                if (!total) {
                    panel.innerHTML = '<div class="chart-empty">No monthly reservation records are available.</div>';
                    return;
                }

                const slices = [
                    { label: 'Converted to rental', count: res.converted || 0, color: '#10b981' },
                    { label: 'Confirmed', count: res.confirmed || 0, color: '#38bdf8' },
                    { label: 'Cancelled', count: res.cancelled || 0, color: '#ef4444' }
                ];

                const wrap = document.createElement('div');
                wrap.className = 'donut-layout';
                const R = 64, C = 2 * Math.PI * R;
                const svg = svgEl('svg', { viewBox: '0 0 180 180', class: 'report-chart-svg', role: 'img', 'aria-label': 'Reservation statuses donut chart' });
                svg.append(svgEl('circle', { cx: 90, cy: 90, r: R, fill: 'none', stroke: '#f1f5f9', 'stroke-width': 24 }));

                let offset = 0;
                slices.forEach((s) => {
                    if (s.count <= 0) return;
                    const len = (s.count / total) * C;
                    const gap = slices.filter((x) => x.count > 0).length > 1 ? 2.5 : 0;
                    const seg = svgEl('circle', {
                        cx: 90, cy: 90, r: R,
                        fill: 'none', stroke: s.color, 'stroke-width': 24,
                        'stroke-dasharray': `${Math.max(1, len - gap)} ${C}`,
                        'stroke-dashoffset': -offset,
                        transform: 'rotate(-90 90 90)'
                    });
                    seg.append(svgEl('title', null, `${s.label}: ${intFmt.format(s.count)} (${Math.round((s.count / total) * 100)}%)`));
                    svg.append(seg);
                    offset += len;
                });

                svg.append(svgEl('text', { x: 90, y: 88, 'text-anchor': 'middle', class: 'donut-center-total' }, intFmt.format(total)));
                svg.append(svgEl('text', { x: 90, y: 106, 'text-anchor': 'middle', class: 'donut-center-label' }, 'Total'));

                const legend = document.createElement('ul');
                legend.className = 'donut-legend';
                slices.forEach((s) => {
                    const pct = Math.round((s.count / total) * 100);
                    const li = document.createElement('li');
                    const dot = document.createElement('span');
                    dot.className = 'donut-dot';
                    dot.style.background = s.color;
                    const label = document.createElement('span');
                    label.className = 'donut-legend-label';
                    label.textContent = s.label;
                    const metric = document.createElement('span');
                    metric.className = 'donut-legend-metric';
                    const strong = document.createElement('strong');
                    strong.textContent = intFmt.format(s.count);
                    metric.append(strong, `(${pct}%)`);
                    li.append(dot, label, metric);
                    legend.append(li);
                });

                wrap.append(svg, legend);
                panel.append(wrap);
            }

            const renderers = {
                revenue: (panel) => renderRevenueChart(panel, data.revenue || {}),
                maintenance: (panel) => renderMaintenanceChart(panel, data.maintenance || {}),
                hierarchy: (panel) => renderHierarchyTree(panel, data.hierarchy || {}),
                reservations: (panel) => renderReservationDonut(panel, data.reservations || {})
            };

            for (const card of document.querySelectorAll('[data-report-card]')) {
                const key = card.dataset.reportCard;
                const visualPanel = card.querySelector('[data-report-panel="visual"]');
                const tablePanel = card.querySelector('[data-report-panel="table"]');
                const toggle = card.querySelector('.report-view-toggle');
                if (!renderers[key] || !visualPanel || !tablePanel || !toggle) continue;

                renderers[key](visualPanel);
                visualPanel.hidden = false;
                tablePanel.hidden = true;
                toggle.hidden = false;

                const tabs = toggle.querySelectorAll('[data-report-tab]');
                tabs.forEach((tab) => tab.addEventListener('click', () => {
                    const showVisual = tab.dataset.reportTab === 'visual';
                    visualPanel.hidden = !showVisual;
                    tablePanel.hidden = showVisual;
                    tabs.forEach((t) => t.setAttribute('aria-selected', String(t === tab)));
                }));
            }
        } catch (error) {
            // Fall back cleanly to the server-rendered GridView tables.
        }
    }

    const fleetChartDataNode = document.querySelector('#fleet-chart-data');
    if (fleetChartDataNode) {
        try {
            const data = JSON.parse(fleetChartDataNode.textContent || '{}');
            const locale = data.culture || document.documentElement.lang || 'en';
            const moneyFmt = new Intl.NumberFormat(locale, { minimumFractionDigits: 2, maximumFractionDigits: 2 });
            const intFmt = new Intl.NumberFormat(locale, { maximumFractionDigits: 0 });
            const compactFmt = new Intl.NumberFormat(locale, { notation: 'compact', maximumFractionDigits: 1 });
            const svgNS = 'http://www.w3.org/2000/svg';

            function fleetSvgEl(tag, attrs, text) {
                const node = document.createElementNS(svgNS, tag);
                if (attrs) {
                    for (const [k, v] of Object.entries(attrs)) node.setAttribute(k, String(v));
                }
                if (text !== undefined) node.textContent = String(text);
                return node;
            }

            function fleetNiceMax(value) {
                if (!value || value <= 0) return 100;
                const exp = Math.pow(10, Math.floor(Math.log10(value)));
                const frac = value / exp;
                const nice = frac <= 1 ? 1 : frac <= 2 ? 2 : frac <= 5 ? 5 : 10;
                return nice * exp;
            }

            function fleetBindTooltip(panel) {
                const tip = document.createElement('div');
                tip.className = 'chart-tooltip';
                tip.hidden = true;
                panel.append(tip);
                return {
                    show(target, title, lines) {
                        tip.textContent = '';
                        const heading = document.createElement('strong');
                        heading.textContent = title;
                        tip.append(heading);
                        for (const line of lines) {
                            const div = document.createElement('div');
                            div.textContent = line;
                            tip.append(div);
                        }
                        tip.hidden = false;
                        const panelRect = panel.getBoundingClientRect();
                        const rect = target.getBoundingClientRect();
                        const left = Math.min(
                            Math.max(8, rect.left - panelRect.left + rect.width / 2 - tip.offsetWidth / 2),
                            Math.max(8, panelRect.width - tip.offsetWidth - 8)
                        );
                        const top = Math.max(4, rect.top - panelRect.top - tip.offsetHeight - 8);
                        tip.style.left = `${left}px`;
                        tip.style.top = `${top}px`;
                    },
                    hide() { tip.hidden = true; }
                };
            }

            function setFleetKpi(key, valueText, subText, positive) {
                const slot = document.querySelector(`[data-fleet-kpi="${key}"]`);
                if (!slot) return;
                slot.textContent = '';
                const strong = document.createElement('strong');
                strong.textContent = valueText;
                const sub = document.createElement('span');
                sub.textContent = subText;
                if (positive) sub.className = 'kpi-positive';
                slot.append(strong, sub);
            }

            function renderFleetStatusDonut(panel, statusData) {
                const total = statusData.total || 0;
                const active = statusData.active || 0;
                const activePct = total ? Math.round((active / total) * 100) : 0;
                setFleetKpi('fleet-status', intFmt.format(total), `${activePct}% active in fleet`, true);
                if (!total) {
                    panel.innerHTML = '<div class="chart-empty">No fleet vehicles are available.</div>';
                    return;
                }

                const slices = [
                    { label: 'Active', count: active, color: '#10b981' },
                    { label: 'Out of service', count: statusData.outOfService || 0, color: '#f59e0b' },
                    { label: 'Retired', count: statusData.retired || 0, color: '#64748b' }
                ];

                const wrap = document.createElement('div');
                wrap.className = 'donut-layout';
                const R = 64, C = 2 * Math.PI * R;
                const svg = fleetSvgEl('svg', { viewBox: '0 0 180 180', class: 'report-chart-svg', role: 'img', 'aria-label': 'Fleet operational status donut chart' });
                svg.append(fleetSvgEl('circle', { cx: 90, cy: 90, r: R, fill: 'none', stroke: '#f1f5f9', 'stroke-width': 24 }));

                let offset = 0;
                const nonZeroCount = slices.filter((x) => x.count > 0).length;
                slices.forEach((s) => {
                    if (s.count <= 0) return;
                    const len = (s.count / total) * C;
                    const gap = nonZeroCount > 1 ? 2.5 : 0;
                    const seg = fleetSvgEl('circle', {
                        cx: 90, cy: 90, r: R,
                        fill: 'none', stroke: s.color, 'stroke-width': 24,
                        'stroke-dasharray': `${Math.max(1, len - gap)} ${C}`,
                        'stroke-dashoffset': -offset,
                        transform: 'rotate(-90 90 90)'
                    });
                    const pct = Math.round((s.count / total) * 100);
                    seg.append(fleetSvgEl('title', null, `${s.label}: ${intFmt.format(s.count)} (${pct}%)`));
                    svg.append(seg);
                    offset += len;
                });

                svg.append(fleetSvgEl('text', { x: 90, y: 88, 'text-anchor': 'middle', class: 'donut-center-total' }, intFmt.format(total)));
                svg.append(fleetSvgEl('text', { x: 90, y: 106, 'text-anchor': 'middle', class: 'donut-center-label' }, 'Vehicles'));

                const legend = document.createElement('ul');
                legend.className = 'donut-legend';
                slices.forEach((s) => {
                    const pct = Math.round((s.count / total) * 100);
                    const li = document.createElement('li');
                    const dot = document.createElement('span');
                    dot.className = 'donut-dot';
                    dot.style.background = s.color;
                    const label = document.createElement('span');
                    label.className = 'donut-legend-label';
                    label.textContent = s.label;
                    const metric = document.createElement('span');
                    metric.className = 'donut-legend-metric';
                    const strong = document.createElement('strong');
                    strong.textContent = intFmt.format(s.count);
                    metric.append(strong, `(${pct}%)`);
                    li.append(dot, label, metric);
                    legend.append(li);
                });

                wrap.append(svg, legend);
                panel.append(wrap);
            }

            function renderFleetMaintenanceChart(panel, maint) {
                setFleetKpi('fleet-maintenance', moneyFmt.format(maint.total || 0), `${intFmt.format(maint.visits || 0)} completed visits`, false);
                const months = maint.months || [];
                if (!months.length) {
                    panel.innerHTML = '<div class="chart-empty">No monthly maintenance records are available.</div>';
                    return;
                }

                const W = 540, H = 228, padL = 48, padR = 14, padT = 22, padB = 34;
                const plotW = W - padL - padR, plotH = H - padT - padB;
                const maxVal = fleetNiceMax(Math.max(...months.map((m) => m.cost)));
                const peakVal = Math.max(...months.map((m) => m.cost));

                const svg = fleetSvgEl('svg', { viewBox: `0 0 ${W} ${H}`, class: 'report-chart-svg', role: 'img', 'aria-label': 'Monthly maintenance and repairs bar chart' });
                const defs = fleetSvgEl('defs');
                const grad = fleetSvgEl('linearGradient', { id: 'fleetMaintBarGrad', x1: '0', y1: '0', x2: '0', y2: '1' });
                grad.append(fleetSvgEl('stop', { offset: '0%', 'stop-color': '#f59e0b' }), fleetSvgEl('stop', { offset: '100%', 'stop-color': '#d97706' }));
                defs.append(grad);
                svg.append(defs);

                for (let i = 0; i <= 4; i++) {
                    const y = padT + (plotH * i) / 4;
                    const tickVal = maxVal * (1 - i / 4);
                    svg.append(fleetSvgEl('line', { x1: padL, y1: y, x2: W - padR, y2: y, class: 'chart-grid-line' }));
                    svg.append(fleetSvgEl('text', { x: padL - 7, y: y + 3.5, 'text-anchor': 'end', class: 'chart-axis-label' }, compactFmt.format(tickVal)));
                }

                const tip = fleetBindTooltip(panel);
                const step = plotW / months.length;
                const barW = Math.min(30, Math.max(12, step * 0.58));

                months.forEach((m, idx) => {
                    const barH = Math.max(2, (m.cost / maxVal) * plotH);
                    const x = padL + idx * step + (step - barW) / 2;
                    const y = padT + plotH - barH;
                    const isPeak = m.cost === peakVal;
                    const rect = fleetSvgEl('rect', {
                        x, y, width: barW, height: barH, rx: 4,
                        fill: isPeak ? 'url(#fleetMaintBarGrad)' : '#38bdf8',
                        class: 'chart-bar', tabindex: '0'
                    });
                    const show = () => tip.show(rect, m.month, [
                        `Repair cost: ${moneyFmt.format(m.cost)}`,
                        `Completed visits: ${intFmt.format(m.visits)}`
                    ]);
                    rect.addEventListener('mouseenter', show);
                    rect.addEventListener('focus', show);
                    rect.addEventListener('mouseleave', tip.hide);
                    rect.addEventListener('blur', tip.hide);
                    svg.append(rect);

                    if (isPeak || months.length <= 8) {
                        svg.append(fleetSvgEl('text', {
                            x: x + barW / 2, y: y - 5, 'text-anchor': 'middle', class: 'chart-bar-value'
                        }, compactFmt.format(m.cost)));
                    }

                    const labelParts = m.shortLabel.split(' ');
                    svg.append(fleetSvgEl('text', {
                        x: x + barW / 2, y: H - 12, 'text-anchor': 'middle', class: 'chart-axis-label'
                    }, months.length > 9 ? labelParts[0] : m.shortLabel));
                });

                panel.prepend(svg);
            }

            const fleetRenderers = {
                'fleet-status': (panel) => renderFleetStatusDonut(panel, data.fleetStatus || {}),
                'fleet-maintenance': (panel) => renderFleetMaintenanceChart(panel, data.maintenance || {})
            };

            for (const card of document.querySelectorAll('[data-fleet-card]')) {
                const key = card.dataset.fleetCard;
                const visualPanel = card.querySelector('[data-report-panel="visual"]');
                const tablePanel = card.querySelector('[data-report-panel="table"]');
                const toggle = card.querySelector('.report-view-toggle');
                if (!fleetRenderers[key] || !visualPanel || !tablePanel || !toggle) continue;

                fleetRenderers[key](visualPanel);
                visualPanel.hidden = false;
                tablePanel.hidden = true;
                toggle.hidden = false;

                const tabs = toggle.querySelectorAll('[data-report-tab]');
                tabs.forEach((tab) => tab.addEventListener('click', () => {
                    const showVisual = tab.dataset.reportTab === 'visual';
                    visualPanel.hidden = !showVisual;
                    tablePanel.hidden = showVisual;
                    tabs.forEach((t) => t.setAttribute('aria-selected', String(t === tab)));
                }));
            }
        } catch (error) {
            // Fall back cleanly to the server-rendered GridView tables.
        }
    }

    const billingChartDataNode = document.querySelector('#billing-chart-data');
    if (billingChartDataNode) {
        try {
            const data = JSON.parse(billingChartDataNode.textContent || '{}');
            const locale = data.culture || document.documentElement.lang || 'en';
            const moneyFmt = new Intl.NumberFormat(locale, { minimumFractionDigits: 2, maximumFractionDigits: 2 });
            const intFmt = new Intl.NumberFormat(locale, { maximumFractionDigits: 0 });
            const compactFmt = new Intl.NumberFormat(locale, { notation: 'compact', maximumFractionDigits: 1 });
            const svgNS = 'http://www.w3.org/2000/svg';

            function billSvgEl(tag, attrs, text) {
                const node = document.createElementNS(svgNS, tag);
                if (attrs) {
                    for (const [k, v] of Object.entries(attrs)) node.setAttribute(k, String(v));
                }
                if (text !== undefined) node.textContent = String(text);
                return node;
            }

            function billNiceMax(value) {
                if (!value || value <= 0) return 100;
                const exp = Math.pow(10, Math.floor(Math.log10(value)));
                const frac = value / exp;
                const nice = frac <= 1 ? 1 : frac <= 2 ? 2 : frac <= 5 ? 5 : 10;
                return nice * exp;
            }

            function billBindTooltip(panel) {
                const tip = document.createElement('div');
                tip.className = 'chart-tooltip';
                tip.hidden = true;
                panel.append(tip);
                return {
                    show(target, title, lines) {
                        tip.textContent = '';
                        const heading = document.createElement('strong');
                        heading.textContent = title;
                        tip.append(heading);
                        for (const line of lines) {
                            const div = document.createElement('div');
                            div.textContent = line;
                            tip.append(div);
                        }
                        tip.hidden = false;
                        const panelRect = panel.getBoundingClientRect();
                        const rect = target.getBoundingClientRect();
                        const left = Math.min(
                            Math.max(8, rect.left - panelRect.left + rect.width / 2 - tip.offsetWidth / 2),
                            Math.max(8, panelRect.width - tip.offsetWidth - 8)
                        );
                        const top = Math.max(4, rect.top - panelRect.top - tip.offsetHeight - 8);
                        tip.style.left = `${left}px`;
                        tip.style.top = `${top}px`;
                    },
                    hide() { tip.hidden = true; }
                };
            }

            function setBillingKpi(key, valueText, subText, positive) {
                const slot = document.querySelector(`[data-billing-kpi="${key}"]`);
                if (!slot) return;
                slot.textContent = '';
                const strong = document.createElement('strong');
                strong.textContent = valueText;
                const sub = document.createElement('span');
                sub.textContent = subText;
                if (positive) sub.className = 'kpi-positive';
                slot.append(strong, sub);
            }

            function renderBillingStatusDonut(panel, statusData) {
                const total = statusData.total || 0;
                const unpaid = statusData.unpaid || 0;
                setBillingKpi('billing-status', intFmt.format(total), `${intFmt.format(unpaid)} unpaid invoices`, unpaid === 0);
                if (!total) {
                    panel.innerHTML = '<div class="chart-empty">No billing records are available.</div>';
                    return;
                }

                const slices = [
                    { label: 'Paid', count: statusData.paid || 0, color: '#10b981' },
                    { label: 'Unpaid invoices', count: unpaid, color: '#ef4444' },
                    { label: 'Pending invoice', count: statusData.pending || 0, color: '#38bdf8' }
                ];

                const wrap = document.createElement('div');
                wrap.className = 'donut-layout';
                const R = 64, C = 2 * Math.PI * R;
                const svg = billSvgEl('svg', { viewBox: '0 0 180 180', class: 'report-chart-svg', role: 'img', 'aria-label': 'Billing settlement status donut chart' });
                svg.append(billSvgEl('circle', { cx: 90, cy: 90, r: R, fill: 'none', stroke: '#f1f5f9', 'stroke-width': 24 }));

                let offset = 0;
                const nonZeroCount = slices.filter((x) => x.count > 0).length;
                slices.forEach((s) => {
                    if (s.count <= 0) return;
                    const len = (s.count / total) * C;
                    const gap = nonZeroCount > 1 ? 2.5 : 0;
                    const seg = billSvgEl('circle', {
                        cx: 90, cy: 90, r: R,
                        fill: 'none', stroke: s.color, 'stroke-width': 24,
                        'stroke-dasharray': `${Math.max(1, len - gap)} ${C}`,
                        'stroke-dashoffset': -offset,
                        transform: 'rotate(-90 90 90)'
                    });
                    const pct = Math.round((s.count / total) * 100);
                    seg.append(billSvgEl('title', null, `${s.label}: ${intFmt.format(s.count)} (${pct}%)`));
                    svg.append(seg);
                    offset += len;
                });

                svg.append(billSvgEl('text', { x: 90, y: 88, 'text-anchor': 'middle', class: 'donut-center-total' }, intFmt.format(total)));
                svg.append(billSvgEl('text', { x: 90, y: 106, 'text-anchor': 'middle', class: 'donut-center-label' }, 'Rentals'));

                const legend = document.createElement('ul');
                legend.className = 'donut-legend';
                slices.forEach((s) => {
                    const pct = Math.round((s.count / total) * 100);
                    const li = document.createElement('li');
                    const dot = document.createElement('span');
                    dot.className = 'donut-dot';
                    dot.style.background = s.color;
                    const label = document.createElement('span');
                    label.className = 'donut-legend-label';
                    label.textContent = s.label;
                    const metric = document.createElement('span');
                    metric.className = 'donut-legend-metric';
                    const strong = document.createElement('strong');
                    strong.textContent = intFmt.format(s.count);
                    metric.append(strong, `(${pct}%)`);
                    li.append(dot, label, metric);
                    legend.append(li);
                });

                wrap.append(svg, legend);
                panel.append(wrap);
            }

            function renderBillingMonthlyChart(panel, monthly) {
                setBillingKpi('billing-monthly', `\u20ba${moneyFmt.format(monthly.collected || 0)}`, `${intFmt.format(monthly.paidInvoices || 0)} paid invoices`, true);
                const months = monthly.months || [];
                if (!months.length) {
                    panel.innerHTML = '<div class="chart-empty">No monthly billing records are available.</div>';
                    return;
                }

                const W = 540, H = 228, padL = 48, padR = 14, padT = 22, padB = 34;
                const plotW = W - padL - padR, plotH = H - padT - padB;
                const maxVal = billNiceMax(Math.max(...months.map((m) => Math.max(m.invoiced, m.collected))));
                const peakVal = Math.max(...months.map((m) => m.collected));

                const svg = billSvgEl('svg', { viewBox: `0 0 ${W} ${H}`, class: 'report-chart-svg', role: 'img', 'aria-label': 'Monthly collections bar chart' });
                const defs = billSvgEl('defs');
                const grad = billSvgEl('linearGradient', { id: 'billingBarGrad', x1: '0', y1: '0', x2: '0', y2: '1' });
                grad.append(billSvgEl('stop', { offset: '0%', 'stop-color': '#10b981' }), billSvgEl('stop', { offset: '100%', 'stop-color': '#059669' }));
                defs.append(grad);
                svg.append(defs);

                for (let i = 0; i <= 4; i++) {
                    const y = padT + (plotH * i) / 4;
                    const tickVal = maxVal * (1 - i / 4);
                    svg.append(billSvgEl('line', { x1: padL, y1: y, x2: W - padR, y2: y, class: 'chart-grid-line' }));
                    svg.append(billSvgEl('text', { x: padL - 7, y: y + 3.5, 'text-anchor': 'end', class: 'chart-axis-label' }, compactFmt.format(tickVal)));
                }

                const tip = billBindTooltip(panel);
                const step = plotW / months.length;
                const barW = Math.min(30, Math.max(12, step * 0.58));

                months.forEach((m, idx) => {
                    const barH = Math.max(2, (m.collected / maxVal) * plotH);
                    const x = padL + idx * step + (step - barW) / 2;
                    const y = padT + plotH - barH;
                    const isPeak = m.collected === peakVal;
                    const rect = billSvgEl('rect', {
                        x, y, width: barW, height: barH, rx: 4,
                        fill: isPeak ? 'url(#billingBarGrad)' : '#38bdf8',
                        class: 'chart-bar', tabindex: '0'
                    });
                    const show = () => tip.show(rect, m.month, [
                        `Collected: \u20ba${moneyFmt.format(m.collected)}`,
                        `Invoiced: \u20ba${moneyFmt.format(m.invoiced)}`,
                        `Paid / Unpaid: ${intFmt.format(m.paid)} / ${intFmt.format(m.unpaid)}`
                    ]);
                    rect.addEventListener('mouseenter', show);
                    rect.addEventListener('focus', show);
                    rect.addEventListener('mouseleave', tip.hide);
                    rect.addEventListener('blur', tip.hide);
                    svg.append(rect);

                    if (isPeak || months.length <= 8) {
                        svg.append(billSvgEl('text', {
                            x: x + barW / 2, y: y - 5, 'text-anchor': 'middle', class: 'chart-bar-value'
                        }, compactFmt.format(m.collected)));
                    }

                    const labelParts = m.shortLabel.split(' ');
                    svg.append(billSvgEl('text', {
                        x: x + barW / 2, y: H - 12, 'text-anchor': 'middle', class: 'chart-axis-label'
                    }, months.length > 9 ? labelParts[0] : m.shortLabel));
                });

                panel.prepend(svg);
            }

            const billingRenderers = {
                'billing-status': (panel) => renderBillingStatusDonut(panel, data.status || {}),
                'billing-monthly': (panel) => renderBillingMonthlyChart(panel, data.monthly || {})
            };

            for (const card of document.querySelectorAll('[data-billing-card]')) {
                const key = card.dataset.billingCard;
                const visualPanel = card.querySelector('[data-report-panel="visual"]');
                const tablePanel = card.querySelector('[data-report-panel="table"]');
                const toggle = card.querySelector('.report-view-toggle');
                if (!billingRenderers[key] || !visualPanel || !tablePanel || !toggle) continue;

                billingRenderers[key](visualPanel);
                visualPanel.hidden = false;
                tablePanel.hidden = true;
                toggle.hidden = false;

                const tabs = toggle.querySelectorAll('[data-report-tab]');
                tabs.forEach((tab) => tab.addEventListener('click', () => {
                    const showVisual = tab.dataset.reportTab === 'visual';
                    visualPanel.hidden = !showVisual;
                    tablePanel.hidden = showVisual;
                    tabs.forEach((t) => t.setAttribute('aria-selected', String(t === tab)));
                }));
            }
        } catch (error) {
            // Fall back cleanly to the server-rendered GridView tables.
        }
    }

    const rentalChartDataNode = document.querySelector('#rental-chart-data');
    if (rentalChartDataNode) {
        try {
            const data = JSON.parse(rentalChartDataNode.textContent || '{}');
            const locale = data.culture || document.documentElement.lang || 'en';
            const intFmt = new Intl.NumberFormat(locale, { maximumFractionDigits: 0 });
            const compactFmt = new Intl.NumberFormat(locale, { notation: 'compact', maximumFractionDigits: 1 });
            const svgNS = 'http://www.w3.org/2000/svg';

            function rentSvgEl(tag, attrs, text) {
                const node = document.createElementNS(svgNS, tag);
                if (attrs) {
                    for (const [k, v] of Object.entries(attrs)) node.setAttribute(k, String(v));
                }
                if (text !== undefined) node.textContent = String(text);
                return node;
            }

            function rentNiceMax(value) {
                if (!value || value <= 0) return 10;
                const exp = Math.pow(10, Math.floor(Math.log10(value)));
                const frac = value / exp;
                const nice = frac <= 1 ? 1 : frac <= 2 ? 2 : frac <= 5 ? 5 : 10;
                return nice * exp;
            }

            function rentBindTooltip(panel) {
                const tip = document.createElement('div');
                tip.className = 'chart-tooltip';
                tip.hidden = true;
                panel.append(tip);
                return {
                    show(target, title, lines) {
                        tip.textContent = '';
                        const heading = document.createElement('strong');
                        heading.textContent = title;
                        tip.append(heading);
                        for (const line of lines) {
                            const div = document.createElement('div');
                            div.textContent = line;
                            tip.append(div);
                        }
                        tip.hidden = false;
                        const panelRect = panel.getBoundingClientRect();
                        const rect = target.getBoundingClientRect();
                        const left = Math.min(
                            Math.max(8, rect.left - panelRect.left + rect.width / 2 - tip.offsetWidth / 2),
                            Math.max(8, panelRect.width - tip.offsetWidth - 8)
                        );
                        const top = Math.max(4, rect.top - panelRect.top - tip.offsetHeight - 8);
                        tip.style.left = `${left}px`;
                        tip.style.top = `${top}px`;
                    },
                    hide() { tip.hidden = true; }
                };
            }

            function setRentalKpi(key, valueText, subText, positive) {
                const slot = document.querySelector(`[data-rental-kpi="${key}"]`);
                if (!slot) return;
                slot.textContent = '';
                const strong = document.createElement('strong');
                strong.textContent = valueText;
                const sub = document.createElement('span');
                sub.textContent = subText;
                if (positive) sub.className = 'kpi-positive';
                slot.append(strong, sub);
            }

            function renderRentalDonut(panel, total, centerLabel, slices, ariaLabel, emptyText) {
                if (!total) {
                    panel.innerHTML = `<div class="chart-empty">${emptyText}</div>`;
                    return;
                }

                const wrap = document.createElement('div');
                wrap.className = 'donut-layout';
                const R = 64, C = 2 * Math.PI * R;
                const svg = rentSvgEl('svg', { viewBox: '0 0 180 180', class: 'report-chart-svg', role: 'img', 'aria-label': ariaLabel });
                svg.append(rentSvgEl('circle', { cx: 90, cy: 90, r: R, fill: 'none', stroke: '#f1f5f9', 'stroke-width': 24 }));

                let offset = 0;
                const nonZeroCount = slices.filter((x) => x.count > 0).length;
                slices.forEach((s) => {
                    if (s.count <= 0) return;
                    const len = (s.count / total) * C;
                    const gap = nonZeroCount > 1 ? 2.5 : 0;
                    const seg = rentSvgEl('circle', {
                        cx: 90, cy: 90, r: R,
                        fill: 'none', stroke: s.color, 'stroke-width': 24,
                        'stroke-dasharray': `${Math.max(1, len - gap)} ${C}`,
                        'stroke-dashoffset': -offset,
                        transform: 'rotate(-90 90 90)'
                    });
                    const pct = Math.round((s.count / total) * 100);
                    seg.append(rentSvgEl('title', null, `${s.label}: ${intFmt.format(s.count)} (${pct}%)`));
                    svg.append(seg);
                    offset += len;
                });

                svg.append(rentSvgEl('text', { x: 90, y: 88, 'text-anchor': 'middle', class: 'donut-center-total' }, intFmt.format(total)));
                svg.append(rentSvgEl('text', { x: 90, y: 106, 'text-anchor': 'middle', class: 'donut-center-label' }, centerLabel));

                const legend = document.createElement('ul');
                legend.className = 'donut-legend';
                slices.forEach((s) => {
                    const pct = Math.round((s.count / total) * 100);
                    const li = document.createElement('li');
                    const dot = document.createElement('span');
                    dot.className = 'donut-dot';
                    dot.style.background = s.color;
                    const label = document.createElement('span');
                    label.className = 'donut-legend-label';
                    label.textContent = s.label;
                    const metric = document.createElement('span');
                    metric.className = 'donut-legend-metric';
                    const strong = document.createElement('strong');
                    strong.textContent = intFmt.format(s.count);
                    metric.append(strong, `(${pct}%)`);
                    li.append(dot, label, metric);
                    legend.append(li);
                });

                wrap.append(svg, legend);
                panel.append(wrap);
            }

            function renderRentalPipeline(panel, pipe) {
                const total = pipe.total || 0;
                setRentalKpi('rental-pipeline', intFmt.format(total), `${intFmt.format(pipe.awaitingPickup || 0)} awaiting pickup`, false);
                renderRentalDonut(
                    panel,
                    total,
                    'Records',
                    [
                        { label: 'Returned', count: pipe.returned || 0, color: '#10b981' },
                        { label: 'Awaiting pickup', count: pipe.awaitingPickup || 0, color: '#38bdf8' },
                        { label: 'Open rentals', count: pipe.openRentals || 0, color: '#f59e0b' },
                        { label: 'Cancelled', count: pipe.cancelled || 0, color: '#ef4444' }
                    ],
                    'Rental desk pipeline donut chart',
                    'No reservation records are available.'
                );
            }

            function renderRentalCategories(panel, cats) {
                setRentalKpi('rental-categories', intFmt.format(cats.total || 0), `Top ${Math.min(8, cats.count || 0)} of ${cats.count || 0} classes`, true);
                const items = cats.items || [];
                if (!items.length) {
                    panel.innerHTML = '<div class="chart-empty">No category booking records are available.</div>';
                    return;
                }

                const W = 540, H = 228, padL = 42, padR = 14, padT = 22, padB = 40;
                const plotW = W - padL - padR, plotH = H - padT - padB;
                const maxVal = rentNiceMax(Math.max(...items.map((c) => c.total)));
                const peakVal = Math.max(...items.map((c) => c.total));

                const svg = rentSvgEl('svg', { viewBox: `0 0 ${W} ${H}`, class: 'report-chart-svg', role: 'img', 'aria-label': 'Bookings by vehicle category bar chart' });
                const defs = rentSvgEl('defs');
                const grad = rentSvgEl('linearGradient', { id: 'rentalCatBarGrad', x1: '0', y1: '0', x2: '0', y2: '1' });
                grad.append(rentSvgEl('stop', { offset: '0%', 'stop-color': '#38bdf8' }), rentSvgEl('stop', { offset: '100%', 'stop-color': '#0284c7' }));
                defs.append(grad);
                svg.append(defs);

                for (let i = 0; i <= 4; i++) {
                    const y = padT + (plotH * i) / 4;
                    const tickVal = maxVal * (1 - i / 4);
                    svg.append(rentSvgEl('line', { x1: padL, y1: y, x2: W - padR, y2: y, class: 'chart-grid-line' }));
                    svg.append(rentSvgEl('text', { x: padL - 7, y: y + 3.5, 'text-anchor': 'end', class: 'chart-axis-label' }, compactFmt.format(tickVal)));
                }

                const tip = rentBindTooltip(panel);
                const step = plotW / items.length;
                const barW = Math.min(34, Math.max(14, step * 0.56));

                items.forEach((c, idx) => {
                    const barH = Math.max(2, (c.total / maxVal) * plotH);
                    const x = padL + idx * step + (step - barW) / 2;
                    const y = padT + plotH - barH;
                    const isPeak = c.total === peakVal;
                    const rect = rentSvgEl('rect', {
                        x, y, width: barW, height: barH, rx: 4,
                        fill: isPeak ? 'url(#rentalCatBarGrad)' : '#38bdf8',
                        class: 'chart-bar', tabindex: '0'
                    });
                    const show = () => tip.show(rect, c.name, [
                        `Total bookings: ${intFmt.format(c.total)}`,
                        `Converted to rental: ${intFmt.format(c.converted)}`,
                        `Confirmed: ${intFmt.format(c.confirmed)}`
                    ]);
                    rect.addEventListener('mouseenter', show);
                    rect.addEventListener('focus', show);
                    rect.addEventListener('mouseleave', tip.hide);
                    rect.addEventListener('blur', tip.hide);
                    svg.append(rect);

                    svg.append(rentSvgEl('text', {
                        x: x + barW / 2, y: y - 5, 'text-anchor': 'middle', class: 'chart-bar-value'
                    }, intFmt.format(c.total)));

                    const shortName = c.name.length > 10 ? c.name.slice(0, 9) + '\u2026' : c.name;
                    svg.append(rentSvgEl('text', {
                        x: x + barW / 2, y: H - 14, 'text-anchor': 'middle', class: 'chart-axis-label'
                    }, shortName));
                });

                panel.prepend(svg);
            }

            function renderRentalMonthly(panel, monthly) {
                setRentalKpi('rental-monthly', intFmt.format(monthly.total || 0), 'Bookings (last 12 months)', false);
                const months = monthly.months || [];
                if (!months.length) {
                    panel.innerHTML = '<div class="chart-empty">No monthly booking records are available.</div>';
                    return;
                }

                const W = 540, H = 228, padL = 42, padR = 16, padT = 22, padB = 34;
                const plotW = W - padL - padR, plotH = H - padT - padB;
                const maxVal = rentNiceMax(Math.max(...months.map((m) => m.total)));

                const svg = rentSvgEl('svg', { viewBox: `0 0 ${W} ${H}`, class: 'report-chart-svg', role: 'img', 'aria-label': 'Monthly booking activity trend chart' });
                const defs = rentSvgEl('defs');
                const grad = rentSvgEl('linearGradient', { id: 'rentalMonthAreaGrad', x1: '0', y1: '0', x2: '0', y2: '1' });
                grad.append(rentSvgEl('stop', { offset: '0%', 'stop-color': '#38bdf8', 'stop-opacity': '0.32' }), rentSvgEl('stop', { offset: '100%', 'stop-color': '#38bdf8', 'stop-opacity': '0.02' }));
                defs.append(grad);
                svg.append(defs);

                for (let i = 0; i <= 4; i++) {
                    const y = padT + (plotH * i) / 4;
                    const tickVal = maxVal * (1 - i / 4);
                    svg.append(rentSvgEl('line', { x1: padL, y1: y, x2: W - padR, y2: y, class: 'chart-grid-line' }));
                    svg.append(rentSvgEl('text', { x: padL - 7, y: y + 3.5, 'text-anchor': 'end', class: 'chart-axis-label' }, compactFmt.format(tickVal)));
                }

                const pts = months.map((m, idx) => ({
                    ...m,
                    x: months.length === 1 ? padL + plotW / 2 : padL + (idx * plotW) / (months.length - 1),
                    y: padT + plotH - (m.total / maxVal) * plotH
                }));

                function smoothPath(points) {
                    if (points.length === 1) return `M ${points[0].x} ${points[0].y}`;
                    let d = `M ${points[0].x} ${points[0].y}`;
                    for (let i = 0; i < points.length - 1; i++) {
                        const p0 = points[i], p1 = points[i + 1];
                        const midX = (p0.x + p1.x) / 2;
                        d += ` C ${midX} ${p0.y}, ${midX} ${p1.y}, ${p1.x} ${p1.y}`;
                    }
                    return d;
                }

                const lineD = smoothPath(pts);
                const areaD = `${lineD} L ${pts[pts.length - 1].x} ${padT + plotH} L ${pts[0].x} ${padT + plotH} Z`;
                svg.append(rentSvgEl('path', { d: areaD, fill: 'url(#rentalMonthAreaGrad)' }));
                svg.append(rentSvgEl('path', { d: lineD, fill: 'none', stroke: '#0284c7', 'stroke-width': '2.4', 'stroke-linecap': 'round' }));

                const tip = rentBindTooltip(panel);
                pts.forEach((p) => {
                    const dot = rentSvgEl('circle', {
                        cx: p.x, cy: p.y, r: 4.5,
                        fill: '#fff', stroke: '#111827', 'stroke-width': '2.2',
                        class: 'chart-point', tabindex: '0'
                    });
                    const show = () => tip.show(dot, p.month, [
                        `Total bookings: ${intFmt.format(p.total)}`,
                        `Returned: ${intFmt.format(p.returned)} \u00b7 Open: ${intFmt.format(p.open)}`,
                        `Awaiting pickup: ${intFmt.format(p.awaiting)} \u00b7 Cancelled: ${intFmt.format(p.cancelled)}`
                    ]);
                    dot.addEventListener('mouseenter', show);
                    dot.addEventListener('focus', show);
                    dot.addEventListener('mouseleave', tip.hide);
                    dot.addEventListener('blur', tip.hide);
                    svg.append(dot);

                    const labelParts = p.shortLabel.split(' ');
                    svg.append(rentSvgEl('text', {
                        x: p.x, y: H - 12, 'text-anchor': 'middle', class: 'chart-axis-label'
                    }, pts.length > 9 ? labelParts[0] : p.shortLabel));
                });

                panel.prepend(svg);
            }

            function renderRentalLicenses(panel, lic) {
                const total = lic.total || 0;
                const valid = lic.valid || 0;
                const pct = total ? Math.round((valid / total) * 100) : 0;
                setRentalKpi('rental-licenses', intFmt.format(total), `${pct}% pickup-ready`, true);
                renderRentalDonut(
                    panel,
                    total,
                    'Customers',
                    [
                        { label: 'Valid license', count: valid, color: '#10b981' },
                        { label: 'Expired', count: lic.expired || 0, color: '#ef4444' },
                        { label: 'Missing', count: lic.missing || 0, color: '#f59e0b' }
                    ],
                    'Customer license readiness donut chart',
                    'No customer license records are available.'
                );
            }

            const rentalRenderers = {
                'rental-pipeline': (panel) => renderRentalPipeline(panel, data.pipeline || {}),
                'rental-categories': (panel) => renderRentalCategories(panel, data.categories || {}),
                'rental-monthly': (panel) => renderRentalMonthly(panel, data.monthly || {}),
                'rental-licenses': (panel) => renderRentalLicenses(panel, data.licenses || {})
            };

            for (const card of document.querySelectorAll('[data-rental-card]')) {
                const key = card.dataset.rentalCard;
                const visualPanel = card.querySelector('[data-report-panel="visual"]');
                const tablePanel = card.querySelector('[data-report-panel="table"]');
                const toggle = card.querySelector('.report-view-toggle');
                if (!rentalRenderers[key] || !visualPanel || !tablePanel || !toggle) continue;

                rentalRenderers[key](visualPanel);
                visualPanel.hidden = false;
                tablePanel.hidden = true;
                toggle.hidden = false;

                const tabs = toggle.querySelectorAll('[data-report-tab]');
                tabs.forEach((tab) => tab.addEventListener('click', () => {
                    const showVisual = tab.dataset.reportTab === 'visual';
                    visualPanel.hidden = !showVisual;
                    tablePanel.hidden = showVisual;
                    tabs.forEach((t) => t.setAttribute('aria-selected', String(t === tab)));
                }));
            }
        } catch (error) {
            // Fall back cleanly to the server-rendered GridView tables.
        }
    }

    // Live distance & fuel difference preview on Vehicle Return form.
    const returnPreview = document.querySelector('[data-return-preview]');
    if (returnPreview) {
        const formPanel = returnPreview.closest('[data-pickup-odometer]');
        const odoInput = document.querySelector('[data-return-odometer]');
        const fuelInput = document.querySelector('[data-return-fuel]');
        const distOut = returnPreview.querySelector('[data-return-distance]');
        const fuelOut = returnPreview.querySelector('[data-return-fuel-diff]');
        if (formPanel && odoInput && fuelInput && distOut && fuelOut) {
            const pickupOdo = formPanel.dataset.pickupOdometer !== '' ? Number(formPanel.dataset.pickupOdometer) : NaN;
            const pickupFuel = formPanel.dataset.pickupFuel !== '' ? Number(formPanel.dataset.pickupFuel) : NaN;
            const locale = formPanel.dataset.returnCulture || document.documentElement.lang || 'en';
            const intFmt = new Intl.NumberFormat(locale, { maximumFractionDigits: 0 });
            const decFmt = new Intl.NumberFormat(locale, { minimumFractionDigits: 2, maximumFractionDigits: 2 });

            function updateReturnPreview() {
                const odoText = odoInput.value.trim();
                if (!Number.isNaN(pickupOdo) && /^\d+$/.test(odoText)) {
                    const diff = Number(odoText) - pickupOdo;
                    if (diff < 0) {
                        distOut.textContent = `${intFmt.format(diff)} km (below pickup)`;
                        distOut.className = 'preview-danger';
                    } else {
                        distOut.textContent = `+${intFmt.format(diff)} km`;
                        distOut.className = 'preview-ok';
                    }
                } else {
                    distOut.textContent = '\u2014';
                    distOut.className = '';
                }

                const fuelVal = parseFloat(fuelInput.value.replace(',', '.'));
                if (!Number.isNaN(pickupFuel) && fuelInput.value.trim() !== '' && !Number.isNaN(fuelVal) && fuelVal >= 0 && fuelVal <= 100) {
                    const delta = Math.round((fuelVal - pickupFuel) * 100) / 100;
                    const sign = delta > 0 ? '+' : '';
                    fuelOut.textContent = `${sign}${decFmt.format(delta)} pts`;
                    fuelOut.className = delta < 0 ? 'preview-warn' : 'preview-ok';
                } else {
                    fuelOut.textContent = '\u2014';
                    fuelOut.className = '';
                }
            }

            odoInput.addEventListener('input', updateReturnPreview);
            fuelInput.addEventListener('input', updateReturnPreview);
            returnPreview.hidden = false;
            updateReturnPreview();
        }
    }

    // Server-side page size selector in shared RentalPagerBar.
    for (const select of document.querySelectorAll('[data-pager-size-select]')) {
        select.addEventListener('change', () => {
            const option = select.selectedOptions && select.selectedOptions[0];
            if (option && option.dataset.url) {
                window.location.assign(option.dataset.url);
            }
        });
    }

    // Native confirmation modal triggers (e.g., Customers > Delete customer).
    for (const trigger of document.querySelectorAll('[data-open-dialog]')) {
        const dialog = document.getElementById(trigger.dataset.openDialog);
        if (!dialog || typeof dialog.showModal !== 'function') continue;

        trigger.addEventListener('click', (event) => {
            event.preventDefault();
            if (!dialog.open) {
                dialog.showModal();
            }
        });

        for (const closer of dialog.querySelectorAll('[data-close-dialog]')) {
            closer.addEventListener('click', () => dialog.close());
        }

        dialog.addEventListener('click', (event) => {
            if (event.target === dialog) {
                dialog.close();
            }
        });
    }

    // Interactive Optional Services picker on Create Reservation.
    const servicePicker = document.querySelector('[data-service-picker]');
    const serviceCatalogNode = document.querySelector('#reservation-service-catalog');
    if (servicePicker && serviceCatalogNode) {
        try {
            const payload = JSON.parse(serviceCatalogNode.textContent || '{}');
            const services = payload.services || [];
            const byId = new Map(services.map((s) => [s.id, s]));
            const locale = payload.culture || document.documentElement.lang || 'en';
            const moneyFmt = new Intl.NumberFormat(locale, { minimumFractionDigits: 2, maximumFractionDigits: 2 });

            const select = servicePicker.querySelector('[data-service-select]');
            const addBtn = servicePicker.querySelector('[data-service-add]');
            const listEl = servicePicker.querySelector('[data-service-list]');
            const emptyNote = servicePicker.querySelector('[data-service-empty]');
            const subtotalBar = servicePicker.querySelector('[data-service-subtotal-bar]');
            const subtotalOut = servicePicker.querySelector('[data-service-subtotal]');
            const fallbackBox = document.querySelector('[data-service-fallback]');
            const hiddenInput = document.querySelector('[data-service-input]');

            if (select && addBtn && listEl && hiddenInput) {
                const selected = new Map();

                for (const line of (hiddenInput.value || '').split('\n')) {
                    const parts = line.split(',');
                    if (parts.length !== 2) continue;
                    const id = Number(parts[0].trim());
                    const qty = Number(parts[1].trim());
                    const svc = byId.get(id);
                    if (svc && Number.isInteger(qty) && qty >= 1) {
                        selected.set(id, Math.min(qty, svc.maxQty));
                    }
                }

                function syncTextarea() {
                    hiddenInput.value = Array.from(selected.entries())
                        .map(([id, qty]) => `${id}, ${qty}`)
                        .join('\n');
                }

                function renderOptions() {
                    const current = select.value;
                    select.textContent = '';
                    const placeholder = document.createElement('option');
                    placeholder.value = '';
                    placeholder.textContent = 'Choose a service to add...';
                    select.append(placeholder);

                    for (const svc of services) {
                        const opt = document.createElement('option');
                        opt.value = String(svc.id);
                        const added = selected.has(svc.id);
                        const cap = svc.maxQty === 1 ? 'Single unit' : `Up to ${svc.maxQty}`;
                        opt.textContent = `${svc.name} \u2014 \u20ba${moneyFmt.format(svc.unitFee)} (${cap})${added ? ' \u2713 Added' : ''}`;
                        opt.disabled = added;
                        select.append(opt);
                    }

                    select.value = current && !selected.has(Number(current)) ? current : '';
                    addBtn.disabled = !select.value;
                }

                function renderList() {
                    listEl.textContent = '';
                    let total = 0;

                    for (const [id, qty] of selected.entries()) {
                        const svc = byId.get(id);
                        if (!svc) continue;
                        const lineTotal = svc.unitFee * qty;
                        total += lineTotal;

                        const li = document.createElement('li');
                        li.className = 'selected-service-item';

                        const info = document.createElement('div');
                        info.className = 'selected-service-info';
                        const nameEl = document.createElement('strong');
                        nameEl.textContent = svc.name;
                        const feeEl = document.createElement('span');
                        feeEl.textContent = `\u20ba${moneyFmt.format(svc.unitFee)} / unit`;
                        info.append(nameEl, feeEl);

                        const controls = document.createElement('div');
                        controls.className = 'selected-service-controls';

                        if (svc.maxQty > 1) {
                            const stepper = document.createElement('div');
                            stepper.className = 'service-qty-stepper';
                            stepper.setAttribute('aria-label', `${svc.name} quantity`);

                            const minus = document.createElement('button');
                            minus.type = 'button';
                            minus.textContent = '\u2212';
                            minus.setAttribute('aria-label', `Decrease ${svc.name} quantity`);
                            minus.disabled = qty <= 1;
                            minus.addEventListener('click', () => {
                                if (qty > 1) {
                                    selected.set(id, qty - 1);
                                    refresh();
                                }
                            });

                            const val = document.createElement('span');
                            val.className = 'service-qty-value';
                            val.textContent = String(qty);

                            const plus = document.createElement('button');
                            plus.type = 'button';
                            plus.textContent = '+';
                            plus.setAttribute('aria-label', `Increase ${svc.name} quantity`);
                            plus.disabled = qty >= svc.maxQty;
                            plus.addEventListener('click', () => {
                                if (qty < svc.maxQty) {
                                    selected.set(id, qty + 1);
                                    refresh();
                                }
                            });

                            stepper.append(minus, val, plus);
                            controls.append(stepper);
                        } else {
                            const single = document.createElement('span');
                            single.className = 'service-single-pill';
                            single.textContent = '1\u00d7 fixed';
                            controls.append(single);
                        }

                        const lineOut = document.createElement('span');
                        lineOut.className = 'service-line-total';
                        lineOut.textContent = `\u20ba${moneyFmt.format(lineTotal)}`;

                        const remove = document.createElement('button');
                        remove.type = 'button';
                        remove.className = 'service-remove-btn';
                        remove.textContent = '\u00d7';
                        remove.setAttribute('aria-label', `Remove ${svc.name}`);
                        remove.addEventListener('click', () => {
                            selected.delete(id);
                            refresh();
                        });

                        controls.append(lineOut, remove);
                        li.append(info, controls);
                        listEl.append(li);
                    }

                    const hasItems = selected.size > 0;
                    emptyNote.hidden = hasItems;
                    subtotalBar.hidden = !hasItems;
                    subtotalOut.textContent = `\u20ba${moneyFmt.format(total)}`;
                    servicePicker.dataset.servicesTotal = String(total);
                    servicePicker.dataset.culture = locale;
                    document.dispatchEvent(new CustomEvent('cardone:services-changed', { detail: { total } }));
                }

                function refresh() {
                    syncTextarea();
                    renderOptions();
                    renderList();
                }

                select.addEventListener('change', () => { addBtn.disabled = !select.value; });
                addBtn.addEventListener('click', () => {
                    const id = Number(select.value);
                    if (byId.has(id) && !selected.has(id)) {
                        selected.set(id, 1);
                        refresh();
                    }
                });

                if (fallbackBox) fallbackBox.hidden = true;
                servicePicker.hidden = false;
                refresh();
            }
        } catch (error) {
            // Fall back cleanly to the server-rendered manual input.
        }
    }

    // Searchable Vehicle Picker, Searchable Customer Filter, Auto-Quote & Live Grand Total on Create Reservation.
    const vehiclePicker = document.querySelector('[data-vehicle-picker]');
    const vehicleCatalogNode = document.querySelector('#reservation-vehicle-catalog');
    const pickupInput = document.querySelector('[data-reserve-pickup]');
    const returnInput = document.querySelector('[data-reserve-return]');
    const vehicleIdInput = document.querySelector('[data-reserve-vehicle-id]');
    const refreshQuoteBtn = document.querySelector('[data-refresh-quote]');

    function triggerQuoteRefreshIfReady() {
        if (!pickupInput || !returnInput || !vehicleIdInput || !refreshQuoteBtn) return;
        const vid = Number(vehicleIdInput.value.trim());
        if (pickupInput.value && returnInput.value && returnInput.value > pickupInput.value && Number.isInteger(vid) && vid > 0) {
            refreshQuoteBtn.click();
        }
    }

    if (vehiclePicker && vehicleCatalogNode && vehicleIdInput) {
        try {
            const vehicles = JSON.parse(vehicleCatalogNode.textContent || '[]');
            const byId = new Map(vehicles.map((v) => [v.id, v]));
            const searchBox = vehiclePicker.querySelector('[data-vehicle-search]');
            const menu = vehiclePicker.querySelector('[data-vehicle-menu]');
            const fallback = document.querySelector('[data-vehicle-fallback]');

            const formatVehicle = (v) => `${v.plate} \u00b7 ${v.make} ${v.model} (${v.year})`;

            const currentId = Number(vehicleIdInput.value.trim());
            if (byId.has(currentId)) {
                searchBox.value = formatVehicle(byId.get(currentId));
            }

            function renderVehicleMenu(query) {
                const q = (query || '').trim().toLocaleLowerCase();
                const matches = vehicles.filter((v) =>
                    !q || `${v.plate} ${v.make} ${v.model} ${v.year} ${v.category} #${v.id}`.toLocaleLowerCase().includes(q)
                ).slice(0, 25);

                menu.textContent = '';
                if (!matches.length) {
                    const li = document.createElement('li');
                    li.className = 'p-2 text-muted small';
                    li.textContent = 'No matching active vehicles.';
                    menu.append(li);
                } else {
                    for (const v of matches) {
                        const li = document.createElement('li');
                        const btn = document.createElement('button');
                        btn.type = 'button';
                        const left = document.createElement('span');
                        left.textContent = formatVehicle(v);
                        const meta = document.createElement('span');
                        meta.className = 'searchable-picker-meta';
                        meta.textContent = v.category;
                        btn.append(left, meta);
                        btn.addEventListener('click', () => {
                            vehicleIdInput.value = String(v.id);
                            searchBox.value = formatVehicle(v);
                            menu.hidden = true;
                            updateReserveReadiness();
                            triggerQuoteRefreshIfReady();
                        });
                        li.append(btn);
                        menu.append(li);
                    }
                }
                menu.hidden = false;
            }

            searchBox.addEventListener('focus', () => renderVehicleMenu(searchBox.value));
            searchBox.addEventListener('input', () => {
                const cur = byId.get(Number(vehicleIdInput.value.trim()));
                if (!cur || searchBox.value.trim() !== formatVehicle(cur)) {
                    vehicleIdInput.value = '';
                    updateReserveReadiness();
                }
                renderVehicleMenu(searchBox.value);
            });
            searchBox.addEventListener('keydown', (e) => { if (e.key === 'Enter') e.preventDefault(); });
            document.addEventListener('click', (e) => {
                if (!vehiclePicker.contains(e.target)) menu.hidden = true;
            });

            if (fallback) fallback.hidden = true;
            vehiclePicker.hidden = false;
        } catch (error) {
            // Keep manual fallback visible.
        }
    }

    if (pickupInput && returnInput) {
        pickupInput.addEventListener('change', () => { updateReserveReadiness(); triggerQuoteRefreshIfReady(); });
        returnInput.addEventListener('change', () => { updateReserveReadiness(); triggerQuoteRefreshIfReady(); });
    }

    const customerPicker = document.querySelector('[data-customer-picker]');
    const customerSelect = document.querySelector('[data-reserve-customer]');
    const customerFallback = document.querySelector('[data-customer-fallback]');
    if (customerPicker && customerSelect) {
        const searchInput = customerPicker.querySelector('[data-customer-search]');
        const menu = customerPicker.querySelector('[data-customer-menu]');
        const countEl = customerPicker.querySelector('[data-customer-count]');
        const allCustomers = Array.from(customerSelect.options)
            .filter((opt) => opt.value !== '')
            .map((opt) => {
                const tagMatch = opt.text.match(/\s*\[(Missing license|Expired license|Not yet valid)\]\s*$/i);
                const licenseTag = tagMatch ? tagMatch[1] : 'Valid license';
                const cleanName = opt.text.replace(/\s*\[(Missing license|Expired license|Not yet valid)\]\s*$/i, '').replace(/\s*\(#\d+\)\s*$/, '').trim();
                return {
                    id: opt.value,
                    name: cleanName || opt.text,
                    licenseTag,
                    isLicenseOk: !tagMatch,
                    searchText: `${cleanName} ${licenseTag} ${opt.text}`.toLocaleLowerCase()
                };
            });
        const byId = new Map(allCustomers.map((c) => [c.id, c]));

        const currentCustomer = byId.get(customerSelect.value);
        if (currentCustomer) {
            searchInput.value = currentCustomer.name;
        }

        function updateCustomerHint(matchedCount, query) {
            if (!countEl) return;
            const selected = byId.get(customerSelect.value);
            if (selected && !query) {
                countEl.textContent = selected.isLicenseOk
                    ? `Selected: ${selected.name} \u00b7 Valid driver\u2019s license`
                    : `Selected: ${selected.name} \u00b7 ${selected.licenseTag} (needed at pickup)`;
            } else if (query) {
                countEl.textContent = `${matchedCount} matching customer(s) \u2014 click one to select`;
            } else {
                countEl.textContent = `Search across ${allCustomers.length} customers`;
            }
        }

        function renderCustomerMenu(query) {
            const q = (query || '').trim().toLocaleLowerCase();
            const matches = allCustomers.filter((c) => !q || c.searchText.includes(q));
            const shown = matches.slice(0, 30);

            menu.textContent = '';
            if (!shown.length) {
                const li = document.createElement('li');
                li.className = 'p-2 text-muted small';
                li.textContent = 'No matching customers found.';
                menu.append(li);
            } else {
                for (const c of shown) {
                    const li = document.createElement('li');
                    const btn = document.createElement('button');
                    btn.type = 'button';
                    const left = document.createElement('span');
                    left.textContent = c.name;
                    const badge = document.createElement('span');
                    badge.className = 'admin-pill ' + (c.isLicenseOk ? 'license-valid' : (c.licenseTag.toLowerCase().includes('expired') ? 'license-expired' : 'license-missing'));
                    badge.textContent = c.isLicenseOk ? 'Valid' : c.licenseTag.replace(' license', '');
                    btn.append(left, badge);
                    btn.addEventListener('click', () => {
                        customerSelect.value = c.id;
                        searchInput.value = c.name;
                        menu.hidden = true;
                        updateCustomerHint(matches.length, '');
                        updateReserveReadiness();
                    });
                    li.append(btn);
                    menu.append(li);
                }
                if (matches.length > shown.length) {
                    const more = document.createElement('li');
                    more.className = 'p-2 text-muted small';
                    more.textContent = `Showing first ${shown.length} of ${matches.length} — type more to narrow down.`;
                    menu.append(more);
                }
            }

            updateCustomerHint(matches.length, q);
            menu.hidden = false;
        }

        searchInput.addEventListener('focus', () => renderCustomerMenu(searchInput.value));
        searchInput.addEventListener('input', () => {
            const current = byId.get(customerSelect.value);
            if (!current || searchInput.value.trim() !== current.name) {
                customerSelect.value = '';
                updateReserveReadiness();
            }
            renderCustomerMenu(searchInput.value);
        });
        searchInput.addEventListener('keydown', (e) => {
            if (e.key === 'Enter') {
                e.preventDefault();
                const firstBtn = menu.querySelector('button');
                if (firstBtn) firstBtn.click();
            } else if (e.key === 'Escape') {
                menu.hidden = true;
            }
        });
        document.addEventListener('click', (e) => {
            if (!customerPicker.contains(e.target)) menu.hidden = true;
        });

        if (customerFallback) customerFallback.hidden = true;
        customerPicker.hidden = false;
        updateCustomerHint(allCustomers.length, '');
    }

    let currentServicesTotal = Number(servicePicker && servicePicker.dataset.servicesTotal ? servicePicker.dataset.servicesTotal : 0) || 0;
    const summaryBar = document.querySelector('[data-reservation-summary-bar]');
    const reserveSubmit = document.querySelector('[data-reserve-submit]');
    const reserveHint = document.querySelector('[data-reserve-hint]');

    function updateReserveReadiness() {
        if (!summaryBar) return;
        const previewEl = document.querySelector('[data-base-estimate]');
        const baseRaw = previewEl ? previewEl.dataset.baseEstimate : '';
        const baseNum = baseRaw !== '' ? Number(baseRaw) : NaN;
        const locale = (servicePicker && servicePicker.dataset.culture) || document.documentElement.lang || 'en-US';
        const fmt = new Intl.NumberFormat(locale, { minimumFractionDigits: 2, maximumFractionDigits: 2 });

        const baseOut = summaryBar.querySelector('[data-summary-base]');
        const svcOut = summaryBar.querySelector('[data-summary-services]');
        const grandOut = summaryBar.querySelector('[data-summary-grand]');
        if (svcOut) svcOut.textContent = `\u20ba${fmt.format(currentServicesTotal)}`;
        if (!Number.isNaN(baseNum)) {
            if (baseOut) baseOut.textContent = `\u20ba${fmt.format(baseNum)}`;
            if (grandOut) grandOut.textContent = `\u20ba${fmt.format(baseNum + currentServicesTotal)}`;
        } else {
            if (baseOut) baseOut.textContent = '\u2014';
            if (grandOut) grandOut.textContent = currentServicesTotal > 0 ? `\u20ba${fmt.format(currentServicesTotal)} (+ base)` : '\u2014';
        }
        summaryBar.hidden = false;

        if (reserveSubmit) {
            const hasDates = Boolean(pickupInput && returnInput && pickupInput.value && returnInput.value && returnInput.value > pickupInput.value);
            const hasVehicle = Boolean(vehicleIdInput && /^\d+$/.test(vehicleIdInput.value.trim()) && Number(vehicleIdInput.value.trim()) > 0);
            const hasCustomer = Boolean(customerSelect && customerSelect.value !== '');
            const ready = hasDates && hasVehicle && hasCustomer;
            reserveSubmit.disabled = !ready;
            if (reserveHint) reserveHint.hidden = ready;
        }
    }

    document.addEventListener('cardone:services-changed', (e) => {
        currentServicesTotal = e.detail && typeof e.detail.total === 'number' ? e.detail.total : 0;
        updateReserveReadiness();
    });
    updateReserveReadiness();

    // Unified English date & date-time picker replacing browser-locale native masks (e.g. gg.aa.yyyy).
    (function initEnglishDatePickers() {
        const inputs = Array.from(document.querySelectorAll('input[type="date"], input[type="datetime-local"]'));
        if (!inputs.length) return;

        const MONTHS_SHORT = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
        const MONTHS_LONG = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
        const WEEKDAYS = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];
        const CALENDAR_ICON = '<svg class="cd-dt-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4" width="18" height="18" rx="2"/><line x1="16" y1="2" x2="16" y2="6"/><line x1="8" y1="2" x2="8" y2="6"/><line x1="3" y1="10" x2="21" y2="10"/></svg>';
        const pad2 = (n) => String(n).padStart(2, '0');

        function parseIsoValue(raw, hasTime) {
            if (!raw) return null;
            const match = raw.trim().match(/^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2}))?)?$/);
            if (!match) return null;
            const year = Number(match[1]);
            const month = Number(match[2]) - 1;
            const day = Number(match[3]);
            if (month < 0 || month > 11 || day < 1 || day > 31) return null;
            const hour = hasTime && match[4] !== undefined ? Number(match[4]) : 0;
            const minute = hasTime && match[5] !== undefined ? Number(match[5]) : 0;
            return { year, month, day, hour, minute };
        }

        function formatDisplay(parts, hasTime) {
            if (!parts) return '';
            const datePart = `${pad2(parts.day)} ${MONTHS_SHORT[parts.month]} ${parts.year}`;
            return hasTime ? `${datePart}, ${pad2(parts.hour)}:${pad2(parts.minute)}` : datePart;
        }

        function formatIso(parts, hasTime, includeSeconds) {
            if (!parts) return '';
            const datePart = `${parts.year}-${pad2(parts.month + 1)}-${pad2(parts.day)}`;
            if (!hasTime) return datePart;
            const sec = includeSeconds ? ':00' : '';
            return `${datePart}T${pad2(parts.hour)}:${pad2(parts.minute)}${sec}`;
        }

        let activePicker = null;
        const popover = document.createElement('div');
        popover.className = 'cd-dt-popover';
        popover.setAttribute('role', 'dialog');
        popover.setAttribute('aria-label', 'Choose date');
        popover.hidden = true;
        document.body.appendChild(popover);

        function positionPopover(trigger) {
            const rect = trigger.getBoundingClientRect();
            const vw = window.innerWidth;
            const vh = window.innerHeight;
            const popW = Math.min(296, vw - 16);
            popover.style.width = `${popW}px`;
            popover.style.left = `${Math.max(8, Math.min(rect.left, vw - popW - 8))}px`;

            const popH = popover.offsetHeight || 330;
            const spaceBelow = vh - rect.bottom - 8;
            const spaceAbove = rect.top - 8;
            if (spaceBelow >= popH || spaceBelow >= spaceAbove) {
                popover.style.top = `${Math.min(vh - popH - 8, rect.bottom + 6)}px`;
            } else {
                popover.style.top = `${Math.max(8, rect.top - popH - 6)}px`;
            }
        }

        function closePopover(commitChange) {
            if (!activePicker) return;
            const current = activePicker;
            activePicker = null;
            popover.hidden = true;
            current.trigger.setAttribute('aria-expanded', 'false');
            current.trigger.classList.remove('is-open');
            if (commitChange && current.input.value !== current.openValue) {
                current.input.dispatchEvent(new Event('change', { bubbles: true }));
            }
        }

        function renderPopover() {
            if (!activePicker) return;
            const state = activePicker;
            const { hasTime, includeSeconds, input } = state;
            const selected = parseIsoValue(input.value, hasTime);
            const now = new Date();
            const todayY = now.getFullYear();
            const todayM = now.getMonth();
            const todayD = now.getDate();

            const viewYear = state.viewYear;
            const viewMonth = state.viewMonth;
            const minYear = Math.min(1940, viewYear - 5);
            const maxYear = Math.max(todayY + 25, viewYear + 5);

            popover.innerHTML = '';

            // Header with prev/next arrows and English month/year selects
            const head = document.createElement('div');
            head.className = 'cd-dt-head';

            const prevBtn = document.createElement('button');
            prevBtn.type = 'button';
            prevBtn.className = 'cd-dt-nav';
            prevBtn.setAttribute('aria-label', 'Previous month');
            prevBtn.textContent = '\u2039';
            prevBtn.addEventListener('click', () => {
                if (state.viewMonth === 0) { state.viewMonth = 11; state.viewYear -= 1; }
                else { state.viewMonth -= 1; }
                renderPopover();
            });

            const monthSelect = document.createElement('select');
            monthSelect.className = 'cd-dt-select';
            monthSelect.setAttribute('aria-label', 'Month');
            MONTHS_LONG.forEach((name, idx) => {
                const opt = document.createElement('option');
                opt.value = String(idx);
                opt.textContent = name;
                if (idx === viewMonth) opt.selected = true;
                monthSelect.appendChild(opt);
            });
            monthSelect.addEventListener('change', () => {
                state.viewMonth = Number(monthSelect.value);
                renderPopover();
            });

            const yearSelect = document.createElement('select');
            yearSelect.className = 'cd-dt-select cd-dt-select-year';
            yearSelect.setAttribute('aria-label', 'Year');
            for (let y = minYear; y <= maxYear; y++) {
                const opt = document.createElement('option');
                opt.value = String(y);
                opt.textContent = String(y);
                if (y === viewYear) opt.selected = true;
                yearSelect.appendChild(opt);
            }
            yearSelect.addEventListener('change', () => {
                state.viewYear = Number(yearSelect.value);
                renderPopover();
            });

            const nextBtn = document.createElement('button');
            nextBtn.type = 'button';
            nextBtn.className = 'cd-dt-nav';
            nextBtn.setAttribute('aria-label', 'Next month');
            nextBtn.textContent = '\u203a';
            nextBtn.addEventListener('click', () => {
                if (state.viewMonth === 11) { state.viewMonth = 0; state.viewYear += 1; }
                else { state.viewMonth += 1; }
                renderPopover();
            });

            head.append(prevBtn, monthSelect, yearSelect, nextBtn);
            popover.appendChild(head);

            // Weekday row
            const wkRow = document.createElement('div');
            wkRow.className = 'cd-dt-weekdays';
            WEEKDAYS.forEach((d) => {
                const span = document.createElement('span');
                span.textContent = d;
                wkRow.appendChild(span);
            });
            popover.appendChild(wkRow);

            // Calendar grid (Monday-first)
            const grid = document.createElement('div');
            grid.className = 'cd-dt-grid';
            const firstOfMonth = new Date(viewYear, viewMonth, 1);
            const startOffset = (firstOfMonth.getDay() + 6) % 7;
            const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
            const prevMonthDays = new Date(viewYear, viewMonth, 0).getDate();
            const totalCells = Math.ceil((startOffset + daysInMonth) / 7) * 7;

            for (let i = 0; i < totalCells; i++) {
                let cellY = viewYear;
                let cellM = viewMonth;
                let cellD;
                let outside = false;
                if (i < startOffset) {
                    outside = true;
                    cellD = prevMonthDays - startOffset + i + 1;
                    cellM = viewMonth === 0 ? 11 : viewMonth - 1;
                    cellY = viewMonth === 0 ? viewYear - 1 : viewYear;
                } else if (i >= startOffset + daysInMonth) {
                    outside = true;
                    cellD = i - startOffset - daysInMonth + 1;
                    cellM = viewMonth === 11 ? 0 : viewMonth + 1;
                    cellY = viewMonth === 11 ? viewYear + 1 : viewYear;
                } else {
                    cellD = i - startOffset + 1;
                }

                const btn = document.createElement('button');
                btn.type = 'button';
                btn.className = 'cd-dt-day';
                if (outside) btn.classList.add('is-outside');
                if (cellY === todayY && cellM === todayM && cellD === todayD) btn.classList.add('is-today');
                if (selected && selected.year === cellY && selected.month === cellM && selected.day === cellD) {
                    btn.classList.add('is-selected');
                    btn.setAttribute('aria-pressed', 'true');
                }
                btn.textContent = String(cellD);
                btn.addEventListener('click', () => {
                    const cur = parseIsoValue(input.value, hasTime);
                    const nextParts = {
                        year: cellY,
                        month: cellM,
                        day: cellD,
                        hour: hasTime ? (cur ? cur.hour : 9) : 0,
                        minute: hasTime ? (cur ? cur.minute : 0) : 0
                    };
                    input.value = formatIso(nextParts, hasTime, includeSeconds);
                    state.viewYear = cellY;
                    state.viewMonth = cellM;
                    state.syncLabel();
                    input.dispatchEvent(new Event('input', { bubbles: true }));
                    if (hasTime) {
                        renderPopover();
                    } else {
                        closePopover(true);
                        state.trigger.focus();
                    }
                });
                grid.appendChild(btn);
            }
            popover.appendChild(grid);

            // Time selector row for datetime-local inputs
            if (hasTime) {
                const timeRow = document.createElement('div');
                timeRow.className = 'cd-dt-time';

                const timeLabel = document.createElement('span');
                timeLabel.className = 'cd-dt-time-label';
                timeLabel.textContent = 'Time';

                const hourSelect = document.createElement('select');
                hourSelect.className = 'cd-dt-select cd-dt-select-time';
                hourSelect.setAttribute('aria-label', 'Hour');
                const curHour = selected ? selected.hour : 9;
                for (let h = 0; h < 24; h++) {
                    const opt = document.createElement('option');
                    opt.value = String(h);
                    opt.textContent = pad2(h);
                    if (h === curHour) opt.selected = true;
                    hourSelect.appendChild(opt);
                }

                const colon = document.createElement('span');
                colon.className = 'cd-dt-colon';
                colon.textContent = ':';

                const minSelect = document.createElement('select');
                minSelect.className = 'cd-dt-select cd-dt-select-time';
                minSelect.setAttribute('aria-label', 'Minute');
                const curMin = selected ? selected.minute : 0;
                const minuteChoices = [];
                for (let m = 0; m < 60; m += 5) minuteChoices.push(m);
                if (!minuteChoices.includes(curMin)) {
                    minuteChoices.push(curMin);
                    minuteChoices.sort((a, b) => a - b);
                }
                minuteChoices.forEach((m) => {
                    const opt = document.createElement('option');
                    opt.value = String(m);
                    opt.textContent = pad2(m);
                    if (m === curMin) opt.selected = true;
                    minSelect.appendChild(opt);
                });

                const applyTimeChange = () => {
                    const cur = parseIsoValue(input.value, true) || {
                        year: state.viewYear,
                        month: state.viewMonth,
                        day: Math.min(todayD, new Date(state.viewYear, state.viewMonth + 1, 0).getDate()),
                        hour: 9,
                        minute: 0
                    };
                    cur.hour = Number(hourSelect.value);
                    cur.minute = Number(minSelect.value);
                    input.value = formatIso(cur, true, includeSeconds);
                    state.syncLabel();
                    input.dispatchEvent(new Event('input', { bubbles: true }));
                };
                hourSelect.addEventListener('change', applyTimeChange);
                minSelect.addEventListener('change', applyTimeChange);

                const timeControls = document.createElement('div');
                timeControls.className = 'cd-dt-time-controls';
                timeControls.append(hourSelect, colon, minSelect);
                timeRow.append(timeLabel, timeControls);
                popover.appendChild(timeRow);
            }

            // Footer actions
            const foot = document.createElement('div');
            foot.className = 'cd-dt-foot';

            const leftActions = document.createElement('div');
            leftActions.className = 'cd-dt-foot-left';

            if (!input.required) {
                const clearBtn = document.createElement('button');
                clearBtn.type = 'button';
                clearBtn.className = 'cd-dt-action';
                clearBtn.textContent = 'Clear';
                clearBtn.addEventListener('click', () => {
                    input.value = '';
                    state.syncLabel();
                    input.dispatchEvent(new Event('input', { bubbles: true }));
                    closePopover(true);
                    state.trigger.focus();
                });
                leftActions.appendChild(clearBtn);
            }

            const nowBtn = document.createElement('button');
            nowBtn.type = 'button';
            nowBtn.className = 'cd-dt-action';
            nowBtn.textContent = hasTime ? 'Now' : 'Today';
            nowBtn.addEventListener('click', () => {
                const d = new Date();
                const parts = {
                    year: d.getFullYear(),
                    month: d.getMonth(),
                    day: d.getDate(),
                    hour: d.getHours(),
                    minute: d.getMinutes()
                };
                input.value = formatIso(parts, hasTime, includeSeconds);
                state.viewYear = parts.year;
                state.viewMonth = parts.month;
                state.syncLabel();
                input.dispatchEvent(new Event('input', { bubbles: true }));
                closePopover(true);
                state.trigger.focus();
            });
            leftActions.appendChild(nowBtn);
            foot.appendChild(leftActions);

            if (hasTime) {
                const doneBtn = document.createElement('button');
                doneBtn.type = 'button';
                doneBtn.className = 'cd-dt-done';
                doneBtn.textContent = 'Done';
                doneBtn.addEventListener('click', () => {
                    closePopover(true);
                    state.trigger.focus();
                });
                foot.appendChild(doneBtn);
            }

            popover.appendChild(foot);
            positionPopover(state.trigger);
        }

        inputs.forEach((input) => {
            if (input.dataset.cdDtInit === 'true' || input.disabled || input.readOnly) return;
            input.dataset.cdDtInit = 'true';

            const hasTime = input.type === 'datetime-local';
            const includeSeconds = hasTime && input.getAttribute('step') === '1';

            const wrap = document.createElement('div');
            wrap.className = 'cd-dt-wrap';
            input.parentNode.insertBefore(wrap, input);
            wrap.appendChild(input);
            input.classList.add('cd-dt-native');
            input.tabIndex = -1;
            input.setAttribute('aria-hidden', 'true');

            const trigger = document.createElement('button');
            trigger.type = 'button';
            trigger.className = 'form-control cd-dt-trigger';
            trigger.setAttribute('aria-haspopup', 'dialog');
            trigger.setAttribute('aria-expanded', 'false');
            const describedBy = input.getAttribute('aria-describedby');
            if (describedBy) trigger.setAttribute('aria-describedby', describedBy);

            const textSpan = document.createElement('span');
            textSpan.className = 'cd-dt-value';
            trigger.appendChild(textSpan);
            trigger.insertAdjacentHTML('beforeend', CALENDAR_ICON);
            wrap.appendChild(trigger);

            const placeholder = hasTime ? 'Select date & time' : 'Select date';
            const syncLabel = () => {
                const parts = parseIsoValue(input.value, hasTime);
                if (parts) {
                    textSpan.textContent = formatDisplay(parts, hasTime);
                    trigger.classList.remove('is-placeholder');
                } else {
                    textSpan.textContent = placeholder;
                    trigger.classList.add('is-placeholder');
                }
            };
            syncLabel();

            const openPicker = () => {
                if (activePicker && activePicker.input === input) {
                    closePopover(true);
                    return;
                }
                closePopover(true);
                const parsed = parseIsoValue(input.value, hasTime);
                const now = new Date();
                activePicker = {
                    input,
                    trigger,
                    hasTime,
                    includeSeconds,
                    openValue: input.value,
                    viewYear: parsed ? parsed.year : now.getFullYear(),
                    viewMonth: parsed ? parsed.month : now.getMonth(),
                    syncLabel
                };
                trigger.setAttribute('aria-expanded', 'true');
                trigger.classList.add('is-open');
                popover.hidden = false;
                renderPopover();
            };

            trigger.addEventListener('click', openPicker);
            input.addEventListener('change', syncLabel);

            if (input.id) {
                document.querySelectorAll(`label[for="${CSS.escape(input.id)}"]`).forEach((lbl) => {
                    lbl.addEventListener('click', (e) => {
                        e.preventDefault();
                        trigger.focus();
                        openPicker();
                    });
                });
            }
        });

        document.addEventListener('mousedown', (e) => {
            if (!activePicker) return;
            if (popover.contains(e.target) || activePicker.trigger.contains(e.target)) return;
            closePopover(true);
        });
        document.addEventListener('keydown', (e) => {
            if (e.key === 'Escape' && activePicker) {
                const trg = activePicker.trigger;
                closePopover(true);
                trg.focus();
            }
        });
        window.addEventListener('resize', () => {
            if (activePicker) positionPopover(activePicker.trigger);
        });
    })();

    // VehiclePickup batch reservation cancellation checkboxes + confirmation count.
    const batchBar = document.querySelector('[data-batch-cancel-bar]');
    if (batchBar) {
        const triggerBtn = batchBar.querySelector('[data-batch-trigger]');
        const countEl = batchBar.querySelector('[data-batch-count]');
        const dialogCountEl = document.querySelector('[data-batch-dialog-count]');
        const selectAll = document.querySelector('[data-batch-select-all]');
        const items = () => Array.from(document.querySelectorAll('[data-batch-item]'));

        const syncBatchSelection = () => {
            const all = items();
            const checked = all.filter((cb) => cb.checked);
            const n = checked.length;
            if (countEl) countEl.textContent = String(n);
            if (dialogCountEl) dialogCountEl.textContent = String(n);
            if (triggerBtn) triggerBtn.disabled = n === 0;
            if (selectAll) {
                selectAll.checked = all.length > 0 && n === all.length;
                selectAll.indeterminate = n > 0 && n < all.length;
            }
        };

        if (selectAll) {
            selectAll.addEventListener('change', () => {
                items().forEach((cb) => { cb.checked = selectAll.checked; });
                syncBatchSelection();
            });
        }
        document.addEventListener('change', (e) => {
            if (e.target && e.target.matches && e.target.matches('[data-batch-item]')) {
                syncBatchSelection();
            }
        });
        syncBatchSelection();
    }

    // Visual submitting indicator without breaking ASP.NET WebForms postback event targets.
    const appForm = document.querySelector('form.app-shell');
    if (appForm) {
        let submitting = false;
        appForm.addEventListener('submit', (event) => {
            if (submitting) {
                event.preventDefault();
                return;
            }
            submitting = true;
            appForm.classList.add('is-submitting');
            appForm.setAttribute('aria-busy', 'true');
            window.setTimeout(() => {
                submitting = false;
                appForm.classList.remove('is-submitting');
                appForm.removeAttribute('aria-busy');
            }, 8000);
        });
    }
})();
