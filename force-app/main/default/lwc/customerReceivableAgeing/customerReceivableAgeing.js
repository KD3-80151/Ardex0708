import { LightningElement, track } from 'lwc';
import getReceivableAgeing from '@salesforce/apex/OutstandingReceivableController.getReceivableAgeing';
import { downloadReportExcel, paletteColor, fmtLac } from 'c/excelExport';

// Ageing buckets in display order, each with a heatmap colour class.
const BUCKETS = [
    { key: 'd0_30', field: 'd0_30', label: '0–30 Days', cls: 'bkt-c0' },
    { key: 'd31_60', field: 'd31_60', label: '31–60 Days', cls: 'bkt-c1' },
    { key: 'd61_90', field: 'd61_90', label: '61–90 Days', cls: 'bkt-c2' },
    { key: 'd91_180', field: 'd91_180', label: '91–180 Days', cls: 'bkt-c3' },
    { key: 'd181_365', field: 'd181_365', label: '181–365 Days', cls: 'bkt-c4' },
    { key: 'd366_730', field: 'd366_730', label: '366–730 Days', cls: 'bkt-c5' },
    { key: 'dAbove730', field: 'dAbove730', label: 'Above 730 Days', cls: 'bkt-c6' }
];

const PAGE_SIZE_OPTIONS = [
    { label: '10', value: 10 },
    { label: '25', value: 25 },
    { label: '50', value: 50 },
    { label: '100', value: 100 }
];

export default class CustomerReceivableAgeing extends LightningElement {
    @track rows = [];
    @track summaryCards = [];
    @track grandRow = null;
    bucketHeaders = BUCKETS.map((b) => ({
        key: b.key,
        label: b.label,
        hint: 'Outstanding_Pending_Amount__c · by today − Inv_Date__c',
        cls: `pwm-bkt-head ${b.cls}`
    }));
    pageSizeOptions = PAGE_SIZE_OPTIONS;

    // filter / paging state
    codeInput = '';
    nameInput = '';
    appliedCode = '';
    appliedName = '';
    pageSize = 25;
    pageNumber = 1;
    goToValue = '';

    // response state
    totalCustomers = 0;
    totalPages = 0;
    isLoading = false;
    isExporting = false;
    errorMessage = '';

    connectedCallback() {
        this.loadData();
    }

    loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        getReceivableAgeing({
            customerCode: this.appliedCode,
            customerName: this.appliedName,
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
                this.summaryCards = [];
                this.grandRow = null;
                this.totalCustomers = 0;
                this.totalPages = 0;
                this.isLoading = false;
            });
    }

    applyResponse(res) {
        this.totalCustomers = res.totalCustomers || 0;
        this.totalPages = res.totalPages || 0;
        this.pageNumber = res.pageNumber || 1;

        const sm = res.summary || {};
        const overdue90 =
            num(sm.d91_180) + num(sm.d181_365) + num(sm.d366_730) + num(sm.dAbove730);
        const days31_90 = num(sm.d31_60) + num(sm.d61_90);
        this.summaryCards = [
            {
                key: 'out',
                label: 'Total Outstanding',
                value: `₹ ${fmtLac(sm.amount)}`,
                hint: 'Σ all unpaid invoices',
                icon: 'utility:currency',
                cls: 'ars-kpi ars-kpi-out'
            },
            {
                key: 'cust',
                label: 'Customers',
                value: `${sm.customerCount || 0}`,
                hint: 'With outstanding balance',
                icon: 'utility:groups',
                cls: 'ars-kpi ars-kpi-cust'
            },
            {
                key: 'cur',
                label: 'Current (0–30)',
                value: `₹ ${fmtLac(sm.d0_30)}`,
                hint: '0–30 days bucket',
                icon: 'utility:clock',
                cls: 'ars-kpi ars-kpi-cur'
            },
            {
                key: 'mid',
                label: '31–90 Days',
                value: `₹ ${fmtLac(days31_90)}`,
                hint: '31–90 days overdue',
                icon: 'utility:clock',
                cls: 'ars-kpi ars-kpi-mid'
            },
            {
                key: 'over',
                label: 'Overdue > 90 Days',
                value: `₹ ${fmtLac(overdue90)}`,
                hint: '91 + days overdue',
                icon: 'utility:warning',
                cls: 'ars-kpi ars-kpi-over'
            }
        ];

        // Grand Total row (column-wise totals across ALL customers) — Amount is
        // the row-wise grand total; each bucket column is its own grand total.
        const grandRowTotal = BUCKETS.reduce((s, b) => s + num(sm[b.field]), 0);
        this.grandRow = {
            amount: fmtLac(sm.amount),
            rowTotal: fmtLac(grandRowTotal),
            buckets: BUCKETS.map((b) => ({
                key: `grand-${b.key}`,
                value: fmtLacBlank(sm[b.field]),
                cls: `pwm-bkt ${b.cls} ars-grand-bkt${num(sm[b.field]) > 0 ? ' bkt-has' : ''}`
            }))
        };

        const offset = ((res.pageNumber || 1) - 1) * (res.pageSize || this.pageSize);
        this.rows = (res.rows || []).map((r, idx) => {
            const amt = r.amounts || {};
            const buckets = BUCKETS.map((b) => ({
                key: `${r.accountId}-${b.key}`,
                value: fmtLacBlank(amt[b.field]),
                cls: `pwm-bkt ${b.cls}${num(amt[b.field]) > 0 ? ' bkt-has' : ''}`
            }));
            const rowTotal = BUCKETS.reduce((s, b) => s + num(amt[b.field]), 0);
            return {
                key: r.accountId,
                serial: offset + idx + 1,
                divisions: r.divisions,
                region: r.region,
                soName: r.soName,
                customerCode: r.customerCode,
                customerName: r.customerName,
                sgCode: r.sgCode,
                sgName: r.sgName,
                amount: fmtLac(amt.amount),
                rowTotal: fmtLacBlank(rowTotal),
                buckets
            };
        });
    }

    // ---- events ----
    handleCodeInput(e) { this.codeInput = e.target.value; }
    handleNameInput(e) { this.nameInput = e.target.value; }

    handleSearch() {
        this.appliedCode = this.codeInput;
        this.appliedName = this.nameInput;
        this.pageNumber = 1;
        this.loadData();
    }

    handleClear() {
        this.codeInput = '';
        this.nameInput = '';
        this.appliedCode = '';
        this.appliedName = '';
        this.pageNumber = 1;
        this.loadData();
    }

    handleRefresh() { this.loadData(); }

    handlePageSizeChange(e) {
        this.pageSize = parseInt(e.detail.value, 10);
        this.pageNumber = 1;
        this.loadData();
    }

    goFirst() { if (this.pageNumber !== 1) { this.pageNumber = 1; this.loadData(); } }
    goPrev() { if (this.pageNumber > 1) { this.pageNumber -= 1; this.loadData(); } }
    goNext() { if (this.pageNumber < this.totalPages) { this.pageNumber += 1; this.loadData(); } }
    goLast() { if (this.pageNumber !== this.totalPages && this.totalPages > 0) { this.pageNumber = this.totalPages; this.loadData(); } }

    handlePageClick(e) {
        const p = parseInt(e.currentTarget.dataset.page, 10);
        if (p && p !== this.pageNumber) { this.pageNumber = p; this.loadData(); }
    }

    handleGoToInput(e) { this.goToValue = e.target.value; }
    handleGoToCommit() {
        let p = parseInt(this.goToValue, 10);
        if (!p || Number.isNaN(p)) { return; }
        if (p < 1) { p = 1; }
        if (p > this.totalPages) { p = this.totalPages; }
        this.goToValue = '';
        if (p !== this.pageNumber) { this.pageNumber = p; this.loadData(); }
    }

    // ---- Excel export (all pages under current filters) ----
    get disableExport() {
        return this.isExporting || this.isLoading || this.totalCustomers === 0;
    }
    get exportLabel() {
        return this.isExporting ? 'Exporting…' : 'Export';
    }

    async handleExport() {
        if (this.disableExport) { return; }
        this.isExporting = true;
        try {
            const PAGE = 200;
            let p = 1;
            let totalPages = 1;
            let all = [];
            do {
                const res = await getReceivableAgeing({
                    customerCode: this.appliedCode,
                    customerName: this.appliedName,
                    pageSize: PAGE,
                    pageNumber: p
                });
                if (p === 1) { totalPages = res.totalPages || 1; }
                all = all.concat(res.rows || []);
                p += 1;
            } while (p <= totalPages);

            // Two banded header groups mirroring the on-screen table.
            const groups = [
                {
                    label: 'Customer wise Receivable Amount',
                    color: paletteColor(0),
                    subHeaders: ['S.No.', 'Div', 'Region', 'Branch', 'Customer Code', 'Customer Name', 'Amount']
                },
                {
                    label: 'Ageing · Days Outstanding',
                    color: paletteColor(1),
                    subHeaders: [...BUCKETS.map((b) => b.label), 'Total']
                }
            ];

            const rows = all.map((r, idx) => {
                const amt = r.amounts || {};
                const bucketVals = BUCKETS.map((b) => money2(amt[b.field]));
                const rowTotal = BUCKETS.reduce((s, b) => s + num(amt[b.field]), 0);
                return {
                    fixed: [],
                    groups: [
                        [
                            idx + 1,
                            r.divisions || '',
                            r.region || '',
                            r.soName || '',
                            r.customerCode || '',
                            r.customerName || '',
                            money2(amt.amount)
                        ],
                        [...bucketVals, money2(rowTotal)]
                    ]
                };
            });

            downloadReportExcel({
                filename: 'Receivable_Ageing',
                fixedHeaders: [],
                groups,
                rows
            });
        } catch (e) {
            this.errorMessage = 'Export failed: ' + reduceError(e);
        } finally {
            this.isExporting = false;
        }
    }

    // ---- getters ----
    get hasRows() { return !this.isLoading && this.rows.length > 0; }
    get showEmpty() { return !this.isLoading && !this.errorMessage && this.rows.length === 0; }
    get disablePrev() { return this.isLoading || this.pageNumber <= 1; }
    get disableNext() { return this.isLoading || this.pageNumber >= this.totalPages; }
    get showPagination() { return this.totalCustomers > 0; }

    get pageInfo() {
        if (this.totalCustomers === 0) { return 'No customers'; }
        const from = (this.pageNumber - 1) * this.pageSize + 1;
        const to = Math.min(this.pageNumber * this.pageSize, this.totalCustomers);
        return `Showing ${from}–${to} of ${this.totalCustomers.toLocaleString('en-IN')} customers`;
    }

    get pageWindow() {
        const total = this.totalPages;
        const cur = this.pageNumber;
        if (total <= 0) { return []; }
        const pages = new Set([1, total, cur, cur - 1, cur + 1, cur - 2, cur + 2]);
        const sorted = [...pages].filter((p) => p >= 1 && p <= total).sort((a, b) => a - b);
        const out = [];
        let prev = 0;
        sorted.forEach((p) => {
            if (prev && p - prev > 1) { out.push({ key: `gap-${p}`, isGap: true }); }
            out.push({
                key: `p-${p}`,
                number: p,
                isGap: false,
                btnClass: p === cur ? 'pwm-page-btn pwm-page-current' : 'pwm-page-btn'
            });
            prev = p;
        });
        return out;
    }
}

// ---- utilities ----
function num(v) { return v === null || v === undefined || v === '' ? 0 : Number(v); }

// Numeric value rounded to 2 decimals for Excel cells.
function money2(v) { return Number(num(v).toFixed(2)); }

function fmtMoney(value) {
    if (value === null || value === undefined || value === '') { return '0.00'; }
    return Number(value).toLocaleString('en-IN', {
        minimumFractionDigits: 2,
        maximumFractionDigits: 2
    });
}

function fmtMoneyBlank(value) {
    if (value === null || value === undefined || value === '' || Number(value) === 0) { return ''; }
    return Number(value).toLocaleString('en-IN', {
        minimumFractionDigits: 2,
        maximumFractionDigits: 2
    });
}

// Abbreviated Lac/k display, but blank for zero/empty (preserves heatmap look).
function fmtLacBlank(value) {
    if (value === null || value === undefined || value === '' || Number(value) === 0) { return ''; }
    return fmtLac(value);
}

function reduceError(error) {
    if (Array.isArray(error && error.body)) { return error.body.map((e) => e.message).join(', '); }
    if (error && error.body && error.body.message) { return error.body.message; }
    if (error && error.message) { return error.message; }
    return 'Unexpected error loading the report.';
}