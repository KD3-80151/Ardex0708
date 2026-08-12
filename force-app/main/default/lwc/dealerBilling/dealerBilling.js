import { LightningElement, track } from 'lwc';
import getDealerBilling from '@salesforce/apex/DealerBillingController.getDealerBilling';
import getSalespersonOptions from '@salesforce/apex/DealerBillingController.getSalespersonOptions';
import { downloadReportExcel, fmtLac } from 'c/excelExport';

const PAGE_SIZE_OPTIONS = [
    { label: '10', value: 10 }, { label: '25', value: 25 },
    { label: '50', value: 50 }, { label: '100', value: 100 }
];

export default class DealerBilling extends LightningElement {
    @track rows = [];
    @track monthColumns = [];
    @track summaryCards = [];
    @track yearOptions = [];
    pageSizeOptions = PAGE_SIZE_OPTIONS;

    selectedYear = '';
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

    totalDealers = 0;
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
        getDealerBilling({ yearStr: this.selectedYear, dealerCode: this.appliedCode,
            dealerName: this.appliedName, salesperson: this.appliedSalesperson,
            pageSize: this.pageSize, pageNumber: this.pageNumber })
            .then((res) => { this.applyResponse(res); this.isLoading = false; })
            .catch((error) => {
                this.errorMessage = reduceError(error);
                this.rows = []; this.monthColumns = []; this.summaryCards = [];
                this.totalDealers = 0; this.totalPages = 0; this.isLoading = false;
            });
    }

    applyResponse(res) {
        this.totalDealers = res.totalDealers || 0;
        this.totalPages = res.totalPages || 0;
        this.pageNumber = res.pageNumber || 1;
        this.selectedYear = res.selectedYear || '';
        this.yearOptions = (res.years || []).map((o) => ({ label: o.label, value: o.value }));
        this.monthColumns = (res.monthLabels || []).map((lbl, i) => ({ key: `m-${i}`, label: lbl }));

        this.summaryCards = [
            { key: 't', label: 'Total Billed', value: `₹ ${fmtLac(res.grandTotal)}`, hint: 'Σ dealer billing · 05+08', icon: 'utility:currency', cls: 'dlr-kpi dlr-kpi-t' },
            { key: 'd', label: 'Dealers', value: `${res.totalDealers || 0}`, hint: 'Channel partners billed', icon: 'utility:company', cls: 'dlr-kpi dlr-kpi-d' },
            { key: 'y', label: 'Year', value: `${res.selectedYear || ''}`, hint: 'Calendar year', icon: 'utility:event', cls: 'dlr-kpi dlr-kpi-y' }
        ];

        const offset = ((res.pageNumber || 1) - 1) * (res.pageSize || this.pageSize);
        this.rows = (res.rows || []).map((r, idx) => {
            const monthCells = (r.months || []).map((v, i) => ({
                key: `${idx}-m${i}`, value: fmtLac(v), cls: `dlr-num${Number(v) > 0 ? ' dlr-has' : ''}`
            }));
            return {
                key: `${idx}-${r.custCode || r.dealerName || ''}`,
                serial: offset + idx + 1,
                custCode: r.custCode, dealerName: r.dealerName, city: r.city,
                sgCode: r.sgCode, salesGroupName: r.salesGroupName, branch: r.branch, region: r.region,
                dealerCreatedDate: fmtDate(r.dealerCreatedDate),
                monthCells, total: fmtLac(r.total)
            };
        });
    }

    handleYearChange(e) { this.selectedYear = e.detail.value; this.pageNumber = 1; this.loadData(); }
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
            .map((o) => ({ ...o, itemClass: o.value === this.selectedSalesperson ? 'dlr-dd-item dlr-dd-item-sel' : 'dlr-dd-item' }));
    }
    get spButtonLabel() { return this.selectedSalesperson || 'All Salespersons'; }
    get spBtnClass() { return this.selectedSalesperson ? 'dlr-dd-btn dlr-dd-btn-active' : 'dlr-dd-btn'; }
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

    get hasRows() { return !this.isLoading && this.rows.length > 0; }
    get showEmpty() { return !this.isLoading && !this.errorMessage && this.rows.length === 0; }
    get disablePrev() { return this.isLoading || this.pageNumber <= 1; }
    get disableNext() { return this.isLoading || this.pageNumber >= this.totalPages; }
    get showPagination() { return this.totalDealers > 0; }
    get monthGroupColspan() { return this.monthColumns.length + 1; }
    get pageInfo() {
        if (this.totalDealers === 0) { return 'No dealers'; }
        const from = (this.pageNumber - 1) * this.pageSize + 1;
        const to = Math.min(this.pageNumber * this.pageSize, this.totalDealers);
        return `Showing ${from}–${to} of ${this.totalDealers.toLocaleString('en-IN')} dealers`;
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

    get disableExport() { return this.isLoading || this.isExporting || this.totalDealers === 0; }
    get exportLabel() { return this.isExporting ? 'Exporting…' : 'Export'; }

    async handleExport() {
        if (this.disableExport) { return; }
        this.isExporting = true;
        this.errorMessage = '';
        try {
            const EXPORT_PAGE_SIZE = 200;
            const allRows = [];
            let monthLabels = [];
            let pages = 1;
            let p = 1;
            do {
                // eslint-disable-next-line no-await-in-loop
                const res = await getDealerBilling({
                    yearStr: this.selectedYear, dealerCode: this.appliedCode,
                    dealerName: this.appliedName, salesperson: this.appliedSalesperson,
                    pageSize: EXPORT_PAGE_SIZE, pageNumber: p
                });
                pages = res.totalPages || 0;
                if (p === 1) { monthLabels = (res.monthLabels || []).map((l) => l); }
                (res.rows || []).forEach((r) => allRows.push(r));
                p += 1;
            } while (p <= pages);

            const fixedHeaders = ['S.No.', 'Cust. Code', 'Dealers Name', 'City', 'SG Code',
                'SG Name', 'Branch', 'Regions', 'Dealer Created Date'];
            const groups = [{
                label: 'Monthly Billed',
                color: '#c8951e',
                subHeaders: [...monthLabels, 'Total']
            }];
            const rows = allRows.map((r, idx) => {
                const months = (r.months || []).map((v) => num2(v));
                return {
                    fixed: [idx + 1, r.custCode || '', r.dealerName || '', r.city || '', r.sgCode || '',
                        r.salesGroupName || '', r.branch || '', r.region || '', fmtDate(r.dealerCreatedDate)],
                    groups: [[...months, num2(r.total)]]
                };
            });

            downloadReportExcel({
                filename: `New_Dealer_Billed_${this.selectedYear || ''}`,
                fixedHeaders, groups, rows
            });
        } catch (error) {
            this.errorMessage = reduceError(error);
        } finally {
            this.isExporting = false;
        }
    }
}

function num2(v) {
    const n = (v === null || v === undefined || v === '') ? 0 : Number(v);
    return Number(n.toFixed(2));
}

function fmtDate(v) {
    if (!v) { return ''; }
    const parts = String(v).substring(0, 10).split('-');
    if (parts.length !== 3) { return String(v); }
    return `${parts[2]}/${parts[1]}/${parts[0]}`;
}
function reduceError(error) {
    if (Array.isArray(error && error.body)) { return error.body.map((e) => e.message).join(', '); }
    if (error && error.body && error.body.message) { return error.body.message; }
    if (error && error.message) { return error.message; }
    return 'Unexpected error loading the report.';
}