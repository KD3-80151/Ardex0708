import { LightningElement, track } from 'lwc';
import getSalesVsTarget from '@salesforce/apex/SalespersonSalesTargetController.getSalesVsTarget';
import { downloadReportExcel, paletteColor, fmtLac } from 'c/excelExport';

const DIV_SUBCOLS = [
    // Target column removed from division-wise rows per requirement — uncomment to restore
    // { key: 'target', label: 'Target', hint: 'Σ Monthly_Target__c.Target_Amount__c' },
    { key: 'orderValue', label: 'Sales Value', hint: 'Σ Sales Indent Amount With Discount & Tax' },
    { key: 'netSales', label: 'Invoiced Value', hint: 'Σ ILI (Amount − Discount) · net of GST' }
];
const TOTAL_SUBCOLS = [
    { key: 'target', label: 'Target', hint: 'Σ Monthly_Target__c.Target_Amount__c' },
    { key: 'orderValue', label: 'Sales Value', hint: 'Σ Sales Indent Amount With Discount & Tax' },
    { key: 'netSales', label: 'Invoiced Value', hint: 'Σ ILI (Amount − Discount) · net of GST' }
    // Achv % column removed per requirement — uncomment to restore
    // ,{ key: 'achv', label: 'Achv %', hint: 'Net ÷ Target × 100' }
];
const PAGE_SIZE_OPTIONS = [
    { label: '10', value: 10 }, { label: '25', value: 25 },
    { label: '50', value: 50 }, { label: '100', value: 100 }
];

export default class SalespersonSalesTarget extends LightningElement {
    @track rows = [];
    @track divisionColumns = [];
    @track summaryCards = [];
    @track fyOptions = [];
    @track monthOptions = [];
    totalSubHeaders = TOTAL_SUBCOLS;
    pageSizeOptions = PAGE_SIZE_OPTIONS;

    selectedFiscalYearId = '';
    selectedMonth = '';
    fyName = '';
    salespersonInput = '';
    appliedSalesperson = '';
    pageSize = 25;
    pageNumber = 1;
    goToValue = '';

    totalSalespersons = 0;
    totalPages = 0;
    isLoading = false;
    isExporting = false;
    errorMessage = '';
    _initialised = false;

    connectedCallback() {
        this.loadData();
    }

    loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        getSalesVsTarget({
            fiscalYearId: this.selectedFiscalYearId,
            monthName: this.selectedMonth,
            salespersonName: this.appliedSalesperson,
            pageSize: this.pageSize,
            pageNumber: this.pageNumber
        })
            .then((res) => { this.applyResponse(res); this.isLoading = false; })
            .catch((error) => {
                this.errorMessage = reduceError(error);
                this.rows = []; this.divisionColumns = []; this.summaryCards = [];
                this.totalSalespersons = 0; this.totalPages = 0; this.isLoading = false;
            });
    }

    applyResponse(res) {
        this.totalSalespersons = res.totalSalespersons || 0;
        this.totalPages = res.totalPages || 0;
        this.pageNumber = res.pageNumber || 1;
        this.selectedFiscalYearId = res.selectedFiscalYearId || '';
        this.selectedMonth = res.selectedMonth || '';
        this.fyName = res.selectedFiscalYearName || '';
        this.fyOptions = (res.fiscalYears || []).map((o) => ({ label: o.label, value: o.value }));
        this.monthOptions = (res.months || []).map((o) => ({ label: o.label, value: o.value }));

        const sm = res.summary || {};
        this.summaryCards = [
            { key: 't', label: 'Total Target', value: `₹ ${fmtLac(sm.totalTargetLakhs * 100000)}`, hint: 'Σ Monthly_Target__c.Target_Amount__c ÷ 1L', icon: 'utility:target', cls: 'sst-kpi sst-kpi-t' },
            { key: 'o', label: 'Total Sales Value', value: `₹ ${fmtLac(sm.totalOrderValue)}`, hint: 'Σ Sales Indent Amount With Discount & Tax', icon: 'utility:cart', cls: 'sst-kpi sst-kpi-o' },
            { key: 'n', label: 'Total Invoiced Value', value: `₹ ${fmtLac(sm.totalNetSales)}`, hint: 'Σ ILI (Amount − Discount) · net of GST', icon: 'utility:moneybag', cls: 'sst-kpi sst-kpi-n' },
            { key: 'a', label: 'Achievement', value: fmtPct(sm.achievementPercent), hint: 'Invoiced ÷ Target × 100', icon: 'utility:trending', cls: `sst-kpi ${num(sm.achievementPercent) >= 100 ? 'sst-kpi-good' : 'sst-kpi-a'}` }
        ];

        const codes = res.divisionCodes || [];
        this.divisionColumns = codes.map((code, idx) => {
            const p = idx % 6;
            return {
                code,
                label: `Division ${code}`,
                groupClass: `sst-div-group sst-div-c${p}`,
                subClass: `sst-th-sub sst-sub-c${p}`,
                subHeaders: DIV_SUBCOLS.map((sc) => ({ key: `${code}-${sc.key}`, label: sc.label, hint: sc.hint }))
            };
        });

        const offset = ((res.pageNumber || 1) - 1) * (res.pageSize || this.pageSize);
        this.rows = (res.rows || []).map((r, idx) => {
            const cells = r.cells || {};
            const flat = [];
            // TOTAL group first
            flat.push(...totalGroup(r.userId, r.total));
            codes.forEach((code) => { flat.push(...divGroup(r.userId, code, cells[code])); });
            return {
                key: r.userId,
                serial: offset + idx + 1,
                salesName: r.salesName,
                region: r.region,
                assignedBranches: r.assignedBranches,
                targetLakhs: fmtLac(r.targetLakhs * 100000),
                flatCells: flat
            };
        });
    }

    // ---- events ----
    handleFyChange(e) { this.selectedFiscalYearId = e.detail.value; this.pageNumber = 1; this.loadData(); }
    handleMonthChange(e) { this.selectedMonth = e.detail.value; this.pageNumber = 1; this.loadData(); }
    handleSpInput(e) { this.salespersonInput = e.target.value; }
    handleSearch() { this.appliedSalesperson = this.salespersonInput; this.pageNumber = 1; this.loadData(); }
    handleClear() { this.salespersonInput = ''; this.appliedSalesperson = ''; this.pageNumber = 1; this.loadData(); }
    handleRefresh() { this.loadData(); }
    handlePageSizeChange(e) { this.pageSize = parseInt(e.detail.value, 10); this.pageNumber = 1; this.loadData(); }
    goFirst() { if (this.pageNumber !== 1) { this.pageNumber = 1; this.loadData(); } }
    goPrev() { if (this.pageNumber > 1) { this.pageNumber -= 1; this.loadData(); } }
    goNext() { if (this.pageNumber < this.totalPages) { this.pageNumber += 1; this.loadData(); } }
    goLast() { if (this.pageNumber !== this.totalPages && this.totalPages > 0) { this.pageNumber = this.totalPages; this.loadData(); } }
    handlePageClick(e) { const p = parseInt(e.currentTarget.dataset.page, 10); if (p && p !== this.pageNumber) { this.pageNumber = p; this.loadData(); } }
    handleGoToInput(e) { this.goToValue = e.target.value; }
    handleGoToCommit() {
        let p = parseInt(this.goToValue, 10);
        if (!p || Number.isNaN(p)) { return; }
        if (p < 1) { p = 1; }
        if (p > this.totalPages) { p = this.totalPages; }
        this.goToValue = '';
        if (p !== this.pageNumber) { this.pageNumber = p; this.loadData(); }
    }

    // ---- export ----
    async handleExport() {
        if (this.isExporting) { return; }
        this.isExporting = true;
        this.errorMessage = '';
        try {
            const EXPORT_PAGE_SIZE = 200;
            // First page tells us how many pages exist for this page size + the division set.
            const first = await getSalesVsTarget({
                fiscalYearId: this.selectedFiscalYearId,
                monthName: this.selectedMonth,
                salespersonName: this.appliedSalesperson,
                pageSize: EXPORT_PAGE_SIZE,
                pageNumber: 1
            });
            const codes = first.divisionCodes || [];
            const allRows = [...(first.rows || [])];
            const totalPages = first.totalPages || 1;
            for (let p = 2; p <= totalPages; p++) {
                // eslint-disable-next-line no-await-in-loop
                const res = await getSalesVsTarget({
                    fiscalYearId: this.selectedFiscalYearId,
                    monthName: this.selectedMonth,
                    salespersonName: this.appliedSalesperson,
                    pageSize: EXPORT_PAGE_SIZE,
                    pageNumber: p
                });
                allRows.push(...(res.rows || []));
            }

            const fixedHeaders = ['S.No.', 'SalesPerson Name', 'Region', 'Assigned Branches', 'Sales Target'];
            const groups = [
                { label: 'TOTAL', color: '#c8951e', subHeaders: TOTAL_SUBCOLS.map((s) => s.label) },
                ...codes.map((code, i) => ({
                    label: `Division ${code}`,
                    color: paletteColor(i),
                    subHeaders: DIV_SUBCOLS.map((s) => s.label)
                }))
            ];
            const rows = allRows.map((r, idx) => {
                const cells = r.cells || {};
                return {
                    fixed: [idx + 1, r.salesName, r.region, r.assignedBranches || '', n2(r.targetLakhs)],
                    groups: [
                        totalVals(r.total),
                        ...codes.map((code) => divVals(cells[code]))
                    ]
                };
            });

            downloadReportExcel({
                filename: `Salesperson_vs_Target_${this.selectedMonth || ''}`,
                fixedHeaders,
                groups,
                rows
            });
        } catch (error) {
            this.errorMessage = reduceError(error);
        } finally {
            this.isExporting = false;
        }
    }

    // ---- getters ----
    get disableExport() { return this.isLoading || this.isExporting || this.rows.length === 0; }
    get exportLabel() { return this.isExporting ? 'Exporting…' : 'Export'; }
    get headerTitle() { return this.fyName ? `Sales vs Target · ${this.selectedMonth} · ${this.fyName}` : 'Sales vs Target'; }
    get hasRows() { return !this.isLoading && this.rows.length > 0; }
    get showEmpty() { return !this.isLoading && !this.errorMessage && this.rows.length === 0; }
    get disablePrev() { return this.isLoading || this.pageNumber <= 1; }
    get disableNext() { return this.isLoading || this.pageNumber >= this.totalPages; }
    get showPagination() { return this.totalSalespersons > 0; }
    // colspans are derived from the sub-column arrays so commenting/uncommenting a
    // sub-column (Target / Achv %) automatically keeps the group headers aligned.
    get totalGroupColspan() { return TOTAL_SUBCOLS.length; }
    get divGroupColspan() { return DIV_SUBCOLS.length; }
    get pageInfo() {
        if (this.totalSalespersons === 0) { return 'No salespersons'; }
        const from = (this.pageNumber - 1) * this.pageSize + 1;
        const to = Math.min(this.pageNumber * this.pageSize, this.totalSalespersons);
        return `Showing ${from}–${to} of ${this.totalSalespersons.toLocaleString('en-IN')} salespersons`;
    }
    get pageWindow() {
        const total = this.totalPages, cur = this.pageNumber;
        if (total <= 0) { return []; }
        const pages = new Set([1, total, cur, cur - 1, cur + 1, cur - 2, cur + 2]);
        const sorted = [...pages].filter((p) => p >= 1 && p <= total).sort((a, b) => a - b);
        const out = []; let prev = 0;
        sorted.forEach((p) => {
            if (prev && p - prev > 1) { out.push({ key: `gap-${p}`, isGap: true }); }
            out.push({ key: `p-${p}`, number: p, isGap: false, btnClass: p === cur ? 'pwm-page-btn pwm-page-current' : 'pwm-page-btn' });
            prev = p;
        });
        return out;
    }
}

