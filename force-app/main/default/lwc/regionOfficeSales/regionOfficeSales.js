import { LightningElement, track } from 'lwc';
import getRegionSales from '@salesforce/apex/RegionOfficeSalesController.getRegionSales';
import { downloadReportExcel, paletteColor, fmtLac } from 'c/excelExport';

const SUBCOLS = [
    { key: 'orderValue', label: 'Order Value', hint: 'Σ Sales Indent Amount With Discount & Tax' },
    { key: 'netSales', label: 'Invoiced Value', hint: 'Σ ILI (Amount − Discount + SGST + CGST + IGST + Cess)' }
];

export default class RegionOfficeSales extends LightningElement {
    @track rows = [];
    @track divisionColumns = [];
    @track summaryCards = [];
    @track fyOptions = [];
    @track monthOptions = [];
    @track buOptions = [];
    totalSubHeaders = SUBCOLS.map((s) => ({ key: `T-${s.key}`, label: s.label, hint: 'All divisions' }));

    selectedFiscalYearId = '';
    selectedMonth = '';
    selectedBusinessUnit = '';
    fyName = '';
    isLoading = false;
    isExporting = false;
    errorMessage = '';

    connectedCallback() { this.loadData(); }

    get disableExport() { return this.isLoading || this.isExporting || this.rows.length === 0; }
    get exportLabel() { return this.isExporting ? 'Exporting…' : 'Export'; }

