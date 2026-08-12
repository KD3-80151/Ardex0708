import { LightningElement, api, track } from 'lwc';
import processUpload from '@salesforce/apex/DataUploadController.processUpload';
import getExisting from '@salesforce/apex/DataUploadController.getExisting';

const CONFIG = {
    product: {
        title: 'Product Master Update',
        subtitle: 'Update product master data (matched by SKU code)',
        headers: ['Product SKU Code', 'Product Family', 'Tax %', 'Include as part of kit', 'Product is color'],
        templateName: 'Product_Master_Template',
        existingColumns: [
            { key: 'sku', label: 'SKU Code' }, { key: 'name', label: 'Product Name' },
            { key: 'family', label: 'Family' }, { key: 'tax', label: 'Tax %' },
            { key: 'kit', label: 'In Kit' }, { key: 'color', label: 'Is Color' }
        ]
    },
    cogs: {
        title: 'Invoice COGS Update',
        subtitle: 'Update COGS on invoice lines (matched by Invoice SAP Id + Line Item SAP Id)',
        headers: ['Invoice SAP Id', 'Invoice Line Item SAP Id', 'COGS Value'],
        templateName: 'Invoice_COGS_Template',
        existingColumns: [
            { key: 'invoiceSap', label: 'Invoice SAP Id' }, { key: 'iliSap', label: 'Line Item SAP Id' },
            { key: 'product', label: 'Product' }, { key: 'cogs', label: 'COGS' }
        ]
    },
    pending: {
        title: 'Outstanding Pending Amount Update',
        subtitle: 'Update pending amount (matched by Invoice SAP Id + Customer SAP code)',
        headers: ['Customer SAP code', 'Invoice SAP Id', 'Pending Amount'],
        templateName: 'Pending_Amount_Template',
        existingColumns: [
            { key: 'custCode', label: 'Customer SAP' }, { key: 'custName', label: 'Customer' },
            { key: 'invoiceSap', label: 'Invoice SAP Id' }, { key: 'amount', label: 'Invoice Amount' },
            { key: 'pending', label: 'Pending Amount' }
        ]
    },
    gst: {
        title: 'GST Upload for Invoices',
        subtitle: 'Update SGST / CGST / IGST / Cess on invoice lines (matched by SAP Line Item Id)',
        headers: ['SAP Line Item Id', 'SGST %', 'SGST Amount', 'CGST %', 'CGST Amount', 'IGST %', 'IGST Amount', 'Cess %', 'Cess Value'],
        templateName: 'Invoice_GST_Template',
        filterable: true,
        filterPlaceholder: 'Search SAP Line Item Id or Invoice #…',
        existingColumns: [
            { key: 'iliSap', label: 'SAP Line Item Id' }, { key: 'invoiceSap', label: 'Invoice SAP Id' },
            { key: 'product', label: 'Product' },
            { key: 'sgstP', label: 'SGST %' }, { key: 'sgstA', label: 'SGST Amt' },
            { key: 'cgstP', label: 'CGST %' }, { key: 'cgstA', label: 'CGST Amt' },
            { key: 'igstP', label: 'IGST %' }, { key: 'igstA', label: 'IGST Amt' },
            { key: 'cessP', label: 'Cess %' }, { key: 'cessV', label: 'Cess Value' }
        ]
    }
};
const RESULT_PAGE_SIZE = 10;

export default class DataUploadPanel extends LightningElement {
    _mode = 'product';
    @api get mode() { return this._mode; }
    set mode(v) {
        if (v && v !== this._mode) {
            this._mode = v;
            this.resetUpload();
            this.pageNumber = 1;
            this.filterText = '';
            this.loadExisting();
        } else if (v) { this._mode = v; }
    }
    filterText = '';
    get showFilter() { return this.cfg.filterable === true; }
    get filterPlaceholder() { return this.cfg.filterPlaceholder || 'Search…'; }

    parsedRows = [];               // data rows (no header) from the chosen file
    fileName = '';
    @track resultRowsAll = [];     // every validated row
    resultColumns = [];
    resultErrorCount = 0;
    resultPage = 1;
    isSaving = false;
    bannerType = '';               // 'success' | 'error' | 'info'
    bannerText = '';

    // existing records table
    @track existingRows = [];
    existingColumns = [];
    total = 0;
    totalPages = 0;
    pageNumber = 1;
    pageSize = 10;
    isLoadingExisting = false;

    connectedCallback() { this.loadExisting(); }

    get cfg() { return CONFIG[this._mode] || CONFIG.product; }
    get title() { return this.cfg.title; }
    get subtitle() { return this.cfg.subtitle; }
    get hasFile() { return this.parsedRows.length > 0; }
    get showResults() { return this.resultRowsAll.length > 0; }
    get showBanner() { return this.bannerType !== ''; }
    get bannerClass() {
        if (this.bannerType === 'success') { return 'du-banner du-banner-ok'; }
        if (this.bannerType === 'info') { return 'du-banner du-banner-info'; }
        return 'du-banner du-banner-err';
    }
    get bannerIcon() {
        if (this.bannerType === 'success') { return 'utility:success'; }
        if (this.bannerType === 'info') { return 'utility:info'; }
        return 'utility:error';
    }
    get fileHint() {
        return this.hasFile ? `${this.fileName} · ${this.parsedRows.length} data row(s)` : 'Drag & drop your .csv here, or click to browse';
    }
    get canSave() { return this.showResults && this.resultErrorCount === 0 && !this.isSaving; }
    get saveDisabled() { return !this.canSave; }
    get saveLabel() { return this.isSaving ? 'Saving…' : 'Save'; }

