/**
 * Shared Excel export for the Sales & Receivables reports.
 * Produces an HTML-table .xls (opens in Excel with real merged cells + colours),
 * with an optional grouped header band row above the sub-column header row.
 *
 * downloadReportExcel({
 *   filename,                       // without extension
 *   fixedHeaders: ['S.No', ...],    // left-hand columns (no group band)
 *   groups: [                       // one band per group; label '' => no band shown
 *     { label: 'TOTAL', color: '#c8951e', subHeaders: ['Invoiced','COGS','Margin %','Net Weight'] },
 *     ...
 *   ],
 *   rows: [
 *     { fixed: [1,'Jul-26', ...], groups: [ [v1,v2,v3,v4], [ ... ] ] }
 *   ]
 * })
 */

const DIV_COLORS = ['#2f9e44', '#7048e8', '#e8590c', '#1098ad', '#c2255c', '#4c6ef5', '#0ca678', '#f76707'];

function esc(v) {
    if (v === null || v === undefined) {
        return '';
    }
    return String(v).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
}

// exposed helper so callers can colour groups consistently
function paletteColor(index) {
    return DIV_COLORS[index % DIV_COLORS.length];
}

function downloadReportExcel(opts) {
    const fixedHeaders = opts.fixedHeaders || [];
    const groups = opts.groups || [];
    const rows = opts.rows || [];
    const showBand = groups.some((g) => g.label && String(g.label).trim() !== '');
    const tint = '#f4f0ff';

    // header row 1 — merged coloured group bands
    let h1 = '';
    if (showBand) {
        h1 = '<tr>';
        if (fixedHeaders.length) {
            h1 += `<th colspan="${fixedHeaders.length}" style="background:#3b3f6b;color:#fff"></th>`;
        }
        groups.forEach((g) => {
            const span = (g.subHeaders || []).length || 1;
            h1 += `<th colspan="${span}" style="background:${g.color};color:#fff;font-weight:bold;text-align:center">${esc(g.label)}</th>`;
        });
        h1 += '</tr>';
    }

    // header row 2 — fixed labels + sub-columns per group (tinted with group colour)
    let h2 = '<tr>';
    fixedHeaders.forEach((f) => { h2 += `<th style="background:#eef0f6;font-weight:bold">${esc(f)}</th>`; });
    groups.forEach((g) => {
        (g.subHeaders || []).forEach((s) => {
            h2 += `<th style="background:${tint};font-weight:bold;color:${g.color || '#333'}">${esc(s)}</th>`;
        });
    });
    h2 += '</tr>';

    // data rows
    let body = '';
    rows.forEach((r) => {
        let row = '<tr>';
        (r.fixed || []).forEach((v) => { row += `<td>${esc(v)}</td>`; });
        (r.groups || []).forEach((vals) => {
            (vals || []).forEach((v) => { row += `<td style="text-align:right">${esc(v)}</td>`; });
        });
        row += '</tr>';
        body += row;
    });

    const html =
        '<html xmlns:x="urn:schemas-microsoft-com:office:excel"><head><meta charset="utf-8">' +
        '<style>table{border-collapse:collapse}th,td{border:1px solid #c9c9c9;padding:3px 6px;font-family:Calibri,Arial;font-size:11px}</style>' +
        '</head><body>' +
        `<table>${h1}${h2}${body}</table></body></html>`;

    const a = document.createElement('a');
    a.href = `data:application/vnd.ms-excel;charset=utf-8,${encodeURIComponent(html)}`;
    a.download = `${opts.filename || 'report'}.xls`;
    a.target = '_self';
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
}

/**
 * Abbreviated Indian money format for on-screen display.
 * Input is RAW rupees. >= 1 Lakh -> "X.XX Lac"; >= 1 thousand -> "X.XX k";
 * otherwise the plain number (2 decimals). 0 -> "0". Negatives keep their sign.
 * Reports whose value is already in Lakhs must pass value * 100000.
 */
function fmtLac(v) {
    if (v === null || v === undefined || v === '') { return '0'; }
    const n = Number(v);
    if (Number.isNaN(n) || n === 0) { return '0'; }
    const abs = Math.abs(n);
    if (abs >= 100000) { return `${(n / 100000).toFixed(2)} Lac`; }
    if (abs >= 1000) { return `${(n / 1000).toFixed(2)} k`; }
    return n.toFixed(2);
}

export { downloadReportExcel, paletteColor, fmtLac };