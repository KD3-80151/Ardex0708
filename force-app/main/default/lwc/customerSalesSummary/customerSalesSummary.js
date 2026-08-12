import { LightningElement, track } from 'lwc';
import getCustomerSales from '@salesforce/apex/CustomerSalesSummaryController.getCustomerSales';
import { downloadReportExcel, fmtLac } from 'c/excelExport';

const PAGE_SIZE_OPTIONS = [
    { label: '10', value: 10 }, { label: '25', value: 25 },
    { label: '50', value: 50 }, { label: '100', value: 100 }
];

export default class CustomerSalesSummary extends LightningElement {
    @track rows = [];
    @track summaryCards = [];
    @track fyOptions = [];
    @track monthOptions = [];
    @track buOptions = [];
    pageSizeOptions = PAGE_SIZE_OPTIONS;

    selectedFiscalYearId = '';
    selectedMonth = '';
    selectedBusinessUnit = 'All';
    fyName = '';
    codeInput = '';
    nameInput = '';
    appliedCode = '';
    appliedName = '';
    pageSize = 25;
    pageNumber = 1;
    goToValue = '';

    totalCustomers = 0;
    totalPages = 0;
    isLoading = false;
    isExporting = false;
    errorMessage = '';

    connectedCallback() { this.loadData(); }

    loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        getCustomerSales({ fiscalYearId: this.selectedFiscalYearId, monthName: this.selectedMonth,
            customerCode: this.appliedCode, customerName: this.appliedName,
            businessUnit: this.selectedBusinessUnit,
            pageSize: this.pageSize, pageNumber: this.pageNumber })
            .then((res) => { this.applyResponse(res); this.isLoading = false; })
            .catch((error) => {
                this.errorMessage = reduceError(error);
                this.rows = []; this.summaryCards = [];
                this.totalCustomers = 0; this.totalPages = 0; this.isLoading = false;
            });
    }

    applyResponse(res) {
        this.totalCustomers = res.totalCustomers || 0;
        this.totalPages = res.totalPages || 0;
        this.pageNumber = res.pageNumber || 1;
        this.selectedFiscalYearId = res.selectedFiscalYearId || '';
        this.selectedMonth = res.selectedMonth || '';
        this.fyName = res.selectedFiscalYearName || '';
        this.fyOptions = (res.fiscalYears || []).map((o) => ({ label: o.label, value: o.value }));
        this.monthOptions = (res.months || []).map((o) => ({ label: o.label, value: o.value }));
        this.buOptions = (res.businessUnits || []).map((o) => ({ label: o.label, value: o.value }));
        this.selectedBusinessUnit = res.selectedBusinessUnit || 'All';

        this.summaryCards = [
            { key: 'ov', label: 'Total Sales Value', value: `₹ ${fmtLac(res.totalOrderValue)}`, hint: 'Σ Sales Indent Amount With Discount & Tax', icon: 'utility:cart', cls: 'css-kpi css-kpi-ov' },
            { key: 'ns', label: 'Total Invoiced Value', value: `₹ ${fmtLac(res.totalNetSales)}`, hint: 'Σ ILI (Amount − Discount) · net of GST', icon: 'utility:moneybag', cls: 'css-kpi css-kpi-ns' },
            { key: 'c', label: 'Customers', value: `${res.totalCustomers || 0}`, hint: 'With sales in period', icon: 'utility:groups', cls: 'css-kpi css-kpi-c' }
        ];

        const offset = ((res.pageNumber || 1) - 1) * (res.pageSize || this.pageSize);
        this.rows = (res.rows || []).map((r, idx) => ({
            key: `${idx}-${r.custCode || r.soldToParty || ''}`,
            serial: offset + idx + 1,
            soldToParty: r.soldToParty, custCode: r.custCode, businessUnit: r.businessUnit,
            branchName: r.branchName, regionName: r.regionName, salesPerson: r.salesPerson,
            orderValue: fmtLac(r.orderValue), netSales: fmtLac(r.netSales),
            netClass: (Number(r.netSales) < 0) ? 'css-num css-neg' : 'css-num',
            pendingOrder: fmtLac(r.pendingOrder),
            remainingCreditLimit: fmtLac(r.remainingCreditLimit)
        }));
    }

    handleFyChange(e) { this.selectedFiscalYearId = e.detail.value; this.pageNumber = 1; this.loadData(); }
    handleMonthChange(e) { this.selectedMonth = e.detail.value; this.pageNumber = 1; this.loadData(); }
    handleBuChange(e) { this.selectedBusinessUnit = e.detail.value; this.pageNumber = 1; this.loadData(); }
    handleCodeInput(e) { this.codeInput = e.target.value; }
    handleNameInput(e) { this.nameInput = e.target.value; }
    handleSearch() { this.appliedCode = this.codeInput; this.appliedName = this.nameInput; this.pageNumber = 1; this.loadData(); }
    handleClear() { this.codeInput = ''; this.nameInput = ''; this.appliedCode = ''; this.appliedName = ''; this.selectedBusinessUnit = 'All'; this.pageNumber = 1; this.loadData(); }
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
        if (this.isExporting) { return; }
        this.isExporting = true;
        this.errorMessage = '';
        try {
            const EXPORT_PAGE_SIZE = 200;
            const allRows = [];
            let pageNumber = 1;
            let totalPages = 1;
            do {
                // eslint-disable-next-line no-await-in-loop
                const res = await getCustomerSales({
                    fiscalYearId: this.selectedFiscalYearId, monthName: this.selectedMonth,
                    customerCode: this.appliedCode, customerName: this.appliedName,
                    businessUnit: this.selectedBusinessUnit,
                    pageSize: EXPORT_PAGE_SIZE, pageNumber });
                totalPages = res.totalPages || 1;
                (res.rows || []).forEach((r) => allRows.push(r));
                pageNumber += 1;
            } while (pageNumber <= totalPages);

            const fixedHeaders = ['S.No.', 'Sold-to party', 'Cust. Code', 'Business Unit', 'Branch Name', 'Region Name', 'Sales Persons Name'];
            const groups = [{
                label: '', color: '#3b3f6b',
                subHeaders: ['Sales Value', 'Invoiced Value', 'Pending Order Value', 'Pending Credit Limit']
            }];
            const rows = allRows.map((r, idx) => ({
                fixed: [idx + 1, r.soldToParty, r.custCode, r.businessUnit, r.branchName, r.regionName, r.salesPerson],
                groups: [[money(r.orderValue), money(r.netSales), money(r.pendingOrder), money(r.remainingCreditLimit)]]
            }));
            downloadReportExcel({
                filename: `Customer_Order_NetSales_${this.selectedMonth || ''}`,
                fixedHeaders, groups, rows
            });
        } catch (error) {
            this.errorMessage = reduceError(error);
        } finally {
            this.isExporting = false;
        }
    }

    get disableExport() { return this.isExporting || this.isLoading || this.totalCustomers === 0; }
    get exportLabel() { return this.isExporting ? 'Exporting…' : 'Export'; }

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

function money(v) {
    if (v === null || v === undefined || v === '') { return ''; }
    return Number(v).toFixed(2);
}
function reduceError(error) {
    if (Array.isArray(error && error.body)) { return error.body.map((e) => e.message).join(', '); }
    if (error && error.body && error.body.message) { return error.body.message; }
    if (error && error.message) { return error.message; }
    return 'Unexpected error loading the report.';
}