    async handleExport() {
        this.isExporting = true;
        this.errorMessage = '';
        try {
            // This report is not paginated — one call returns all rows for the current filters.
            const res = await getRegionSales({ fiscalYearId: this.selectedFiscalYearId, monthName: this.selectedMonth, businessUnit: this.selectedBusinessUnit });
            const codes = res.divisionCodes || [];
            const subLabels = SUBCOLS.map((s) => s.label);

            const fixedHeaders = ['S.No', 'Region', 'Branch', 'City'];
            const groups = [
                { label: 'TOTAL', color: '#c8951e', subHeaders: subLabels },
                ...codes.map((c, i) => ({ label: `Division ${c}`, color: paletteColor(i), subHeaders: subLabels }))
            ];

            const subVals = (cell) => {
                if (!cell) { return ['', '']; }
                return [num2(cell.orderValue), num2(cell.netSales)];
            };

            const rows = (res.rows || []).map((r, idx) => {
                const cells = r.cells || {};
                return {
                    fixed: [idx + 1, r.region, r.salesOffice, r.city],
                    groups: [
                        [num2(r.totalOrderValue), num2(r.totalNetSales)],
                        ...codes.map((c) => subVals(cells[c]))
                    ]
                };
            });

            downloadReportExcel({
                filename: `Region_Office_Sales_${this.selectedMonth || ''}`,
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

    loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        getRegionSales({ fiscalYearId: this.selectedFiscalYearId, monthName: this.selectedMonth, businessUnit: this.selectedBusinessUnit })
            .then((res) => { this.applyResponse(res); this.isLoading = false; })
            .catch((error) => {
                this.errorMessage = reduceError(error);
                this.rows = []; this.divisionColumns = []; this.summaryCards = [];
                this.isLoading = false;
            });
    }

    applyResponse(res) {
        this.selectedFiscalYearId = res.selectedFiscalYearId || '';
        this.selectedMonth = res.selectedMonth || '';
        this.selectedBusinessUnit = res.selectedBusinessUnit || '';
        this.fyName = res.selectedFiscalYearName || '';
        this.fyOptions = (res.fiscalYears || []).map((o) => ({ label: o.label, value: o.value }));
        this.monthOptions = (res.months || []).map((o) => ({ label: o.label, value: o.value }));
        this.buOptions = [{ label: 'All Business Units', value: '' },
            ...(res.businessUnits || []).map((o) => ({ label: o.label, value: o.value }))];

        this.summaryCards = [
            { key: 'ov', label: 'Total Order Value', value: `₹ ${fmtLac(res.grandOrderValue)}`, hint: 'Σ Sales Indent Amount With Discount & Tax', icon: 'utility:cart', cls: 'ros-kpi ros-kpi-ov' },
            { key: 'ns', label: 'Total Invoiced Value', value: `₹ ${fmtLac(res.grandNetSales)}`, hint: 'Σ ILI (Amount − Discount + SGST + CGST + IGST + Cess)', icon: 'utility:moneybag', cls: 'ros-kpi ros-kpi-ns' },
            { key: 'rg', label: 'Regions', value: `${res.regionCount || 0}`, hint: 'With sales', icon: 'utility:world', cls: 'ros-kpi ros-kpi-rg' },
            { key: 'of', label: 'Branches', value: `${res.officeCount || 0}`, hint: 'Distinct region × branch', icon: 'utility:company', cls: 'ros-kpi ros-kpi-of' }
        ];

        const codes = res.divisionCodes || [];
        this.divisionColumns = codes.map((code, idx) => {
            const p = idx % 6;
            return {
                code, label: `Division ${code}`,
                groupClass: `ros-div-group ros-div-c${p}`,
                subClass: `ros-th-sub ros-sub-c${p}`,
                subHeaders: SUBCOLS.map((s) => ({ key: `${code}-${s.key}`, label: s.label, hint: s.hint }))
            };
        });

        this.rows = (res.rows || []).map((r, idx) => {
            const cells = r.cells || {};
            const flat = [];
            flat.push(
                { key: `${idx}-T-ov`, value: fmtLac(r.totalOrderValue), cls: 'ros-num ros-total-cell' },
                { key: `${idx}-T-ns`, value: fmtLac(r.totalNetSales), cls: 'ros-num ros-total-cell' }
            );
            codes.forEach((code) => {
                const c = cells[code];
                flat.push(
                    { key: `${idx}-${code}-ov`, value: c ? fmtLac(c.orderValue) : '', cls: 'ros-num' },
                    { key: `${idx}-${code}-ns`, value: c ? fmtLac(c.netSales) : '', cls: 'ros-num' }
                );
            });
            let rowCls = 'ros-body-row';
            if (r.rowType === 'subtotal') { rowCls = 'ros-body-row ros-subtotal'; }
            if (r.rowType === 'grand') { rowCls = 'ros-body-row ros-grand'; }
            return { key: `${idx}-${r.region}-${r.salesOffice}-${r.city || ''}`, region: r.region, salesOffice: r.salesOffice, city: r.city, rowCls, flatCells: flat };
        });
    }

    handleFyChange(e) { this.selectedFiscalYearId = e.detail.value; this.loadData(); }
    handleMonthChange(e) { this.selectedMonth = e.detail.value; this.loadData(); }
    handleBuChange(e) { this.selectedBusinessUnit = e.detail.value; this.loadData(); }
    handleRefresh() { this.loadData(); }
    handleClear() {
        // reset to defaults: server picks current FY + current month, All business units
        this.selectedFiscalYearId = '';
        this.selectedMonth = '';
        this.selectedBusinessUnit = '';
        this.loadData();
    }

    get headerTitle() { return this.fyName ? `Region & Office Sales · ${this.selectedMonth} · ${this.fyName}` : 'Region & Office Sales'; }
    get hasRows() { return !this.isLoading && this.rows.length > 0; }
    get showEmpty() { return !this.isLoading && !this.errorMessage && this.rows.length === 0; }
}

function num2(v) {
    if (v === null || v === undefined || v === '') { return ''; }
    return Number(v).toFixed(2);
}
function reduceError(error) {
    if (Array.isArray(error && error.body)) { return error.body.map((e) => e.message).join(', '); }
    if (error && error.body && error.body.message) { return error.body.message; }
    if (error && error.message) { return error.message; }
    return 'Unexpected error loading the report.';
}