    // ---- result table pagination (client-side) ----
    get resultTotalPages() { return Math.max(1, Math.ceil(this.resultRowsAll.length / RESULT_PAGE_SIZE)); }
    get resultRowsPage() {
        const start = (this.resultPage - 1) * RESULT_PAGE_SIZE;
        return this.resultRowsAll.slice(start, start + RESULT_PAGE_SIZE);
    }
    get resultPageInfo() {
        const n = this.resultRowsAll.length;
        if (!n) { return ''; }
        const from = (this.resultPage - 1) * RESULT_PAGE_SIZE + 1;
        const to = Math.min(this.resultPage * RESULT_PAGE_SIZE, n);
        return `Showing ${from}–${to} of ${n}`;
    }
    get resultPages() { return pageWindow(this.resultPage, this.resultTotalPages); }
    get resultDisablePrev() { return this.resultPage <= 1; }
    get resultDisableNext() { return this.resultPage >= this.resultTotalPages; }
    goResultPage(e) { const p = parseInt(e.currentTarget.dataset.page, 10); if (p) { this.resultPage = p; } }
    goResultPrev() { if (this.resultPage > 1) { this.resultPage -= 1; } }
    goResultNext() { if (this.resultPage < this.resultTotalPages) { this.resultPage += 1; } }

    // ---- existing records pagination (server-side) ----
    get pageInfo() {
        if (this.total === 0) { return 'No records'; }
        const from = (this.pageNumber - 1) * this.pageSize + 1;
        const to = Math.min(this.pageNumber * this.pageSize, this.total);
        return `Showing ${from}–${to} of ${this.total}`;
    }
    get existingPages() { return pageWindow(this.pageNumber, this.totalPages); }
    get disablePrev() { return this.pageNumber <= 1 || this.isLoadingExisting; }
    get disableNext() { return this.pageNumber >= this.totalPages || this.isLoadingExisting; }

    loadExisting() {
        this.isLoadingExisting = true;
        this.existingColumns = this.cfg.existingColumns;
        getExisting({ mode: this._mode, pageSize: this.pageSize, pageNumber: this.pageNumber, filter: this.filterText })
            .then((res) => {
                this.total = res.total; this.totalPages = res.totalPages; this.pageNumber = res.pageNumber;
                this.existingRows = (res.rows || []).map((r, i) => ({
                    key: `${(res.pageNumber - 1) * res.pageSize + i + 1}`,
                    serial: (res.pageNumber - 1) * res.pageSize + i + 1,
                    cells: this.cfg.existingColumns.map((c) => ({ key: c.key, value: r[c.key] || '' }))
                }));
                this.isLoadingExisting = false;
            })
            .catch((e) => { this.isLoadingExisting = false; this.showError('Could not load existing records: ' + reduce(e)); });
    }
    handleFilter(e) { this.filterText = e.target.value; this.pageNumber = 1; this.loadExisting(); }
    clearFilter() { if (this.filterText) { this.filterText = ''; this.pageNumber = 1; this.loadExisting(); } }
    goPrev() { if (!this.disablePrev) { this.pageNumber -= 1; this.loadExisting(); } }
    goNext() { if (!this.disableNext) { this.pageNumber += 1; this.loadExisting(); } }
    goFirst() { if (this.pageNumber !== 1) { this.pageNumber = 1; this.loadExisting(); } }
    goLast() { if (this.pageNumber !== this.totalPages && this.totalPages > 0) { this.pageNumber = this.totalPages; this.loadExisting(); } }
    goPageNum(e) { const p = parseInt(e.currentTarget.dataset.page, 10); if (p && p !== this.pageNumber) { this.pageNumber = p; this.loadExisting(); } }

    // ---- file handling ----
    resetUpload() { this.parsedRows = []; this.fileName = ''; this.resultRowsAll = []; this.resultErrorCount = 0; this.resultPage = 1; this.bannerType = ''; this.bannerText = ''; }
    openFilePicker() { this.template.querySelector('.du-file-input').click(); }
    handleFileChange(event) { const f = event.target.files && event.target.files[0]; if (f) { this.readFile(f); } }
    handleDragOver(event) { event.preventDefault(); this.template.querySelector('.du-drop').classList.add('du-drop-over'); }
    handleDragLeave() { const el = this.template.querySelector('.du-drop'); if (el) { el.classList.remove('du-drop-over'); } }
    handleDrop(event) { event.preventDefault(); this.handleDragLeave(); const f = event.dataTransfer.files && event.dataTransfer.files[0]; if (f) { this.readFile(f); } }

