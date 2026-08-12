import { LightningElement, track } from 'lwc';
import getProductWiseMarginsGross from '@salesforce/apex/ProductWiseMarginController.getProductWiseMarginsGross';
import { fmtLac } from 'c/excelExport';

// Sub-columns rendered under every group, with a short "how it's derived" hint.
const SUBCOLS = [
    { key: 'netSales', label: 'Invoiced Value', unit: '₹ Lakhs', hint: 'Σ (Amount − Discount + SGST + CGST + IGST + Cess) ÷ 1L  ·  incl GST' },
    { key: 'aeiCogs', label: 'AEI COGS', unit: '₹ Lakhs', hint: 'Σ Invoice_Line_Item__c.AEI_COGS__c ÷ 1L' },
    { key: 'margin', label: 'Margin', unit: '%', hint: '(Invoiced − AEI COGS) ÷ Invoiced × 100' },
    { key: 'netWeight', label: 'Net Weight', unit: 'MT', hint: 'Σ Order Product · Total_Weight_in_Tons__c' }
];

const MONTH_OPTIONS = [
    { label: 'January', value: '1' }, { label: 'February', value: '2' }, { label: 'March', value: '3' },
    { label: 'April', value: '4' }, { label: 'May', value: '5' }, { label: 'June', value: '6' },
    { label: 'July', value: '7' }, { label: 'August', value: '8' }, { label: 'September', value: '9' },
    { label: 'October', value: '10' }, { label: 'November', value: '11' }, { label: 'December', value: '12' }
];

// Fixed left columns with derivation hints.
const FIXED_COLS = [
    { key: 'month', label: 'Month', hint: 'Invoice month' },
    { key: 'code', label: 'Material Code', hint: 'Product Code' },
    { key: 'desc', label: 'Material Description', hint: 'Product Name' },
    { key: 'mis', label: 'MIS Group', hint: 'Product · MIS Group' },
    { key: 'mtl', label: 'Mtl Type', hint: 'Product · Mtl Type' }
];

// Friendly names for known division codes (falls back to the raw code).
const DIVISION_NAMES = {
    '02': 'Core Retail'
};

const PAGE_SIZE_OPTIONS = [
    { label: '10', value: 10 },
    { label: '25', value: 25 },
    { label: '50', value: 50 },
    { label: '100', value: 100 }
];

export default class ProductWiseMarginsGross extends LightningElement {
    @track rows = [];
    @track divisionColumns = [];
    @track summaryCards = [];
    isExporting = false;
    subColumns = SUBCOLS;
    fixedColumns = FIXED_COLS;
    pageSizeOptions = PAGE_SIZE_OPTIONS;

    // group headers include the synthetic TOTAL group first
    totalSubHeaders = SUBCOLS.map((sc) => ({ key: `TOTAL-${sc.key}`, label: sc.label, unit: sc.unit, hint: sc.hint }));

    // filter / paging state
    selectedYear = String(new Date().getFullYear());
    selectedMonths = [String(new Date().getMonth() + 1)];   // multi-select month numbers
    monthOptions = MONTH_OPTIONS;
    yearOptions = buildYearOptions();
    productNameInput = '';
    appliedProductName = '';
    pageSize = 25;
    pageNumber = 1;
    goToValue = '';

    // response state
    totalProducts = 0;
    totalPages = 0;
    monthLabel = '';
    isLoading = false;
    errorMessage = '';

    _searchTimeout;

    connectedCallback() {
        this.loadData();
    }

    // -------------------------------------------------------------- data

    loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        getProductWiseMarginsGross({
            yearStr: this.selectedYear,
            months: this.selectedMonths,
            productName: this.appliedProductName,
            pageSize: this.pageSize,
            pageNumber: this.pageNumber
        })
            .then((res) => {
                this.applyResponse(res);
                this.isLoading = false;
            })
            .catch((error) => {
                this.errorMessage = reduceError(error);
                this.rows = [];
                this.divisionColumns = [];
                this.summaryCards = [];
                this.totalProducts = 0;
                this.totalPages = 0;
                this.isLoading = false;
            });
    }

    applyResponse(res) {
        this.totalProducts = res.totalProducts || 0;
        this.totalPages = res.totalPages || 0;
        this.monthLabel = res.monthLabel || '';
        this.pageNumber = res.pageNumber || 1;

        // KPI summary cards
        const sm = res.summary || {};
        this.summaryCards = [
            {
                key: 'net',
                label: 'Total Invoiced Value',
                value: `₹ ${fmtLac((sm.netSalesLakhs || 0) * 100000)}`,
                icon: 'utility:moneybag',
                cls: 'pwm-kpi pwm-kpi-net'
            },
            {
                key: 'cogs',
                label: 'Total AEI COGS',
                value: `₹ ${fmtLac((sm.aeiCogsLakhs || 0) * 100000)}`,
                icon: 'utility:pricebook_entries',
                cls: 'pwm-kpi pwm-kpi-cogs'
            },
            {
                key: 'margin',
                label: 'Overall Margin',
                value: fmtPercent(sm.marginPercent) || '0.00%',
                icon: 'utility:trending',
                cls: `pwm-kpi ${Number(sm.marginPercent) < 0 ? 'pwm-kpi-neg' : 'pwm-kpi-margin'}`
            },
            {
                key: 'prods',
                label: 'Products with Sales',
                value: `${sm.productsWithSales || 0}`,
                icon: 'utility:product_item',
                cls: 'pwm-kpi pwm-kpi-prod'
            }
        ];

        const codes = res.divisionCodes || [];
        this.divisionColumns = codes.map((code, idx) => {
            const palette = idx % 6;
            return {
                code,
                label: DIVISION_NAMES[code] ? `${code} · ${DIVISION_NAMES[code]}` : `Division ${code}`,
                groupClass: `pwm-div-group pwm-div-c${palette}`,
                subClass: `pwm-th-sub pwm-subhead-c${palette}`,
                subHeaders: SUBCOLS.map((sc) => ({
                    key: `${code}-${sc.key}`,
                    label: sc.label,
                    unit: sc.unit,
                    hint: sc.hint
                }))
            };
        });

        const offset = ((res.pageNumber || 1) - 1) * (res.pageSize || this.pageSize);
        this.rows = (res.rows || []).map((row, idx) => {
            const cellsByDiv = row.cells || {};
            const flatCells = [];

            // TOTAL group first
            const t = row.total;
            flatCells.push(...buildCellGroup(row.productId, 'TOTAL', t, true));

            // then each division
            codes.forEach((code) => {
                flatCells.push(...buildCellGroup(row.productId, code, cellsByDiv[code], false));
            });

            return {
                key: row.productId,
                serial: offset + idx + 1,
                monthLabel: row.monthLabel,
                materialCode: row.materialCode,
                materialDescription: row.materialDescription,
                productCategory: row.productCategory,
                productCode: row.productCode,
                hasData: !!t,
                flatCells,
                total: t,
                cells: cellsByDiv
            };
        });
    }

    // ------------------------------------------------------- export

    get disableExport() {
        return this.isLoading || this.isExporting || !this.rows || this.rows.length === 0;
    }

    get exportLabel() {
        return this.isExporting ? 'Exporting…' : 'Export';
    }

    // Export ALL rows matching the current filter (every page) to an Excel-openable CSV,
    // with a grouped two-row header that mirrors the on-screen layout.
    async handleExport() {
        if (this.disableExport) {
            return;
        }
        this.isExporting = true;
        try {
            const PAGE = 200;
            let pageNumber = 1;
            let allRows = [];
            let codes = [];
            let totalPages = 1;
            do {
                // eslint-disable-next-line no-await-in-loop
                const res = await getProductWiseMarginsGross({
                    yearStr: this.selectedYear,
                    months: this.selectedMonths,
                    productName: this.appliedProductName,
                    pageSize: PAGE,
                    pageNumber
                });
                if (pageNumber === 1) {
                    codes = res.divisionCodes || [];
                    totalPages = res.totalPages || 1;
                }
                allRows = allRows.concat(res.rows || []);
                pageNumber += 1;
            } while (pageNumber <= totalPages);

            const SUB = ['Invoiced Value (Lakhs)', 'AEI COGS (Lakhs)', 'Margin %', 'Net Weight (MT)'];
            const FIXED = ['S.No', 'Month', 'Material Code', 'Material Description', 'Product Category', 'Product Code'];
            const DIV_COLORS = ['#2f9e44', '#7048e8', '#e8590c', '#1098ad', '#c2255c', '#4c6ef5'];
            const TOTAL_COLOR = '#c8951e';
            const tint = '#f4f0ff';

            const esc = (v) => {
                if (v === null || v === undefined) {
                    return '';
                }
                return String(v).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
            };
            const num = (v) => (v === null || v === undefined || v === '' ? '' : Number(v).toFixed(2));
            const cellVals = (c) => [num(c && c.netSalesLakhs), num(c && c.aeiCogsLakhs), num(c && c.marginPercent), num(c && c.netWeightMT)];

            // group colours: TOTAL first, then one per division code
            const groupMeta = [{ label: 'TOTAL', color: TOTAL_COLOR }].concat(
                codes.map((c, i) => ({ label: `Division ${c}`, color: DIV_COLORS[i % DIV_COLORS.length] }))
            );

            // --- header row 1: merged group bands (colspan=4), coloured
            let h1 = `<tr><th colspan="${FIXED.length}" style="background:#3b3f6b;color:#fff"></th>`;
            groupMeta.forEach((g) => {
                h1 += `<th colspan="4" style="background:${g.color};color:#fff;font-weight:bold;text-align:center">${esc(g.label)}</th>`;
            });
            h1 += '</tr>';

            // --- header row 2: fixed labels + 4 sub-columns per group (tinted with group colour)
            let h2 = '<tr>';
            FIXED.forEach((f) => { h2 += `<th style="background:#eef0f6;font-weight:bold">${esc(f)}</th>`; });
            groupMeta.forEach((g) => {
                SUB.forEach((s) => { h2 += `<th style="background:${tint};font-weight:bold;color:${g.color}">${esc(s)}</th>`; });
            });
            h2 += '</tr>';

            // --- data rows
            let body = '';
            allRows.forEach((r, idx) => {
                let row = '<tr>';
                [idx + 1, r.monthLabel, r.materialCode, r.materialDescription, r.productCategory, r.productCode]
                    .forEach((v) => { row += `<td>${esc(v)}</td>`; });
                cellVals(r.total).forEach((v) => { row += `<td style="text-align:right">${esc(v)}</td>`; });
                codes.forEach((c) => cellVals(r.cells && r.cells[c]).forEach((v) => { row += `<td style="text-align:right">${esc(v)}</td>`; }));
                row += '</tr>';
                body += row;
            });

            const html =
                '<html xmlns:x="urn:schemas-microsoft-com:office:excel"><head><meta charset="utf-8">' +
                '<style>table{border-collapse:collapse}th,td{border:1px solid #c9c9c9;padding:3px 6px;font-family:Calibri,Arial;font-size:11px}</style>' +
                '</head><body>' +
                `<table>${h1}${h2}${body}</table></body></html>`;

            const filename = `Product_Wise_Margins_Net_Invoice_Value_${(this.monthLabel || 'export').replace(/[ ,]+/g, '_')}`;
            const a = document.createElement('a');
            a.href = `data:application/vnd.ms-excel;charset=utf-8,${encodeURIComponent(html)}`;
            a.download = filename;
            a.target = '_self';
            document.body.appendChild(a);
            a.click();
            document.body.removeChild(a);
        } catch (e) {
            this.errorMessage = 'Export failed: ' + (e && e.body && e.body.message ? e.body.message : e.message);
        } finally {
            this.isExporting = false;
        }
    }

    // ------------------------------------------------------- event handlers

    handleYearChange(event) {
        this.selectedYear = event.detail.value;
        this.pageNumber = 1;
        this.loadData();
    }

    // ---- multi-select month dropdown ----
    monthsOpen = false;

    toggleMonths() {
        this.monthsOpen = !this.monthsOpen;
    }

    handleMonthToggle(event) {
        const value = event.target.dataset.value;
        const set = new Set(this.selectedMonths);
        if (event.target.checked) { set.add(value); } else { set.delete(value); }
        this.selectedMonths = Array.from(set);
        this.pageNumber = 1;
        this.loadData();
    }

    get monthCheckboxes() {
        return MONTH_OPTIONS.map((o) => ({ ...o, checked: this.selectedMonths.includes(o.value) }));
    }

    get monthsButtonLabel() {
        if (!this.selectedMonths || !this.selectedMonths.length) { return 'Select months'; }
        const names = MONTH_OPTIONS.filter((o) => this.selectedMonths.includes(o.value)).map((o) => o.label);
        return names.length <= 2 ? names.join(', ') : `${names.length} months selected`;
    }

    handleProductInput(event) {
        this.productNameInput = event.target.value;
        window.clearTimeout(this._searchTimeout);
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        this._searchTimeout = setTimeout(() => {
            this.appliedProductName = this.productNameInput;
            this.pageNumber = 1;
            this.loadData();
        }, 450);
    }

    handleSearch() {
        window.clearTimeout(this._searchTimeout);
        this.appliedProductName = this.productNameInput;
        this.pageNumber = 1;
        this.loadData();
    }

    handleClear() {
        window.clearTimeout(this._searchTimeout);
        // reset ALL filters back to the default view
        this.selectedYear = String(new Date().getFullYear());
        this.selectedMonths = [String(new Date().getMonth() + 1)];
        this.monthsOpen = false;
        this.productNameInput = '';
        this.appliedProductName = '';
        this.pageNumber = 1;
        this.loadData();
    }

    handleRefresh() {
        this.loadData();
    }

    handlePageSizeChange(event) {
        this.pageSize = parseInt(event.detail.value, 10);
        this.pageNumber = 1;
        this.loadData();
    }

    goFirst() {
        if (this.pageNumber !== 1) {
            this.pageNumber = 1;
            this.loadData();
        }
    }

    goPrev() {
        if (this.pageNumber > 1) {
            this.pageNumber -= 1;
            this.loadData();
        }
    }

    goNext() {
        if (this.pageNumber < this.totalPages) {
            this.pageNumber += 1;
            this.loadData();
        }
    }

    goLast() {
        if (this.pageNumber !== this.totalPages && this.totalPages > 0) {
            this.pageNumber = this.totalPages;
            this.loadData();
        }
    }

    handlePageClick(event) {
        const p = parseInt(event.currentTarget.dataset.page, 10);
        if (p && p !== this.pageNumber) {
            this.pageNumber = p;
            this.loadData();
        }
    }

    handleGoToInput(event) {
        this.goToValue = event.target.value;
    }

    handleGoToCommit() {
        let p = parseInt(this.goToValue, 10);
        if (!p || Number.isNaN(p)) {
            return;
        }
        if (p < 1) {
            p = 1;
        }
        if (p > this.totalPages) {
            p = this.totalPages;
        }
        this.goToValue = '';
        if (p !== this.pageNumber) {
            this.pageNumber = p;
            this.loadData();
        }
    }

    // ---------------------------------------------------------- getters

    get headerTitle() {
        return this.monthLabel
            ? `Product wise Invoiced Value · ${this.monthLabel}`
            : 'Product wise Invoiced Value';
    }

    get hasRows() {
        return !this.isLoading && this.rows.length > 0;
    }

    get showEmpty() {
        return !this.isLoading && !this.errorMessage && this.rows.length === 0;
    }

    get disablePrev() {
        return this.isLoading || this.pageNumber <= 1;
    }

    get disableNext() {
        return this.isLoading || this.pageNumber >= this.totalPages;
    }

    get pageInfo() {
        if (this.totalProducts === 0) {
            return 'No products';
        }
        const from = (this.pageNumber - 1) * this.pageSize + 1;
        const to = Math.min(this.pageNumber * this.pageSize, this.totalProducts);
        return `Showing ${from}–${to} of ${this.totalProducts.toLocaleString('en-IN')} products`;
    }

    // Numbered pagination with ellipses (1 … 4 5 [6] 7 8 … 40)
    get pageWindow() {
        const total = this.totalPages;
        const cur = this.pageNumber;
        if (total <= 0) {
            return [];
        }
        const pages = new Set([1, total, cur, cur - 1, cur + 1, cur - 2, cur + 2]);
        const sorted = [...pages].filter((p) => p >= 1 && p <= total).sort((a, b) => a - b);
        const out = [];
        let prev = 0;
        sorted.forEach((p) => {
            if (prev && p - prev > 1) {
                out.push({ key: `gap-${p}`, isGap: true });
            }
            out.push({
                key: `p-${p}`,
                number: p,
                isGap: false,
                isCurrent: p === cur,
                btnClass: p === cur ? 'pwm-page-btn pwm-page-current' : 'pwm-page-btn'
            });
            prev = p;
        });
        return out;
    }

    get showPagination() {
        return this.totalProducts > 0;
    }
}

