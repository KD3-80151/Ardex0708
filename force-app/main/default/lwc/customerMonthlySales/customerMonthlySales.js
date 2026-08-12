import { LightningElement, track } from 'lwc';
import getMonthlySales from '@salesforce/apex/CustomerMonthlySalesController.getMonthlySales';
import getSalespersonOptions from '@salesforce/apex/CustomerMonthlySalesController.getSalespersonOptions';
import { downloadReportExcel, paletteColor, fmtLac } from 'c/excelExport';

const PAGE_SIZE_OPTIONS = [
    { label: '10', value: 10 }, { label: '25', value: 25 },
    { label: '50', value: 50 }, { label: '100', value: 100 }
];

export default class CustomerMonthlySales extends LightningElement {
    @track rows = [];
    @track monthColumns = [];
    @track summaryCards = [];
    @track yearOptions = [];
    pageSizeOptions = PAGE_SIZE_OPTIONS;

    selectedReportYear = '';
    selectedBaselineYear = '';
    codeInput = '';
    nameInput = '';
    appliedCode = '';
    appliedName = '';
    pageSize = 25;
    pageNumber = 1;
    goToValue = '';

    // SG Name (salesperson) searchable dropdown
    @track spOptions = [];
    @track spOpen = false;
    spQuery = '';
    selectedSalesperson = '';
    appliedSalesperson = '';

    totalCustomers = 0;
    totalPages = 0;
    isLoading = false;
    isExporting = false;
    errorMessage = '';

    connectedCallback() {
        this._outside = this.handleOutsideClick.bind(this);
        window.addEventListener('click', this._outside);
        getSalespersonOptions()
            .then((names) => { this.spOptions = (names || []).map((v) => ({ label: v, value: v })); })
            .catch(() => { /* dropdown just stays empty */ });
        this.loadData();
    }

    disconnectedCallback() { window.removeEventListener('click', this._outside); }

    loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        getMonthlySales({ reportYearStr: this.selectedReportYear, baselineYearStr: this.selectedBaselineYear,
            customerCode: this.appliedCode, customerName: this.appliedName,
            salesperson: this.appliedSalesperson,
            pageSize: this.pageSize, pageNumber: this.pageNumber })
            .then((res) => { this.applyResponse(res); this.isLoading = false; })
            .catch((error) => {
                this.errorMessage = reduceError(error);
                this.rows = []; this.monthColumns = []; this.summaryCards = [];
                this.totalCustomers = 0; this.totalPages = 0; this.isLoading = false;
            });
    }

    applyResponse(res) {
        this.totalCustomers = res.totalCustomers || 0;
        this.totalPages = res.totalPages || 0;
        this.pageNumber = res.pageNumber || 1;
        this.selectedReportYear = res.selectedReportYear || '';
        this.selectedBaselineYear = res.selectedBaselineYear || '';
        this.yearOptions = (res.years || []).map((o) => ({ label: o.label, value: o.value }));
        this.monthColumns = (res.monthLabels || []).map((lbl, i) => ({ key: `m-${i}`, label: lbl }));

        this.summaryCards = [
            { key: 't', label: 'Total Invoiced Value', value: `₹ ${fmtLac(res.grandTotal)}`, hint: `Report year ${res.selectedReportYear || ''}`, icon: 'utility:currency', cls: 'cms-kpi cms-kpi-t' },
            { key: 'c', label: 'Customers', value: `${res.totalCustomers || 0}`, hint: 'With sales', icon: 'utility:groups', cls: 'cms-kpi cms-kpi-c' },
            { key: 'y', label: 'Report / Base', value: `${res.selectedReportYear || ''} vs ${res.selectedBaselineYear || ''}`, hint: 'Growth comparison', icon: 'utility:trending', cls: 'cms-kpi cms-kpi-y' }
        ];

        const offset = ((res.pageNumber || 1) - 1) * (res.pageSize || this.pageSize);
        this.rows = (res.rows || []).map((r, idx) => {
            const monthCells = (r.months || []).map((v, i) => ({
                key: `${idx}-m${i}`, value: fmtLac(v), cls: `cms-num${Number(v) > 0 ? ' cms-has' : ''}`
            }));
            return {
                key: `${idx}-${r.sapCode || r.tradeDescription || ''}`,
                serial: offset + idx + 1,
                divisions: r.divisions, sapCode: r.sapCode, tradeDescription: r.tradeDescription,
                salesGroup: r.salesGroup, salesGroupName: r.salesGroupName,
                branch: r.branch, region: r.region,
                baseAvg: fmtLac(r.baseAvg), monthCells,
                total: fmtLac(r.total), avg12m: fmtLac(r.avg12m),
                growth: fmtPct(r.growthPct), growthClass: growthClass(r.growthPct),
                isGrowthPill: r.growthPct !== null && r.growthPct !== undefined
            };
        });
    }

    handleReportYearChange(e) { this.selectedReportYear = e.detail.value; this.pageNumber = 1; this.loadData(); }
    handleBaselineYearChange(e) { this.selectedBaselineYear = e.detail.value; this.pageNumber = 1; this.loadData(); }
    handleCodeInput(e) { this.codeInput = e.target.value; }
    handleNameInput(e) { this.nameInput = e.target.value; }
    handleSearch() {
        this.appliedCode = this.codeInput; this.appliedName = this.nameInput;
        this.appliedSalesperson = this.selectedSalesperson;
        this.pageNumber = 1; this.loadData();
    }
    handleClear() {
        this.codeInput = ''; this.nameInput = '';
        this.appliedCode = ''; this.appliedName = '';
        this.selectedSalesperson = ''; this.appliedSalesperson = ''; this.spQuery = '';
        this.closeDd();
        this.pageNumber = 1;
        this.template.querySelectorAll('lightning-input').forEach((el) => {
            if (el.type === 'search') { el.value = ''; }
        });
        this.loadData();
    }
    handleRefresh() { this.loadData(); }

    // ---- SG Name searchable dropdown ----
    get filteredSpOptions() {
        const q = (this.spQuery || '').toLowerCase();
        return this.spOptions
            .filter((o) => o.label.toLowerCase().includes(q))
            .map((o) => ({ ...o, itemClass: o.value === this.selectedSalesperson ? 'cms-dd-item cms-dd-item-sel' : 'cms-dd-item' }));
    }
    get spButtonLabel() { return this.selectedSalesperson || 'All Salespersons'; }
    get spBtnClass() { return this.selectedSalesperson ? 'cms-dd-btn cms-dd-btn-active' : 'cms-dd-btn'; }
    get spEmpty() { return this.filteredSpOptions.length === 0; }
    toggleSp(e) { if (e) { e.stopPropagation(); } this.spQuery = ''; this.spOpen = !this.spOpen; }
    handleSpSearch(e) { this.spQuery = e.target.value; }
    selectSp(e) {
        e.stopPropagation();
        this.selectedSalesperson = e.currentTarget.dataset.value; this.appliedSalesperson = this.selectedSalesperson;
        this.closeDd(); this.pageNumber = 1; this.loadData();
    }
    clearSp(e) { if (e) { e.stopPropagation(); } this.selectedSalesperson = ''; this.appliedSalesperson = ''; this.closeDd(); this.pageNumber = 1; this.loadData(); }
    closeDd() { this.spOpen = false; }
    handleOutsideClick() { if (this.spOpen) { this.closeDd(); } }
    stopDd(e) { e.stopPropagation(); }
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
        if (p < 1) { p = 1; } if (p > this.totalPages) { p = this.totalPages; }
        this.goToValue = '';
        if (p !== this.pageNumber) { this.pageNumber = p; this.loadData(); }
    }

    get disableExport() { return this.isExporting || this.isLoading || this.totalCustomers === 0; }
    get exportLabel() { return this.isExporting ? 'Exporting…' : 'Export'; }

    async handleExport() {
        if (this.isExporting) { return; }
        this.isExporting = true;
        this.errorMessage = '';
        try {
            const EXPORT_PAGE_SIZE = 200;
            let pageNo = 1;
            let totalPages = 1;
            let monthLabels = [];
            const allRows = [];
            do {
                // eslint-disable-next-line no-await-in-loop
                const res = await getMonthlySales({
                    reportYearStr: this.selectedReportYear,
                    baselineYearStr: this.selectedBaselineYear,
                    customerCode: this.appliedCode,
                    customerName: this.appliedName,
                    salesperson: this.appliedSalesperson,
                    pageSize: EXPORT_PAGE_SIZE,
                    pageNumber: pageNo
                });
                totalPages = res.totalPages || 1;
                if (pageNo === 1) { monthLabels = res.monthLabels || []; }
                (res.rows || []).forEach((r) => allRows.push(r));
                pageNo += 1;
            } while (pageNo <= totalPages);

            const fixedHeaders = ['S.No.', 'SAP Code', 'Sold-to Cust. Trade Desc.', 'Division', 'SG Code', 'SG Name', 'Branch', 'Region'];
            const groups = [
                { label: 'Monthly Invoiced Value', color: '#c8951e', subHeaders: monthLabels },
                { label: 'Summary vs Baseline', color: paletteColor(1), subHeaders: [this.baseAvgLabel, '12M Avg', this.growthLabel] }
            ];
            const rows = allRows.map((r, idx) => ({
                fixed: [idx + 1, r.sapCode || '', r.tradeDescription || '', r.divisions || '', r.salesGroup || '', r.salesGroupName || '', r.branch || '', r.region || ''],
                groups: [
                    (r.months || []).map((v) => num2(v)),
                    [num2(r.baseAvg), num2(r.avg12m), pct2(r.growthPct)]
                ]
            }));

            downloadReportExcel({
                filename: `Customer_Monthly_Sales_${this.selectedReportYear || ''}`,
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

    get hasRows() { return !this.isLoading && this.rows.length > 0; }
    get showEmpty() { return !this.isLoading && !this.errorMessage && this.rows.length === 0; }
    get disablePrev() { return this.isLoading || this.pageNumber <= 1; }
    get disableNext() { return this.isLoading || this.pageNumber >= this.totalPages; }
    get showPagination() { return this.totalCustomers > 0; }
    get baseAvgLabel() { return `${this.selectedBaselineYear} Avg Sales`; }
    get growthLabel() { return `Growth % vs ${this.selectedBaselineYear}`; }
    get monthGroupColspan() { return this.monthColumns.length; }
    get pageInfo() {
        if (this.totalCustomers === 0) { return 'No customers'; }
        const from = (this.pageNumber - 1) * this.pageSize + 1;
        const to = Math.min(this.pageNumber * this.pageSize, this.totalCustomers);
        return `Showing ${from}–${to} of ${this.totalCustomers.toLocaleString('en-IN')} customers`;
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

function fmtPct(v) { if (v === null || v === undefined || v === '') { return '—'; } return `${Number(v).toFixed(2)}%`; }
function growthClass(v) {
    if (v === null || v === undefined || v === '') { return 'cms-pill'; }
    return Number(v) < 0 ? 'cms-pill cms-pill-neg' : 'cms-pill cms-pill-pos';
}
function num2(v) { const n = (v === null || v === undefined || v === '') ? 0 : Number(v); return (Number.isNaN(n) ? 0 : n).toFixed(2); }
function pct2(v) { if (v === null || v === undefined || v === '') { return ''; } const n = Number(v); return Number.isNaN(n) ? '' : n.toFixed(2); }
function reduceError(error) {
    if (Array.isArray(error && error.body)) { return error.body.map((e) => e.message).join(', '); }
    if (error && error.body && error.body.message) { return error.body.message; }
    if (error && error.message) { return error.message; }
    return 'Unexpected error loading the report.';
}