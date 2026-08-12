import { LightningElement, track } from 'lwc';
import getTargetVsActuals from '@salesforce/apex/ProductGroupSalesTargetController.getTargetVsActuals';
import { downloadReportExcel, fmtLac } from 'c/excelExport';

const PAGE_SIZE_OPTIONS = [
    { label: '10', value: 10 }, { label: '25', value: 25 },
    { label: '50', value: 50 }, { label: '100', value: 100 }
];

export default class ProductGroupSalesTarget extends LightningElement {
    @track rows = [];
    @track summaryCards = [];
    @track fyOptions = [];
    @track monthOptions = [];
    pageSizeOptions = PAGE_SIZE_OPTIONS;

    selectedFiscalYearId = '';
    selectedMonth = '';
    fyName = '';
    nameInput = '';
    appliedName = '';
    pageSize = 25;
    pageNumber = 1;
    goToValue = '';

    totalRows = 0;
    totalPages = 0;
    isLoading = false;
    isExporting = false;
    errorMessage = '';

    connectedCallback() { this.loadData(); }

    loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        getTargetVsActuals({ fiscalYearId: this.selectedFiscalYearId, monthName: this.selectedMonth,
            salespersonName: this.appliedName, pageSize: this.pageSize, pageNumber: this.pageNumber })
            .then((res) => { this.applyResponse(res); this.isLoading = false; })
            .catch((error) => {
                this.errorMessage = reduceError(error);
                this.rows = []; this.summaryCards = [];
                this.totalRows = 0; this.totalPages = 0; this.isLoading = false;
            });
    }

    applyResponse(res) {
        this.totalRows = res.totalRows || 0;
        this.totalPages = res.totalPages || 0;
        this.pageNumber = res.pageNumber || 1;
        this.selectedFiscalYearId = res.selectedFiscalYearId || '';
        this.selectedMonth = res.selectedMonth || '';
        this.fyName = res.selectedFiscalYearName || '';
        this.fyOptions = (res.fiscalYears || []).map((o) => ({ label: o.label, value: o.value }));
        this.monthOptions = (res.months || []).map((o) => ({ label: o.label, value: o.value }));

        this.summaryCards = [
            { key: 't', label: 'Total Target', value: `₹ ${fmtLac(res.totalTarget)}`, hint: 'Σ monthly targets', icon: 'utility:target', cls: 'pgt-kpi pgt-kpi-t' },
            { key: 'a', label: 'Total Actuals', value: `₹ ${fmtLac(res.totalActuals)}`, hint: 'Invoiced Value · Σ ILI (Amount − Discount + SGST + CGST + IGST + Cess)', icon: 'utility:moneybag', cls: 'pgt-kpi pgt-kpi-a' },
            { key: 'p', label: 'Overall Achievement', value: fmtPct(res.overallAchievement), hint: 'Actuals ÷ Target', icon: 'utility:trending', cls: `pgt-kpi ${num(res.overallAchievement) >= 100 ? 'pgt-kpi-good' : 'pgt-kpi-p'}` }
        ];

        const offset = ((res.pageNumber || 1) - 1) * (res.pageSize || this.pageSize);
        this.rows = (res.rows || []).map((r, idx) => ({
            key: `${idx}-${r.salesUserName}-${r.divisionCode}`,
            serial: offset + idx + 1,
            salesUserCode: r.salesUserCode, salesUserName: r.salesUserName,
            branch: r.branch, region: r.region, divisionCode: r.divisionCode,
            salesTarget: fmtLac(r.salesTarget), actuals: fmtLac(r.actuals),
            achievement: fmtPct(r.achievementPercent),
            achClass: achClass(r.achievementPercent),
            isPill: r.achievementPercent !== null && r.achievementPercent !== undefined
        }));
    }

    handleFyChange(e) { this.selectedFiscalYearId = e.detail.value; this.pageNumber = 1; this.loadData(); }
    handleMonthChange(e) { this.selectedMonth = e.detail.value; this.pageNumber = 1; this.loadData(); }
    handleNameInput(e) { this.nameInput = e.target.value; }
    handleSearch() { this.appliedName = this.nameInput; this.pageNumber = 1; this.loadData(); }
    handleClear() { this.nameInput = ''; this.appliedName = ''; this.pageNumber = 1; this.loadData(); }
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
        if (p < 1) { p = 1; } if (p > this.totalPages) { p = this.totalPages; }
        this.goToValue = '';
        if (p !== this.pageNumber) { this.pageNumber = p; this.loadData(); }
    }

    get disableExport() { return this.isLoading || this.isExporting || this.totalRows === 0; }
    get exportLabel() { return this.isExporting ? 'Exporting…' : 'Export'; }

    async handleExport() {
        if (this.disableExport) { return; }
        this.isExporting = true;
        this.errorMessage = '';
        try {
            const exportPageSize = 200;
            const collected = [];
            let pageNumber = 1;
            let totalPages = 1;
            do {
                // eslint-disable-next-line no-await-in-loop
                const res = await getTargetVsActuals({
                    fiscalYearId: this.selectedFiscalYearId,
                    monthName: this.selectedMonth,
                    salespersonName: this.appliedName,
                    pageSize: exportPageSize,
                    pageNumber
                });
                totalPages = res.totalPages || 1;
                (res.rows || []).forEach((r) => collected.push(r));
                pageNumber += 1;
            } while (pageNumber <= totalPages);

            const fixedHeaders = ['S.No', 'Sales User Code', 'Sales User Name', 'Branch', 'Region', 'Division Code'];
            const groups = [{ label: '', color: '#3b3f6b', subHeaders: ['Sales Target', 'Actuals', '% Achievement'] }];
            const rows = collected.map((r, idx) => ({
                fixed: [idx + 1, r.salesUserCode, r.salesUserName, r.branch, r.region, r.divisionCode],
                groups: [[money2(r.salesTarget), money2(r.actuals), pct2(r.achievementPercent)]]
            }));

            downloadReportExcel({
                filename: `Salesperson_Target_vs_Achievement_${this.selectedMonth || ''}`,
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
    get showPagination() { return this.totalRows > 0; }
    get pageInfo() {
        if (this.totalRows === 0) { return 'No rows'; }
        const from = (this.pageNumber - 1) * this.pageSize + 1;
        const to = Math.min(this.pageNumber * this.pageSize, this.totalRows);
        return `Showing ${from}–${to} of ${this.totalRows.toLocaleString('en-IN')} rows`;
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

function num(v) { return v === null || v === undefined || v === '' ? 0 : Number(v); }
function fmt(v) {
    if (v === null || v === undefined || v === '') { return '0'; }
    return Number(v).toLocaleString('en-IN', { minimumFractionDigits: 0, maximumFractionDigits: 0 });
}
function fmtPct(v) { if (v === null || v === undefined || v === '') { return '—'; } return `${Number(v).toFixed(2)}%`; }
function money2(v) { if (v === null || v === undefined || v === '') { return '0.00'; } return Number(v).toFixed(2); }
function pct2(v) { if (v === null || v === undefined || v === '') { return ''; } return Number(v).toFixed(2); }
function achClass(v) {
    if (v === null || v === undefined || v === '') { return 'pgt-pill'; }
    const n = Number(v);
    if (n >= 100) { return 'pgt-pill pgt-pill-good'; }
    if (n >= 70) { return 'pgt-pill pgt-pill-mid'; }
    return 'pgt-pill pgt-pill-low';
}
function reduceError(error) {
    if (Array.isArray(error && error.body)) { return error.body.map((e) => e.message).join(', '); }
    if (error && error.body && error.body.message) { return error.body.message; }
    if (error && error.message) { return error.message; }
    return 'Unexpected error loading the report.';
}