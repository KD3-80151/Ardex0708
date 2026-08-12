import { LightningElement, track } from 'lwc';
import getPerformance from '@salesforce/apex/EmployeePerformanceController.getPerformance';
import { downloadReportExcel, paletteColor, fmtLac } from 'c/excelExport';

const PAGE_SIZE_OPTIONS = [
    { label: '10', value: 10 }, { label: '25', value: 25 },
    { label: '50', value: 50 }, { label: '100', value: 100 }
];

export default class EmployeePerformance extends LightningElement {
    @track rows = [];
    @track monthColumns = [];
    @track divisionGroups = [];
    @track summaryCards = [];
    @track yearOptions = [];
    pageSizeOptions = PAGE_SIZE_OPTIONS;

    selectedReportYear = '';
    selectedBaselineYear = '';
    nameInput = '';
    appliedName = '';
    pageSize = 25;
    pageNumber = 1;
    goToValue = '';
    divGroupColspan = 13;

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

    totalEmployees = 0;
    totalPages = 0;
    isLoading = false;
    isExporting = false;
    errorMessage = '';

    connectedCallback() {
        this._outside = this.handleOutsideClick.bind(this);
        window.addEventListener('click', this._outside);
        this.loadData();
    }
    disconnectedCallback() { window.removeEventListener('click', this._outside); }

    loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        getPerformance({ reportYearStr: this.selectedReportYear, baselineYearStr: this.selectedBaselineYear,
            salespersonName: this.appliedName, region: this.appliedRegion, branch: this.appliedBranch,
            pageSize: this.pageSize, pageNumber: this.pageNumber })
            .then((res) => { this.applyResponse(res); this.isLoading = false; })
            .catch((error) => {
                this.errorMessage = reduceError(error);
                this.rows = []; this.monthColumns = []; this.divisionGroups = []; this.summaryCards = [];
                this.totalEmployees = 0; this.totalPages = 0; this.isLoading = false;
            });
    }

    applyResponse(res) {
        this.totalEmployees = res.totalEmployees || 0;
        this.totalPages = res.totalPages || 0;
        this.pageNumber = res.pageNumber || 1;
        this.selectedReportYear = res.selectedReportYear || '';
        this.selectedBaselineYear = res.selectedBaselineYear || '';
        this.selectedRegion = res.selectedRegion || '';
        this.selectedBranch = res.selectedBranch || '';
        this.yearOptions = (res.years || []).map((o) => ({ label: o.label, value: o.value }));
        this.regionOptions = (res.regions || []).map((o) => ({ label: o.label, value: o.value }));
        this.branchOptions = (res.branches || []).map((o) => ({ label: o.label, value: o.value }));

        const months = res.monthLabels || [];
        const codes = res.divisionCodes || [];
        const baseYear = res.selectedBaselineYear || '';
        this.monthColumns = months.map((lbl, i) => ({ key: `m-${i}`, label: lbl }));
        this.divGroupColspan = months.length + 1;
        this.divisionGroups = codes.map((code, gi) => ({
            key: `d-${code}`,
            label: `Division ${code} · Actual Sales`,
            groupClass: `ep-div-group ep-div-c${gi % 6}`,
            subHeaders: [
                { key: `d-${code}-base`, label: `${baseYear} Avg (${code})`, cls: 'ep-base-head' },
                ...months.map((m, mi) => ({ key: `d-${code}-m${mi}`, label: m, cls: `ep-num-head ep-h${gi % 6}` }))
            ]
        }));

        this.summaryCards = [
            { key: 'b', label: 'Total Budget', value: `₹ ${fmtLac(res.totalBudget)}`, hint: `All divisions · ${res.selectedReportYear || ''}`, icon: 'utility:target', cls: 'ep-kpi ep-kpi-b' },
            { key: 'a', label: 'Total Actuals', value: `₹ ${fmtLac(res.totalActuals)}`, hint: 'Invoiced Value · Σ ILI (Amount − Discount) · net of GST', icon: 'utility:moneybag', cls: 'ep-kpi ep-kpi-a' },
            { key: 'ac', label: 'Overall Achieved', value: fmtPct(res.overallAchieved), hint: 'Actuals ÷ Budget', icon: 'utility:trending', cls: `ep-kpi ${num(res.overallAchieved) >= 100 ? 'ep-kpi-good' : 'ep-kpi-ac'}` },
            { key: 'e', label: 'Employees', value: `${res.totalEmployees || 0}`, hint: 'With targets / sales', icon: 'utility:user', cls: 'ep-kpi ep-kpi-e' }
        ];

        const offset = ((res.pageNumber || 1) - 1) * (res.pageSize || this.pageSize);
        this.rows = (res.rows || []).map((r, idx) => {
            const flatCells = [];
            (r.divisions || []).forEach((blk, gi) => {
                flatCells.push({ key: `${idx}-${blk.code}-base`, value: fmtLac(blk.baseAvg), cls: 'ep-num ep-base' });
                (blk.months || []).forEach((v, mi) => {
                    flatCells.push({ key: `${idx}-${blk.code}-m${mi}`, value: fmtLac(v), cls: cellCls(v, `ep-c${gi % 6}`) });
                });
            });
            return {
                key: `${idx}-${r.empCode || r.employeeName || ''}`,
                serial: offset + idx + 1,
                employeeName: r.employeeName, empCode: r.empCode, region: r.region, branch: r.branch,
                sgCode: r.sgCode, sgName: r.sgName, segment: r.segment,
                budgetAvg: fmtLac(r.budgetAvg),
                flatCells,
                total: fmtLac(r.total), avgSalesPM: fmtLac(r.avgSalesPM),
                achieved: fmtPct(r.achievedPct), achClass: achClass(r.achievedPct),
                isPill: r.achievedPct !== null && r.achievedPct !== undefined
            };
        });
    }

    handleReportYearChange(e) { this.selectedReportYear = e.detail.value; this.pageNumber = 1; this.loadData(); }
    handleBaselineYearChange(e) { this.selectedBaselineYear = e.detail.value; this.pageNumber = 1; this.loadData(); }
    handleNameInput(e) { this.nameInput = e.target.value; }
    handleSearch() {
        this.appliedName = this.nameInput;
        this.appliedRegion = this.selectedRegion; this.appliedBranch = this.selectedBranch;
        this.pageNumber = 1; this.loadData();
    }
    handleClear() {
        this.nameInput = ''; this.appliedName = '';
        this.selectedRegion = ''; this.selectedBranch = '';
        this.appliedRegion = ''; this.appliedBranch = '';
        this.regionQuery = ''; this.branchQuery = '';
        this.closeDropdowns();
        this.pageNumber = 1;
        this.template.querySelectorAll('lightning-input').forEach((el) => {
            if (el.type === 'search') { el.value = ''; }
        });
        this.loadData();
    }
    handleRefresh() { this.loadData(); }

    // ---- Region / Branch searchable dropdowns ----
    get filteredRegionOptions() { return this._filter(this.regionOptions, this.regionQuery, this.selectedRegion); }
    get filteredBranchOptions() { return this._filter(this.branchOptions, this.branchQuery, this.selectedBranch); }
    _filter(options, query, selected) {
        const q = (query || '').toLowerCase();
        return options.filter((o) => o.label.toLowerCase().includes(q))
            .map((o) => ({ ...o, itemClass: o.value === selected ? 'ep-dd-item ep-dd-item-sel' : 'ep-dd-item' }));
    }
    get regionButtonLabel() { return this.selectedRegion || 'All Regions'; }
    get branchButtonLabel() { return this.selectedBranch || 'All Branches'; }
    get regionBtnClass() { return this.selectedRegion ? 'ep-dd-btn ep-dd-btn-active' : 'ep-dd-btn'; }
    get branchBtnClass() { return this.selectedBranch ? 'ep-dd-btn ep-dd-btn-active' : 'ep-dd-btn'; }
    get regionEmpty() { return this.filteredRegionOptions.length === 0; }
    get branchEmpty() { return this.filteredBranchOptions.length === 0; }
    toggleRegion(e) { if (e) { e.stopPropagation(); } this.branchOpen = false; this.regionQuery = ''; this.regionOpen = !this.regionOpen; }
    toggleBranch(e) { if (e) { e.stopPropagation(); } this.regionOpen = false; this.branchQuery = ''; this.branchOpen = !this.branchOpen; }
    handleRegionSearch(e) { this.regionQuery = e.target.value; }
    handleBranchSearch(e) { this.branchQuery = e.target.value; }
    selectRegion(e) { e.stopPropagation(); this.selectedRegion = e.currentTarget.dataset.value; this.appliedRegion = this.selectedRegion; this.closeDropdowns(); this.pageNumber = 1; this.loadData(); }
    selectBranch(e) { e.stopPropagation(); this.selectedBranch = e.currentTarget.dataset.value; this.appliedBranch = this.selectedBranch; this.closeDropdowns(); this.pageNumber = 1; this.loadData(); }
    clearRegion(e) { if (e) { e.stopPropagation(); } this.selectedRegion = ''; this.appliedRegion = ''; this.closeDropdowns(); this.pageNumber = 1; this.loadData(); }
    clearBranch(e) { if (e) { e.stopPropagation(); } this.selectedBranch = ''; this.appliedBranch = ''; this.closeDropdowns(); this.pageNumber = 1; this.loadData(); }
    closeDropdowns() { this.regionOpen = false; this.branchOpen = false; }
    handleOutsideClick() { if (this.regionOpen || this.branchOpen) { this.closeDropdowns(); } }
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

    get disableExport() { return this.isLoading || this.isExporting || this.totalEmployees === 0; }
    get exportLabel() { return this.isExporting ? 'Exporting…' : 'Export'; }

    async handleExport() {
        if (this.disableExport) { return; }
        this.isExporting = true;
        this.errorMessage = '';
        try {
            const exportPageSize = 200;
            const filters = {
                reportYearStr: this.selectedReportYear, baselineYearStr: this.selectedBaselineYear,
                salespersonName: this.appliedName, region: this.appliedRegion, branch: this.appliedBranch
            };
            const first = await getPerformance({ ...filters, pageSize: exportPageSize, pageNumber: 1 });
            const totalPages = first.totalPages || 0;
            const months = first.monthLabels || [];
            const codes = first.divisionCodes || [];
            const reportYear = first.selectedReportYear || '';
            const baseYear = first.selectedBaselineYear || '';

            let allRows = first.rows || [];
            for (let p = 2; p <= totalPages; p++) {
                // eslint-disable-next-line no-await-in-loop
                const res = await getPerformance({ ...filters, pageSize: exportPageSize, pageNumber: p });
                allRows = allRows.concat(res.rows || []);
            }

            const budgetLabel = `${reportYear} Avg Budget`;
            const fixedHeaders = ['S.No.', 'Employee', 'Emp Code', 'Region', 'Branch',
                'SG Code', 'SG Name', 'Segment', budgetLabel];
            const groups = [
                ...codes.map((code, i) => ({
                    label: `Division ${code}`, color: paletteColor(i),
                    subHeaders: [`${baseYear} Avg (${code})`, ...months]
                })),
                { label: 'Total', color: '#c8951e', subHeaders: [`Total-${reportYear}`, 'Avg. Sales/PM', 'Achieved %'] }
            ];
            const rows = allRows.map((r, idx) => ({
                fixed: [idx + 1, r.employeeName || '', r.empCode || '', r.region || '', r.branch || '',
                    r.sgCode || '', r.sgName || '', r.segment || '', dec2(r.budgetAvg)],
                groups: [
                    ...(r.divisions || []).map((blk) => [dec2(blk.baseAvg), ...(blk.months || []).map(dec2)]),
                    [dec2(r.total), dec2(r.avgSalesPM), pct2(r.achievedPct)]
                ]
            }));

            downloadReportExcel({ filename: `Employee_Performance_${reportYear || ''}`, fixedHeaders, groups, rows });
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
    get showPagination() { return this.totalEmployees > 0; }
    get idGroupColspan() { return 9; }
    get budgetLabel() { return `${this.selectedReportYear} Avg Budget`; }
    get grandTotalLabel() { return `Total-${this.selectedReportYear}`; }
    get pageInfo() {
        if (this.totalEmployees === 0) { return 'No employees'; }
        const from = (this.pageNumber - 1) * this.pageSize + 1;
        const to = Math.min(this.pageNumber * this.pageSize, this.totalEmployees);
        return `Showing ${from}–${to} of ${this.totalEmployees.toLocaleString('en-IN')} employees`;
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
function fmtPct(v) { if (v === null || v === undefined || v === '') { return '—'; } return `${Number(v).toFixed(2)}%`; }
function dec2(v) { const n = (v === null || v === undefined || v === '') ? 0 : Number(v); return n.toFixed(2); }
function pct2(v) { if (v === null || v === undefined || v === '') { return '—'; } return `${Number(v).toFixed(2)}%`; }
function cellCls(v, base) { return `ep-num ${base}${Number(v) > 0 ? ' ep-has' : ''}`; }
function achClass(v) {
    if (v === null || v === undefined || v === '') { return 'ep-pill'; }
    const n = Number(v);
    if (n >= 100) { return 'ep-pill ep-pill-good'; }
    if (n >= 70) { return 'ep-pill ep-pill-mid'; }
    return 'ep-pill ep-pill-low';
}
function reduceError(error) {
    if (Array.isArray(error && error.body)) { return error.body.map((e) => e.message).join(', '); }
    if (error && error.body && error.body.message) { return error.body.message; }
    if (error && error.message) { return error.message; }
    return 'Unexpected error loading the report.';
}