    readFile(file) {
        if (!/\.csv$/i.test(file.name)) { this.showError('Please upload a .csv file'); return; }
        const reader = new FileReader();
        reader.onload = () => {
            const grid = parseCsv(reader.result);
            if (grid.length < 2) { this.showError('The file has no data rows'); return; }
            this.parsedRows = grid.slice(1).map((r) => r.map((c) => (c === null || c === undefined ? '' : String(c).trim())));
            this.fileName = file.name;
            this.validateNow();   // validate immediately on upload
        };
        reader.readAsText(file);
    }

    // ---- validate on upload (no commit) ----
    validateNow() {
        this.bannerType = '';
        processUpload({ mode: this._mode, rowsJson: JSON.stringify(this.parsedRows), doCommit: false })
            .then((res) => { this.applyResults(res, false); })
            .catch((e) => this.showError('Validation failed: ' + reduce(e)));
    }

    // ---- save (commit) ----
    handleSave() {
        if (!this.canSave) { return; }
        this.isSaving = true;
        processUpload({ mode: this._mode, rowsJson: JSON.stringify(this.parsedRows), doCommit: true })
            .then((res) => {
                this.isSaving = false;
                if (res.overallSuccess) {
                    this.bannerType = 'success';
                    this.bannerText = `${res.successCount} row(s) saved successfully.`;
                    this.parsedRows = []; this.fileName = ''; this.resultRowsAll = []; this.resultErrorCount = 0;
                    this.pageNumber = 1; this.loadExisting();
                } else {
                    this.applyResults(res, false);
                }
            })
            .catch((e) => { this.isSaving = false; this.showError('Save failed: ' + reduce(e)); });
    }

    applyResults(res) {
        this.resultColumns = this.cfg.headers;
        this.resultErrorCount = res.errorCount;
        this.resultPage = 1;
        this.resultRowsAll = (res.rows || []).map((r) => ({
            key: `r${r.rowNum}`, serial: r.rowNum, status: r.status, message: r.message,
            rowClass: r.status === 'error' ? 'du-row du-row-err' : 'du-row du-row-ok',
            badgeClass: r.status === 'error' ? 'du-badge du-badge-err' : 'du-badge du-badge-ok',
            badge: r.status === 'error' ? 'Error' : 'OK',
            cells: (r.values || []).map((v, i) => ({ key: `${r.rowNum}-${i}`, value: v }))
        }));
        if (res.overallSuccess) {
            this.bannerType = 'info';
            this.bannerText = `All ${res.successCount} row(s) are valid — review below and click Save to apply.`;
        } else {
            this.bannerType = 'error';
            this.bannerText = `${res.errorCount} of ${res.totalRows} row(s) have errors. Fix the highlighted rows and re-upload — Save stays disabled until all rows are valid.`;
        }
    }

    // ---- template: HEADERS ONLY ----
    handleDownloadTemplate() {
        const esc = (v) => {
            const s = v === null || v === undefined ? '' : String(v);
            return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
        };
        const csv = '﻿' + this.cfg.headers.map(esc).join(',') + '\r\n';
        const a = document.createElement('a');
        a.href = `data:text/csv;charset=utf-8,${encodeURIComponent(csv)}`;
        a.download = `${this.cfg.templateName}.csv`;
        a.target = '_self';
        document.body.appendChild(a); a.click(); document.body.removeChild(a);
    }

    showError(msg) { this.bannerType = 'error'; this.bannerText = msg; }
}

function pageWindow(current, totalPages) {
    const items = [];
    const item = (i) => ({ key: `p${i}`, num: i, isGap: false, cls: i === current ? 'du-page du-page-active' : 'du-page' });
    const gap = (k) => ({ key: k, isGap: true });
    if (totalPages <= 7) {
        for (let i = 1; i <= totalPages; i += 1) { items.push(item(i)); }
        return items;
    }
    items.push(item(1));
    if (current > 3) { items.push(gap('gL')); }
    for (let i = Math.max(2, current - 1); i <= Math.min(totalPages - 1, current + 1); i += 1) { items.push(item(i)); }
    if (current < totalPages - 2) { items.push(gap('gR')); }
    items.push(item(totalPages));
    return items;
}

function parseCsv(text) {
    const rows = [];
    let cur = [], field = '', inQ = false;
    for (let i = 0; i < text.length; i += 1) {
        const c = text[i];
        if (inQ) {
            if (c === '"') { if (text[i + 1] === '"') { field += '"'; i += 1; } else { inQ = false; } }
            else { field += c; }
        } else if (c === '"') { inQ = true; }
        else if (c === ',') { cur.push(field); field = ''; }
        else if (c === '\n') { cur.push(field); rows.push(cur); cur = []; field = ''; }
        else if (c !== '\r') { field += c; }
    }
    if (field.length || cur.length) { cur.push(field); rows.push(cur); }
    return rows.filter((r) => r.length && r.some((x) => String(x).trim() !== ''));
}

function reduce(error) {
    if (error && error.body && error.body.message) { return error.body.message; }
    if (error && error.message) { return error.message; }
    return 'Unexpected error';
}