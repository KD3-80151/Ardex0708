import { LightningElement, track } from 'lwc';
import getDebtors from '@salesforce/apex/InvoiceDebtorsController.getDebtors';
import getFilterOptions from '@salesforce/apex/InvoiceDebtorsController.getFilterOptions';
import { downloadReportExcel, paletteColor } from 'c/excelExport';

const PAGE_SIZE_OPTIONS = [
    { label: '10', value: 10 }, { label: '25', value: 25 },
    { label: '50', value: 50 }, { label: '100', value: 100 }
];

export default class InvoiceDebtorsAgeing extends LightningElement {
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

    // Region / Branch searchable dropdowns
    @track regionOptions = [];
    @track branchOptions = [];
    @track regionOpen = false;
    @track branchOpen = false;
    regionQuery = '';
    branchQuery = '';
    selectedRegion = '';
    selectedBranch = '';
    appliedRegion = '';
    appliedBranch = '';

    totalInvoices = 0;
    totalPages = 0;
    isLoading = false;
    isExporting = false;
    errorMessage = '';

    connectedCallback() {
        this._outside = this.handleOutsideClick.bind(this);
        // Inside clicks call stopPropagation, so this only fires for outside clicks.
        window.addEventListener('click', this._outside);
        getFilterOptions()
            .then((fo) => {
                this.regionOptions = (fo.regions || []).map((v) => ({ label: v, value: v }));
                this.branchOptions = (fo.branches || []).map((v) => ({ label: v, value: v }));
            })
            .catch(() => { /* dropdowns just stay empty */ });
        this.loadData();
    }

    disconnectedCallback() { window.removeEventListener('click', this._outside); }

    loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        getDebtors({ customerCode: this.appliedCode, customerName: this.appliedName,
            region: this.appliedRegion, branch: this.appliedBranch,
            pageSize: this.pageSize, pageNumber: this.pageNumber })
            .then((res) => { this.applyResponse(res); this.isLoading = false; })
            .catch((error) => {
                this.errorMessage = reduceError(error);
                this.rows = []; this.bucketColumns = []; this.summaryCards = [];
                this.totalInvoices = 0; this.totalPages = 0; this.isLoading = false;
            });
    }

    applyResponse(res) {
        this.totalInvoices = res.totalInvoices || 0;
        this.totalPages = res.totalPages || 0;
        this.pageNumber = res.pageNumber || 1;

        const overdue = num(res.overdueAmount);
        this.summaryCards = [
            { key: 'o', label: 'Total Outstanding', value: `₹ ${fmtMoney(res.totalAmount)}`, hint: 'Σ open invoices', icon: 'utility:currency', cls: 'dbt-kpi dbt-kpi-o' },
            { key: 'i', label: 'Open Invoices', value: `${res.totalInvoices || 0}`, hint: 'Documents outstanding', icon: 'utility:file', cls: 'dbt-kpi dbt-kpi-i' },
            { key: 'd', label: 'Overdue Amount', value: `₹ ${fmtMoney(res.overdueAmount)}`, hint: 'Past due date', icon: 'utility:warning', cls: 'dbt-kpi dbt-kpi-d' },
            { key: 'p', label: '% Overdue', value: pct(overdue, num(res.totalAmount)), hint: 'Overdue ÷ total', icon: 'utility:percent', cls: 'dbt-kpi dbt-kpi-p' }
        ];

        const labels = res.bucketLabels || [];
        const n = labels.length;
        this.bucketColumns = labels.map((lbl, i) => ({
            key: `bh-${i}`, label: lbl, hint: 'Outstanding_Pending_Amount__c · by Inv_Due_Date__c month',
            cls: `dbt-bkt-head ${bktColor(i, n)}`
        }));

        const offset = ((res.pageNumber || 1) - 1) * (res.pageSize || this.pageSize);
        this.rows = (res.rows || []).map((r, idx) => {
            const bucketCells = labels.map((lbl, i) => {
                const v = r.buckets ? r.buckets[lbl] : null;
                return { key: `${idx}-b${i}`, value: fmtBlank(v),
                    cls: `dbt-bkt ${bktColor(i, n)}${num(v) > 0 ? ' dbt-has' : ''}` };
            });
            return {
                key: `${idx}-${r.documentNumber || ''}`,
                serial: offset + idx + 1,
                cCode: r.cCode, customerName: r.customerName, division: r.division,
                salesOffice: r.salesOffice, soName: r.soName, region: r.region,
                sgCode: r.sgCode, salesPerson: r.salesPerson,
                documentType: r.documentType, documentNumber: r.documentNumber,
                documentDate: fmtDate(r.documentDate), postingDate: fmtDate(r.postingDate),
                specialGL: r.specialGL,
                creditDays: (r.creditDays === null || r.creditDays === undefined) ? '' : String(r.creditDays),
                dueDate: fmtDate(r.dueDate), amount: fmtMoney(r.amount),
                osDueText: (r.osDueDays === null || r.osDueDays === undefined) ? '' : String(r.osDueDays),
                osDueClass: (r.osDueDays > 0) ? 'dbt-os dbt-os-over' : 'dbt-os dbt-os-ok',
                bucketCells
            };
        });
    }

    handleCodeInput(e) { this.codeInput = e.target.value; }
    handleNameInput(e) { this.nameInput = e.target.value; }
    handleSearch() {
        this.appliedCode = this.codeInput; this.appliedName = this.nameInput;
        this.appliedRegion = this.selectedRegion; this.appliedBranch = this.selectedBranch;
        this.pageNumber = 1; this.loadData();
    }
    handleClear() {
        this.codeInput = ''; this.nameInput = '';
        this.appliedCode = ''; this.appliedName = '';
        this.selectedRegion = ''; this.selectedBranch = '';
        this.appliedRegion = ''; this.appliedBranch = '';
        this.regionQuery = ''; this.branchQuery = '';
        this.closeDropdowns();
        this.pageNumber = 1;
        // reset the visible text of the two search inputs
        this.template.querySelectorAll('lightning-input').forEach((el) => {
            if (el.type === 'search') { el.value = ''; }
        });
        this.loadData();
    }

    // ---- searchable Region / Branch dropdowns ----
    get filteredRegionOptions() {
        const q = (this.regionQuery || '').toLowerCase();
        return this.regionOptions
            .filter((o) => o.label.toLowerCase().includes(q))
            .map((o) => ({ ...o, itemClass: o.value === this.selectedRegion ? 'dbt-dd-item dbt-dd-item-sel' : 'dbt-dd-item' }));
    }
    get filteredBranchOptions() {
        const q = (this.branchQuery || '').toLowerCase();
        return this.branchOptions
            .filter((o) => o.label.toLowerCase().includes(q))
            .map((o) => ({ ...o, itemClass: o.value === this.selectedBranch ? 'dbt-dd-item dbt-dd-item-sel' : 'dbt-dd-item' }));
    }
    get regionButtonLabel() { return this.selectedRegion || 'All Regions'; }
    get branchButtonLabel() { return this.selectedBranch || 'All Branches'; }
    get regionBtnClass() { return this.selectedRegion ? 'dbt-dd-btn dbt-dd-btn-active' : 'dbt-dd-btn'; }
    get branchBtnClass() { return this.selectedBranch ? 'dbt-dd-btn dbt-dd-btn-active' : 'dbt-dd-btn'; }
    get regionEmpty() { return this.filteredRegionOptions.length === 0; }
    get branchEmpty() { return this.filteredBranchOptions.length === 0; }

    toggleRegion(e) {
        if (e) { e.stopPropagation(); }
        this.branchOpen = false; this.regionQuery = '';
        this.regionOpen = !this.regionOpen;
    }
    toggleBranch(e) {
        if (e) { e.stopPropagation(); }
        this.regionOpen = false; this.branchQuery = '';
        this.branchOpen = !this.branchOpen;
    }
    handleRegionSearch(e) { this.regionQuery = e.target.value; }
    handleBranchSearch(e) { this.branchQuery = e.target.value; }
    selectRegion(e) {
        e.stopPropagation();
        this.selectedRegion = e.currentTarget.dataset.value; this.appliedRegion = this.selectedRegion;
        this.closeDropdowns(); this.pageNumber = 1; this.loadData();
    }
    selectBranch(e) {
        e.stopPropagation();
        this.selectedBranch = e.currentTarget.dataset.value; this.appliedBranch = this.selectedBranch;
        this.closeDropdowns(); this.pageNumber = 1; this.loadData();
    }
    clearRegion(e) { if (e) { e.stopPropagation(); } this.selectedRegion = ''; this.appliedRegion = ''; this.closeDropdowns(); this.pageNumber = 1; this.loadData(); }
    clearBranch(e) { if (e) { e.stopPropagation(); } this.selectedBranch = ''; this.appliedBranch = ''; this.closeDropdowns(); this.pageNumber = 1; this.loadData(); }
    closeDropdowns() { this.regionOpen = false; this.branchOpen = false; }
    // Fires only for clicks that escaped the dropdown (inside clicks stopPropagation).
    handleOutsideClick() { if (this.regionOpen || this.branchOpen) { this.closeDropdowns(); } }
    // Swallow clicks inside the open panel so the window listener doesn't close it.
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

    get disableExport() { return this.isLoading || this.isExporting || this.totalInvoices === 0; }
    get exportLabel() { return this.isExporting ? 'Exporting…' : 'Export'; }

    async handleExport() {
        if (this.disableExport) { return; }
        this.isExporting = true;
        this.errorMessage = '';
        try {
            const PAGE = 200;
            let p = 1, all = [], labels = [], totalPages = 1;
            do {
                const res = await getDebtors({
                    customerCode: this.appliedCode, customerName: this.appliedName,
                    region: this.appliedRegion, branch: this.appliedBranch,
                    pageSize: PAGE, pageNumber: p
                });
                if (p === 1) { labels = res.bucketLabels || []; totalPages = res.totalPages || 1; }
                all = all.concat(res.rows || []);
                p += 1;
            } while (p <= totalPages);

            const fixedHeaders = ['S.No', 'C Code', 'Customer Name', 'Division', 'Branch',
                'Region', 'SG Code', 'Sales Person', 'Document Type', 'Document Number',
                'Document Date', 'Posting Date', 'Special G/L', 'Credit Days', 'Inv. Due Date', 'Amount'];
            const groups = [{
                label: 'Ageing · By Due Month', color: paletteColor(1),
                subHeaders: [...labels, 'O/s Due Days']
            }];

            const rows = all.map((r, idx) => {
                const ageing = labels.map((lbl) => xlNum(r.buckets ? r.buckets[lbl] : null));
                ageing.push((r.osDueDays === null || r.osDueDays === undefined) ? '' : r.osDueDays);
                return {
                    fixed: [
                        idx + 1, r.cCode, r.customerName, r.division, r.salesOffice,
                        r.region, r.sgCode, r.salesPerson, r.documentType, r.documentNumber,
                        fmtDate(r.documentDate), fmtDate(r.postingDate), r.specialGL,
                        (r.creditDays === null || r.creditDays === undefined) ? '' : r.creditDays,
                        fmtDate(r.dueDate), xlNum(r.amount)
                    ],
                    groups: [ageing]
                };
            });

            downloadReportExcel({ filename: 'Invoice_Debtors_Ageing', fixedHeaders, groups, rows });
        } catch (e) {
            this.errorMessage = 'Export failed: ' + reduceError(e);
        } finally {
            this.isExporting = false;
        }
    }

    get hasRows() { return !this.isLoading && this.rows.length > 0; }
    get showEmpty() { return !this.isLoading && !this.errorMessage && this.rows.length === 0; }
    get disablePrev() { return this.isLoading || this.pageNumber <= 1; }
    get disableNext() { return this.isLoading || this.pageNumber >= this.totalPages; }
    get showPagination() { return this.totalInvoices > 0; }
    get bucketGroupColspan() { return this.bucketColumns.length + 1; }
    get pageInfo() {
        if (this.totalInvoices === 0) { return 'No invoices'; }
        const from = (this.pageNumber - 1) * this.pageSize + 1;
        const to = Math.min(this.pageNumber * this.pageSize, this.totalInvoices);
        return `Showing ${from}–${to} of ${this.totalInvoices.toLocaleString('en-IN')} invoices`;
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
function num(v) { return v === null || v === undefined || v === '' ? 0 : Number(v); }
function fmtMoney(v) { if (v === null || v === undefined || v === '') { return '0.00'; } return Number(v).toLocaleString('en-IN', { minimumFractionDigits: 2, maximumFractionDigits: 2 }); }
function fmtBlank(v) { if (v === null || v === undefined || v === '' || Number(v) === 0) { return ''; } return Number(v).toLocaleString('en-IN', { minimumFractionDigits: 2, maximumFractionDigits: 2 }); }
function xlNum(v) { if (v === null || v === undefined || v === '' || Number(v) === 0) { return ''; } return Number(v).toFixed(2); }
function fmtDate(v) {
    if (!v) { return ''; }
    const parts = String(v).substring(0, 10).split('-');
    if (parts.length !== 3) { return String(v); }
    return `${parts[2]}/${parts[1]}/${parts[0]}`;
}
function pct(part, whole) { if (!whole) { return '0.0%'; } return `${((part / whole) * 100).toFixed(1)}%`; }
function bktColor(i, total) {
    // recent (0) -> green, oldest (total-1) -> purple/red
    const palette = ['dbt-bc0', 'dbt-bc1', 'dbt-bc2', 'dbt-bc3', 'dbt-bc4', 'dbt-bc5', 'dbt-bc6', 'dbt-bc7'];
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