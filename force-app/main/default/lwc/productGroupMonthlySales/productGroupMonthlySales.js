import { LightningElement, track } from 'lwc';
import getReport from '@salesforce/apex/ProductGroupMonthlySalesController.getReport';
import { downloadReportExcel, paletteColor, fmtLac } from 'c/excelExport';

export default class ProductGroupMonthlySales extends LightningElement {
    @track rows = [];
    @track totalRow = null;
    @track monthColumns = [];
    @track summaryCards = [];
    @track yearOptions = [];
    @track buOptions = [];
    @track regionOptions = [];

    selectedReportYear = '';
    selectedBaselineYear = '';
    selectedBU = 'All';
    selectedRegion = 'All';
    isLoading = false;
    isExporting = false;
    errorMessage = '';

    connectedCallback() { this.loadData(); }

    loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        getReport({ reportYearStr: this.selectedReportYear, baselineYearStr: this.selectedBaselineYear,
            businessUnit: this.selectedBU, region: this.selectedRegion })
            .then((res) => { this.applyResponse(res); this.isLoading = false; })
            .catch((error) => {
                this.errorMessage = reduceError(error);
                this.rows = []; this.totalRow = null; this.monthColumns = []; this.summaryCards = [];
                this.isLoading = false;
            });
    }

    applyResponse(res) {
        this.selectedReportYear = res.selectedReportYear || '';
        this.selectedBaselineYear = res.selectedBaselineYear || '';
        this.selectedBU = res.selectedBusinessUnit || 'All';
        this.selectedRegion = res.selectedRegion || 'All';
        this.yearOptions = (res.years || []).map((o) => ({ label: o.label, value: o.value }));
        this.buOptions = (res.businessUnits || []).map((o) => ({ label: o.label, value: o.value }));
        this.regionOptions = (res.regions || []).map((o) => ({ label: o.label, value: o.value }));
        this.monthColumns = (res.monthLabels || []).map((lbl, i) => ({
            keyLbl: `m-${i}-l`, keyA: `m-${i}-a`, keyB: `m-${i}-b`,
            label: lbl,
            lblCls: `pgm-mlbl pgm-m${i}`,
            aHeadCls: `pgm-msub pgm-msub-a pgm-m${i}`,
            bHeadCls: `pgm-msub pgm-msub-b pgm-m${i}`
        }));

        this.rows = (res.rows || []).map((r, idx) => this.mapRow(r, idx, false));
        this.totalRow = res.totalRow ? this.mapRow(res.totalRow, 'T', true) : null;

        const tot = res.totalRow || {};
        this.summaryCards = [
            { key: 'n', label: 'Invoiced Value without Tax', value: `₹ ${fmtLac(tot.total)}`, hint: `Amount − Discount · ${this.selectedReportYear}`, icon: 'utility:moneybag', cls: 'pgm-kpi pgm-kpi-n' },
            { key: 'gr', label: 'Invoiced Value with Tax', value: `₹ ${fmtLac(tot.grossValue)}`, hint: 'Incl. GST + cess', icon: 'utility:priority', cls: 'pgm-kpi pgm-kpi-gr' },
            { key: 'a', label: 'Monthly Avg', value: `₹ ${fmtLac(tot.yearAvg)}`, hint: 'Net ÷ 12', icon: 'utility:chart', cls: 'pgm-kpi pgm-kpi-a' },
            { key: 'g', label: 'Growth vs Baseline', value: fmtPct(tot.growthPct), hint: `vs ${this.selectedBaselineYear} avg`, icon: 'utility:trending', cls: `pgm-kpi ${num(tot.growthPct) < 0 ? 'pgm-kpi-down' : 'pgm-kpi-g'}` }
        ];
    }

    mapRow(r, idx, isTotal) {
        return {
            key: `${idx}-${r.productGroup}`,
            productGroup: r.productGroup,
            baseAvg: fmtLac(r.baseAvg),
            months: (r.months || []).map((c, i) => ({
                keyN: `${idx}-${i}-n`,
                keyG: `${idx}-${i}-g`,
                net: fmtLac(c.netSales),
                gross: fmtLac(c.grossValue),
                netCls: `pgm-num pgm-mcell-a pgm-m${i}${Number(c.netSales) > 0 ? ' pgm-has' : ''}`,
                grossCls: `pgm-num pgm-mcell-b pgm-m${i}${Number(c.grossValue) > 0 ? ' pgm-has' : ''}`
            })),
            total: fmtLac(r.total),
            grossValue: fmtLac(r.grossValue),
            yearAvg: fmtLac(r.yearAvg),
            growth: fmtPct(r.growthPct),
            growthClass: growthClass(r.growthPct),
            isPill: r.growthPct !== null && r.growthPct !== undefined,
            rowClass: isTotal ? 'pgm-body-row pgm-total-row' : 'pgm-body-row'
        };
    }

    handleReportYearChange(e) { this.selectedReportYear = e.detail.value; this.loadData(); }
    handleBaselineYearChange(e) { this.selectedBaselineYear = e.detail.value; this.loadData(); }
    handleBUChange(e) { this.selectedBU = e.detail.value; this.selectedRegion = 'All'; this.loadData(); }
    handleRegionChange(e) { this.selectedRegion = e.detail.value; this.loadData(); }
    handleRefresh() { this.loadData(); }

    get disableExport() { return this.isLoading || this.isExporting || this.rows.length === 0; }
    get exportLabel() { return this.isExporting ? 'Exporting…' : 'Export'; }

    async handleExport() {
        if (this.disableExport) { return; }
        this.isExporting = true;
        try {
            // Report is not paginated: one call returns every row for the current filters.
            const res = await getReport({
                reportYearStr: this.selectedReportYear,
                baselineYearStr: this.selectedBaselineYear,
                businessUnit: this.selectedBU,
                region: this.selectedRegion
            });
            const all = res.rows || [];
            const monthLabels = res.monthLabels || this.monthColumns.map((m) => m.label);
            const baseHeader = `${res.selectedBaselineYear || this.selectedBaselineYear} Avg`;

            // Header bands mirror the on-screen table:
            // Baseline | one band per month (w/o Tax, w/ Tax) | Summary.
            const groups = [
                { label: 'Baseline', color: '#868e96', subHeaders: [baseHeader] },
                ...monthLabels.map((lbl, i) => ({
                    label: lbl, color: paletteColor(i), subHeaders: ['w/o Tax', 'w/ Tax']
                })),
                { label: 'Summary', color: '#c8951e', subHeaders: [
                    'Invoiced Value without Tax', 'Invoiced Value with Tax', 'Monthly Avg', 'Growth %'
                ] }
            ];

            const buildRow = (r, sno) => ({
                fixed: [sno, r.productGroup],
                groups: [
                    [n2(r.baseAvg)],
                    ...(r.months || []).map((c) => [n2(c.netSales), n2(c.grossValue)]),
                    [n2(r.total), n2(r.grossValue), n2(r.yearAvg), pct2(r.growthPct)]
                ]
            });

            const rows = all.map((r, idx) => buildRow(r, idx + 1));
            if (res.totalRow) { rows.push(buildRow(res.totalRow, '')); }

            downloadReportExcel({
                filename: `Product_Group_Monthly_${res.selectedReportYear || this.selectedReportYear || ''}`,
                fixedHeaders: ['S.No', 'Product Groups'],
                groups,
                rows
            });
        } catch (e) {
            this.errorMessage = 'Export failed: ' + reduceError(e);
        } finally {
            this.isExporting = false;
        }
    }

    get hasRows() { return !this.isLoading && this.rows.length > 0; }
    get showEmpty() { return !this.isLoading && !this.errorMessage && this.rows.length === 0; }
    get buLabel() {
        if (this.selectedBU === 'I&I') { return 'I & I'; }
        if (this.selectedBU === 'R&I') { return 'R & I'; }
        return 'All Business Units';
    }
    get regionLabel() { return this.selectedRegion === 'All' ? 'TOTAL — ALL REGIONS' : this.selectedRegion.toUpperCase(); }
    get scopeTitle() { return `${this.buLabel}  ·  ${this.regionLabel}`; }
    get baseLabel() { return `${this.selectedBaselineYear} Avg`; }
    get monthColspan() { return this.monthColumns.length * 2; }
}

function num(v) { return v === null || v === undefined || v === '' ? 0 : Number(v); }
function n2(v) { return (v === null || v === undefined || v === '' ? 0 : Number(v)).toFixed(2); }
function pct2(v) { return (v === null || v === undefined || v === '') ? '' : Number(v).toFixed(2); }
function fmtPct(v) { if (v === null || v === undefined || v === '') { return '—'; } return `${Number(v).toFixed(2)}%`; }
function growthClass(v) {
    if (v === null || v === undefined || v === '') { return 'pgm-pill pgm-pill-na'; }
    return Number(v) < 0 ? 'pgm-pill pgm-pill-neg' : 'pgm-pill pgm-pill-pos';
}
function reduceError(error) {
    if (Array.isArray(error && error.body)) { return error.body.map((e) => e.message).join(', '); }
    if (error && error.body && error.body.message) { return error.body.message; }
    if (error && error.message) { return error.message; }
    return 'Unexpected error loading the report.';
}