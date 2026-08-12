import { LightningElement, track } from 'lwc';
import getCreditReview from '@salesforce/apex/CustomerCreditReviewController.getCreditReview';
import getFilterOptions from '@salesforce/apex/CustomerCreditReviewController.getFilterOptions';
import { downloadReportExcel, paletteColor, fmtLac } from 'c/excelExport';

const PAGE_SIZE_OPTIONS = [
    { label: '10', value: 10 }, { label: '25', value: 25 },
    { label: '50', value: 50 }, { label: '100', value: 100 }
];

export default class CustomerCreditReview extends LightningElement {
    @track rows = [];
    @track bucketColumns = [];
    @track summaryCards = [];
    pageSizeOptions = PAGE_SIZE_OPTIONS;

    codeInput = '';
    nameInput = '';
    appliedCode = '';
    appliedName = '';
    pageSize = 25;
    pageNumber = 1;
    goToValue = '';

    // Region / Branch / Salesperson searchable dropdowns
    @track regionOptions = [];
    @track branchOptions = [];
    @track salespersonOptions = [];
    @track regionOpen = false;
    @track branchOpen = false;
    @track salespersonOpen = false;
    regionQuery = '';
    branchQuery = '';
    salespersonQuery = '';
    selectedRegion = '';
    selectedBranch = '';
    selectedSalesperson = '';
    appliedRegion = '';
    appliedBranch = '';
    appliedSalesperson = '';

    totalCustomers = 0;
    totalPages = 0;
    isLoading = false;
    isExporting = false;
    errorMessage = '';

    connectedCallback() {
        this._outside = this.handleOutsideClick.bind(this);
        window.addEventListener('click', this._outside);
        getFilterOptions()
            .then((fo) => {
                this.regionOptions = (fo.regions || []).map((v) => ({ label: v, value: v }));
                this.branchOptions = (fo.branches || []).map((v) => ({ label: v, value: v }));
                this.salespersonOptions = (fo.salespersons || []).map((v) => ({ label: v, value: v }));
            })
            .catch(() => { /* dropdowns just stay empty */ });
        this.loadData();
    }

    disconnectedCallback() { window.removeEventListener('click', this._outside); }

    loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        getCreditReview({ customerCode: this.appliedCode, customerName: this.appliedName,
            region: this.appliedRegion, branch: this.appliedBranch, salesperson: this.appliedSalesperson,
            pageSize: this.pageSize, pageNumber: this.pageNumber })
            .then((res) => { this.applyResponse(res); this.isLoading = false; })
            .catch((error) => {
                this.errorMessage = reduceError(error);
                this.rows = []; this.bucketColumns = []; this.summaryCards = [];
                this.totalCustomers = 0; this.totalPages = 0; this.isLoading = false;
            });
    }

    applyResponse(res) {
        this.totalCustomers = res.totalCustomers || 0;
        this.totalPages = res.totalPages || 0;
        this.pageNumber = res.pageNumber || 1;

        const overdue = num(res.overdueAmount);
        this.summaryCards = [
            { key: 'o', label: 'Total Outstanding', value: `₹ ${fmtLac(res.totalAmount)}`, hint: 'Σ open invoices', icon: 'utility:currency', cls: 'ccr-kpi ccr-kpi-o' },
            { key: 'c', label: 'Customers', value: `${res.totalCustomers || 0}`, hint: 'With outstanding', icon: 'utility:groups', cls: 'ccr-kpi ccr-kpi-c' },
            { key: 'd', label: 'Overdue Amount', value: `₹ ${fmtLac(res.overdueAmount)}`, hint: 'Past due date', icon: 'utility:warning', cls: 'ccr-kpi ccr-kpi-d' },
            { key: 'p', label: '% Overdue', value: pct(overdue, num(res.totalAmount)), hint: 'Overdue ÷ total', icon: 'utility:percent', cls: 'ccr-kpi ccr-kpi-p' }
        ];

        const labels = res.bucketLabels || [];
        const n = labels.length;
        this.bucketColumns = labels.map((lbl, i) => ({
            key: `bh-${i}`, label: lbl, hint: 'Outstanding_Pending_Amount__c · by Inv_Due_Date__c month', cls: `ccr-bkt-head ${bktColor(i, n)}`
        }));

        const offset = ((res.pageNumber || 1) - 1) * (res.pageSize || this.pageSize);
        this.rows = (res.rows || []).map((r, idx) => {
            const bucketCells = labels.map((lbl, i) => {
                const v = r.buckets ? r.buckets[lbl] : null;
                return { key: `${idx}-b${i}`, value: fmtLacBlank(v), cls: `ccr-bkt ${bktColor(i, n)}${num(v) > 0 ? ' ccr-has' : ''}` };
            });
            return {
                key: `${idx}-${r.customerCode || r.customerName || ''}`,
                serial: offset + idx + 1,
                region: r.region, soName: r.soName, salesSegment: r.salesSegment, salesPerson: r.salesPerson,
                customerCode: r.customerCode, customerName: r.customerName,
                amount: fmtLac(r.amount), bucketCells,
                legalStatus: r.legalStatus, rmdnStatus: r.rmdnStatus,
                dclLimit: (r.dclLimitLakhs === null || r.dclLimitLakhs === undefined) ? '' : fmtLac(r.dclLimitLakhs * 100000),
                sbiLimit: r.sbiLimit, rating: r.rating, rhdhRecomd: r.rhdhRecomd,
                securityCheque: r.securityCheque, gstSlab: r.gstSlab, gstRegDate: r.gstRegDate,
                status: r.status
            };
        });
    }

    handleCodeInput(e) { this.codeInput = e.target.value; }
    handleNameInput(e) { this.nameInput = e.target.value; }
    handleSearch() {
        this.appliedCode = this.codeInput; this.appliedName = this.nameInput;
        this.appliedRegion = this.selectedRegion; this.appliedBranch = this.selectedBranch;
        this.appliedSalesperson = this.selectedSalesperson;
        this.pageNumber = 1; this.loadData();
    }
    handleClear() {
        this.codeInput = ''; this.nameInput = '';
        this.appliedCode = ''; this.appliedName = '';
        this.selectedRegion = ''; this.selectedBranch = ''; this.selectedSalesperson = '';
        this.appliedRegion = ''; this.appliedBranch = ''; this.appliedSalesperson = '';
        this.regionQuery = ''; this.branchQuery = ''; this.salespersonQuery = '';
        this.closeDropdowns();
        this.pageNumber = 1;
        this.template.querySelectorAll('lightning-input').forEach((el) => {
            if (el.type === 'search') { el.value = ''; }
        });
        this.loadData();
    }

    // ---- searchable Region / Branch / Salesperson dropdowns ----
    get filteredRegionOptions() { return this._filter(this.regionOptions, this.regionQuery, this.selectedRegion); }
    get filteredBranchOptions() { return this._filter(this.branchOptions, this.branchQuery, this.selectedBranch); }
    get filteredSalespersonOptions() { return this._filter(this.salespersonOptions, this.salespersonQuery, this.selectedSalesperson); }
    _filter(options, query, selected) {
        const q = (query || '').toLowerCase();
        return options
            .filter((o) => o.label.toLowerCase().includes(q))
            .map((o) => ({ ...o, itemClass: o.value === selected ? 'ccr-dd-item ccr-dd-item-sel' : 'ccr-dd-item' }));
    }
    get regionButtonLabel() { return this.selectedRegion || 'All Regions'; }
    get branchButtonLabel() { return this.selectedBranch || 'All Branches'; }
    get salespersonButtonLabel() { return this.selectedSalesperson || 'All Salespersons'; }
    get regionBtnClass() { return this.selectedRegion ? 'ccr-dd-btn ccr-dd-btn-active' : 'ccr-dd-btn'; }
    get branchBtnClass() { return this.selectedBranch ? 'ccr-dd-btn ccr-dd-btn-active' : 'ccr-dd-btn'; }
    get salespersonBtnClass() { return this.selectedSalesperson ? 'ccr-dd-btn ccr-dd-btn-active' : 'ccr-dd-btn'; }
    get regionEmpty() { return this.filteredRegionOptions.length === 0; }
    get branchEmpty() { return this.filteredBranchOptions.length === 0; }
    get salespersonEmpty() { return this.filteredSalespersonOptions.length === 0; }

    toggleRegion(e) { if (e) { e.stopPropagation(); } this.branchOpen = false; this.salespersonOpen = false; this.regionQuery = ''; this.regionOpen = !this.regionOpen; }
    toggleBranch(e) { if (e) { e.stopPropagation(); } this.regionOpen = false; this.salespersonOpen = false; this.branchQuery = ''; this.branchOpen = !this.branchOpen; }
    toggleSalesperson(e) { if (e) { e.stopPropagation(); } this.regionOpen = false; this.branchOpen = false; this.salespersonQuery = ''; this.salespersonOpen = !this.salespersonOpen; }
    handleRegionSearch(e) { this.regionQuery = e.target.value; }
    handleBranchSearch(e) { this.branchQuery = e.target.value; }
    handleSalespersonSearch(e) { this.salespersonQuery = e.target.value; }
    selectRegion(e) { e.stopPropagation(); this.selectedRegion = e.currentTarget.dataset.value; this.appliedRegion = this.selectedRegion; this.closeDropdowns(); this.pageNumber = 1; this.loadData(); }
    selectBranch(e) { e.stopPropagation(); this.selectedBranch = e.currentTarget.dataset.value; this.appliedBranch = this.selectedBranch; this.closeDropdowns(); this.pageNumber = 1; this.loadData(); }
    selectSalesperson(e) { e.stopPropagation(); this.selectedSalesperson = e.currentTarget.dataset.value; this.appliedSalesperson = this.selectedSalesperson; this.closeDropdowns(); this.pageNumber = 1; this.loadData(); }
    clearRegion(e) { if (e) { e.stopPropagation(); } this.selectedRegion = ''; this.appliedRegion = ''; this.closeDropdowns(); this.pageNumber = 1; this.loadData(); }
    clearBranch(e) { if (e) { e.stopPropagation(); } this.selectedBranch = ''; this.appliedBranch = ''; this.closeDropdowns(); this.pageNumber = 1; this.loadData(); }
    clearSalesperson(e) { if (e) { e.stopPropagation(); } this.selectedSalesperson = ''; this.appliedSalesperson = ''; this.closeDropdowns(); this.pageNumber = 1; this.loadData(); }
    closeDropdowns() { this.regionOpen = false; this.branchOpen = false; this.salespersonOpen = false; }
    handleOutsideClick() { if (this.regionOpen || this.branchOpen || this.salespersonOpen) { this.closeDropdowns(); } }
    stopDd(e) { e.stopPropagation(); }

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

    async handleExport() {
        if (this.disableExport) { return; }
        this.isExporting = true;
        this.errorMessage = '';
        try {
            const PAGE = 200;
            let p = 1, totalPages = 1, all = [], bucketLabels = [];
            do {
                const res = await getCreditReview({
                    customerCode: this.appliedCode, customerName: this.appliedName,
                    region: this.appliedRegion, branch: this.appliedBranch, salesperson: this.appliedSalesperson,
                    pageSize: PAGE, pageNumber: p
                });
                if (p === 1) { totalPages = res.totalPages || 1; bucketLabels = res.bucketLabels || []; }
                all = all.concat(res.rows || []);
                p += 1;
            } while (p <= totalPages);

            // Header structure mirrors the on-screen table: two coloured bands —
            // "Customer & Receivable" then "Ageing · By Due Month" — over S.No.
            const custSubHeaders = ['Region', 'Branch', 'Sales Segment', 'Sales Person', 'Customer Code', 'Customer Name', 'Sum of Amount'];
            const groups = [
                { label: 'Customer & Receivable', color: paletteColor(1), subHeaders: custSubHeaders },
                { label: 'Ageing · By Due Month', color: paletteColor(2), subHeaders: bucketLabels }
            ];
            const rows = all.map((r, idx) => {
                const bucketVals = bucketLabels.map((lbl) => {
                    const v = r.buckets ? r.buckets[lbl] : null;
                    return (v === null || v === undefined || Number(v) === 0) ? '' : dec2(v);
                });
                return {
                    fixed: [idx + 1],
                    groups: [
                        [r.region || '', r.soName || '', r.salesSegment || '', r.salesPerson || '',
                            r.customerCode || '', r.customerName || '', dec2(r.amount)],
                        bucketVals
                    ]
                };
            });

            downloadReportExcel({
                filename: 'Customer_Credit_Review',
                fixedHeaders: ['S.No.'],
                groups,
                rows
            });
        } catch (e) {
            this.errorMessage = 'Export failed: ' + reduceError(e);
        } finally {
            this.isExporting = false;
        }
    }

    get disableExport() { return this.isLoading || this.isExporting || this.totalCustomers === 0; }
    get exportLabel() { return this.isExporting ? 'Exporting…' : 'Export'; }
    get hasRows() { return !this.isLoading && this.rows.length > 0; }
    get showEmpty() { return !this.isLoading && !this.errorMessage && this.rows.length === 0; }
    get disablePrev() { return this.isLoading || this.pageNumber <= 1; }
    get disableNext() { return this.isLoading || this.pageNumber >= this.totalPages; }
    get showPagination() { return this.totalCustomers > 0; }
    get bucketGroupColspan() { return this.bucketColumns.length; }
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