// ---- helpers ----
function totalGroup(uid, cell) {
    const c = cell || {};
    return [
        { key: `${uid}-T-target`, value: fmtLac(c.target), cellClass: 'sst-num sst-total-cell' },
        { key: `${uid}-T-ov`, value: fmtLac(c.orderValue), cellClass: 'sst-num sst-total-cell' },
        { key: `${uid}-T-ns`, value: fmtLac(c.netSales), cellClass: 'sst-num sst-total-cell' }
        // Achv % cell removed per requirement — uncomment to restore (also uncomment its header in TOTAL_SUBCOLS)
        // ,{ key: `${uid}-T-achv`, value: fmtPct(c.achievementPercent), cellClass: 'sst-total-cell sst-achv', isPill: c.achievementPercent !== null && c.achievementPercent !== undefined, pillClass: achvPill(c.achievementPercent) }
    ];
}
function divGroup(uid, code, cell) {
    const has = cell !== null && cell !== undefined;
    return [
        // Target cell removed from division-wise rows per requirement — uncomment to restore (also uncomment its header in DIV_SUBCOLS)
        // { key: `${uid}-${code}-target`, value: has ? fmt(cell.target) : '', cellClass: 'sst-num' },
        { key: `${uid}-${code}-ov`, value: has ? fmtLac(cell.orderValue) : '', cellClass: 'sst-num' },
        { key: `${uid}-${code}-ns`, value: has ? fmtLac(cell.netSales) : '', cellClass: 'sst-num' }
    ];
}
function num(v) { return v === null || v === undefined || v === '' ? 0 : Number(v); }
// 2-decimal numeric value for Excel export (blank stays blank for absent division cells)
function n2(v) { return v === null || v === undefined || v === '' ? 0 : Math.round(Number(v) * 100) / 100; }
function totalVals(cell) {
    const c = cell || {};
    return [n2(c.target), n2(c.orderValue), n2(c.netSales)];
}
function divVals(cell) {
    if (cell === null || cell === undefined) { return ['', '']; }
    return [n2(cell.orderValue), n2(cell.netSales)];
}
function fmtPct(v) {
    if (v === null || v === undefined || v === '') { return '—'; }
    return `${Number(v).toFixed(2)}%`;
}
function achvPill(v) {
    if (v === null || v === undefined || v === '') { return 'sst-pill'; }
    const n = Number(v);
    if (n >= 100) { return 'sst-pill sst-pill-good'; }
    if (n >= 70) { return 'sst-pill sst-pill-mid'; }
    return 'sst-pill sst-pill-low';
}
function reduceError(error) {
    if (Array.isArray(error && error.body)) { return error.body.map((e) => e.message).join(', '); }
    if (error && error.body && error.body.message) { return error.body.message; }
    if (error && error.message) { return error.message; }
    return 'Unexpected error loading the report.';
}