// -------------------------------------------------------------- utilities

function buildCellGroup(productId, code, cell, isTotal) {
    const netCls = isTotal ? 'pwm-num pwm-total-cell' : 'pwm-num';
    const marginVal = cell ? cell.marginPercent : null;
    return [
        {
            key: `${productId}-${code}-net`,
            label: `${code} Invoiced Value`,
            value: cell ? fmtLac(cell.netSalesLakhs * 100000) : '',
            cellClass: cell ? `${netCls} pwm-has-val` : netCls
        },
        {
            key: `${productId}-${code}-cogs`,
            label: `${code} AEI COGS`,
            value: cell ? fmtLac(cell.aeiCogsLakhs * 100000) : '',
            cellClass: cell ? `${netCls} pwm-has-val` : netCls
        },
        {
            key: `${productId}-${code}-margin`,
            label: `${code} Margin`,
            value: fmtPercent(marginVal),
            cellClass: isTotal ? 'pwm-margin-cell pwm-total-cell' : 'pwm-margin-cell',
            pillClass: marginPill(marginVal),
            isPill: cell !== null && cell !== undefined
        },
        {
            key: `${productId}-${code}-weight`,
            label: `${code} Net Weight`,
            value: fmtNumber(cell ? cell.netWeightMT : null),
            cellClass: isTotal ? 'pwm-num pwm-total-cell' : 'pwm-num'
        }
    ];
}

function buildYearOptions() {
    const y = new Date().getFullYear();
    const opts = [];
    for (let i = y + 1; i >= y - 3; i -= 1) { opts.push({ label: String(i), value: String(i) }); }
    return opts;
}

function fmtNumber(value) {
    if (value === null || value === undefined || value === '') {
        return '';
    }
    return Number(value).toLocaleString('en-IN', {
        minimumFractionDigits: 2,
        maximumFractionDigits: 2
    });
}

function fmtPercent(value) {
    if (value === null || value === undefined || value === '') {
        return '';
    }
    return `${Number(value).toFixed(2)}%`;
}

function marginPill(value) {
    if (value === null || value === undefined || value === '') {
        return 'pwm-pill';
    }
    const n = Number(value);
    if (n < 0) {
        return 'pwm-pill pwm-pill-neg';
    }
    if (n < 15) {
        return 'pwm-pill pwm-pill-low';
    }
    return 'pwm-pill pwm-pill-pos';
}

function reduceError(error) {
    if (Array.isArray(error && error.body)) {
        return error.body.map((e) => e.message).join(', ');
    }
    if (error && error.body && error.body.message) {
        return error.body.message;
    }
    if (error && error.message) {
        return error.message;
    }
    return 'Unexpected error loading the report.';
}