function num(v) { return v === null || v === undefined || v === '' ? 0 : Number(v); }
function fmtMoney(v) { if (v === null || v === undefined || v === '') { return '0.00'; } return Number(v).toLocaleString('en-IN', { minimumFractionDigits: 2, maximumFractionDigits: 2 }); }
function fmtBlank(v) { if (v === null || v === undefined || v === '' || Number(v) === 0) { return ''; } return Number(v).toLocaleString('en-IN', { minimumFractionDigits: 2, maximumFractionDigits: 2 }); }
// Abbreviated Lac/k display, but blank for zero/empty (preserves heatmap look).
function fmtLacBlank(v) { if (v === null || v === undefined || v === '' || Number(v) === 0) { return ''; } return fmtLac(v); }
function pct(part, whole) { if (!whole) { return '0.0%'; } return `${((part / whole) * 100).toFixed(1)}%`; }
function dec2(v) { if (v === null || v === undefined || v === '') { return '0.00'; } return Number(v).toFixed(2); }
function bktColor(i, total) {
    const palette = ['ccr-bc0', 'ccr-bc1', 'ccr-bc2', 'ccr-bc3', 'ccr-bc4', 'ccr-bc5', 'ccr-bc6', 'ccr-bc7'];
    if (total <= 1) { return palette[0]; }
    const idx = Math.round((i / (total - 1)) * (palette.length - 1));
    return palette[Math.min(idx, palette.length - 1)];
}
function reduceError(error) {
    if (Array.isArray(error && error.body)) { return error.body.map((e) => e.message).join(', '); }
    if (error && error.body && error.body.message) { return error.body.message; }
    if (error && error.message) { return error.message; }
    return 'Unexpected error loading the report.';
}