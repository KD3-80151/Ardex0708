/**
 * ProductWiseMarginController
 * -----------------------------------------------------------------------------
 * Powers the "Product Wise Margins" report (productWiseMargins LWC).
 *
 * For one OR MORE selected calendar months (of a single year) it builds a
 * product-wise, division-code pivot. When multiple months are selected the
 * values are SUMMED per product across those months.
 *
 *   Fixed columns (per product):  Month | Material Code | Material Description |
 *                                 Product Category | Product Code
 *   Division group (per Division Code): Invoiced Value (Lakhs) | AEI COGS (Lakhs) |
 *                                 Margin % | Net Weight (MT)
 *
 * Derived values (per product per division):
 *   Invoiced Value (Lakhs) = SUM(Amount__c − Total_Discount__c) / 100000   (NET of GST)
 *   AEI COGS  (Lakhs)      = SUM(Invoice_Line_Item__c.AEI_COGS__c) / 100000 (line-level COGS)
 *   Margin %               = (Invoiced − COGS) / Invoiced * 100   (0 when Invoiced = 0)
 *   Net Weight (MT)        = SUM(Order_Product__r.Total_Weight_in_Tons__c)
 */
public with sharing class ProductWiseMarginController {

    private static final Decimal LAKH = 100000;
    private static final Set<String> EXCLUDED_STAGES = new Set<String>{
        'Discovery', 'Sampling', 'Pricing', 'Quote', 'Closed Lost'
    };
    private static final List<String> MONTHS = new List<String>{
        'Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'
    };

    // ---- Wrapper types returned to the LWC -------------------------------

    public class MarginResponse {
        @AuraEnabled public List<String> divisionCodes;
        @AuraEnabled public List<ProductRow> rows;
        @AuraEnabled public Integer totalProducts;
        @AuraEnabled public Integer pageNumber;
        @AuraEnabled public Integer pageSize;
        @AuraEnabled public Integer totalPages;
        @AuraEnabled public String monthLabel;
        @AuraEnabled public Summary summary;
    }

    public class Summary {
        @AuraEnabled public Decimal netSalesLakhs;
        @AuraEnabled public Decimal aeiCogsLakhs;
        @AuraEnabled public Decimal marginPercent;
        @AuraEnabled public Integer productsWithSales;
    }

    public class ProductRow {
        @AuraEnabled public String productId;
        @AuraEnabled public String monthLabel;
        @AuraEnabled public String materialCode;
        @AuraEnabled public String materialDescription;
        @AuraEnabled public String productCategory;
        @AuraEnabled public String productCode;
        @AuraEnabled public Map<String, DivisionCell> cells;
        @AuraEnabled public DivisionCell total;
    }

    public class DivisionCell {
        @AuraEnabled public Decimal netSalesLakhs;
        @AuraEnabled public Decimal aeiCogsLakhs;
        @AuraEnabled public Decimal marginPercent;
        @AuraEnabled public Decimal netWeightMT;
    }

    /**
     * @param yearStr    target calendar year, e.g. '2026' (defaults to current year).
     * @param months     list of month numbers to include (1..12), e.g. ['5','7'].
     *                   Values are summed across the selected months. Empty => current month.
     * @param productName optional Product Name / Code filter.
     * @param pageSize / pageNumber  pagination over the full product list.
     */
    @AuraEnabled(cacheable=true)
    public static MarginResponse getProductWiseMargins(String yearStr, List<String> months,
                                                       String productName,
                                                       Integer pageSize, Integer pageNumber) {
        return buildMargins(yearStr, months, productName, pageSize, pageNumber, false);
    }

    /**
     * Same report as above, but the invoiced value INCLUDES GST
     * (Amount − Discount + SGST + CGST + IGST + Cess). Powers the
     * "Product-wise Margin Report with Net Invoice Value" report.
     */
    @AuraEnabled(cacheable=true)
    public static MarginResponse getProductWiseMarginsGross(String yearStr, List<String> months,
                                                            String productName,
                                                            Integer pageSize, Integer pageNumber) {
        return buildMargins(yearStr, months, productName, pageSize, pageNumber, true);
    }

    private static MarginResponse buildMargins(String yearStr, List<String> months,
                                               String productName,
                                               Integer pageSize, Integer pageNumber, Boolean withGst) {
        Set<Id> scopeAccts = ReportVisibilityService.accountScopeOrThrow();
        Integer yr = String.isNotBlank(yearStr) ? Integer.valueOf(yearStr) : Date.today().year();
        Set<Integer> monthSet = new Set<Integer>();
        if (months != null) {
            for (String m : months) { if (String.isNotBlank(m)) monthSet.add(Integer.valueOf(m)); }
        }
        if (monthSet.isEmpty()) { monthSet.add(Date.today().month()); }
        List<Integer> monthInts = new List<Integer>(monthSet);

        if (pageSize == null || pageSize <= 0) { pageSize = 25; }
        if (pageSize > 200) { pageSize = 200; }
        if (pageNumber == null || pageNumber < 1) { pageNumber = 1; }
        String nameFilter = String.isBlank(productName) ? null : '%' + productName.trim() + '%';

        MarginResponse res = new MarginResponse();
        res.pageSize = pageSize;
        res.pageNumber = pageNumber;
        res.monthLabel = buildMonthLabel(monthInts, yr);
        res.divisionCodes = activeDivisionCodes();
        res.rows = new List<ProductRow>();
        res.totalProducts = 0;
        res.totalPages = 0;

        // ---- 1) count ALL products (optionally filtered) ----------------
        Integer total = (nameFilter == null)
            ? [SELECT COUNT() FROM Product2 WHERE IsActive = true]
            : [SELECT COUNT() FROM Product2 WHERE IsActive = true
                 AND (Name LIKE :nameFilter OR ProductCode LIKE :nameFilter)];
        res.totalProducts = total;
        res.totalPages = (Integer) Math.ceil((Decimal) total / pageSize);
        if (total == 0) { return res; }
        if (pageNumber > res.totalPages) { pageNumber = res.totalPages; res.pageNumber = pageNumber; }
        Integer offset = (pageNumber - 1) * pageSize;

        // ---- 2) page of products ----------------------------------------
        List<Product2> prods = (nameFilter == null)
            ? [SELECT Id, Name, ProductCode, Family FROM Product2 WHERE IsActive = true
                 ORDER BY Name NULLS LAST, Id LIMIT :pageSize OFFSET :offset]
            : [SELECT Id, Name, ProductCode, Family FROM Product2 WHERE IsActive = true
                 AND (Name LIKE :nameFilter OR ProductCode LIKE :nameFilter)
                 ORDER BY Name NULLS LAST, Id LIMIT :pageSize OFFSET :offset];

        Map<Id, ProductRow> rowByProduct = new Map<Id, ProductRow>();
        List<Id> pageProductIds = new List<Id>();
        for (Product2 p : prods) {
            pageProductIds.add(p.Id);
            rowByProduct.put(p.Id, newRow(p, res.monthLabel));
        }

        // ---- 3) invoiced (net), COGS, qty, weight per product per division ----
        String divQ =
            'SELECT Order_Product__r.Product2Id pid, ' +
                   'Invoice__r.Order__r.Opportunity.Division_Code__c divCode, ' +
                   'SUM(Amount__c) amt, SUM(Total_Discount__c) disc, ' +
                   'SUM(SGST_Amount__c) sgst, SUM(CGST_Amount__c) cgst, ' +
                   'SUM(IGST_Amount__c) igst, SUM(Cess_Value__c) cess, ' +
                   'SUM(AEI_COGS__c) cogs, ' +
                   'SUM(Order_Product__r.Total_Weight_in_Tons__c) wt ' +
            'FROM Invoice_Line_Item__c ' +
            'WHERE Order_Product__r.Product2Id IN :pageProductIds ' +
              'AND Invoice__r.Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES ' +
              'AND CALENDAR_YEAR(Invoice__r.Inv_Date__c) = :yr ' +
              'AND CALENDAR_MONTH(Invoice__r.Inv_Date__c) IN :monthInts' +
              (scopeAccts != null ? ' AND Invoice__r.Order__r.AccountId IN :scopeAccts' : '') +
            ' GROUP BY Order_Product__r.Product2Id, ' +
                     'Invoice__r.Order__r.Opportunity.Division_Code__c';
        for (AggregateResult ar : (List<AggregateResult>) Database.query(divQ)) {
            String divCode = (String) ar.get('divCode');
            if (divCode == null) { continue; }
            // Net of GST by default; add GST back for the gross ("Net Invoice Value") report.
            Decimal gst = withGst ? (nz(ar.get('sgst')) + nz(ar.get('cgst')) + nz(ar.get('igst')) + nz(ar.get('cess'))) : 0;
            Decimal netSales = nz(ar.get('amt')) - nz(ar.get('disc')) + gst;
            Decimal cogsRaw = nz(ar.get('cogs'));
            Decimal weight = nz(ar.get('wt'));

            DivisionCell cell = new DivisionCell();
            cell.netSalesLakhs = round2(netSales / LAKH);
            cell.aeiCogsLakhs = round2(cogsRaw / LAKH);
            cell.marginPercent = (netSales == 0) ? 0 : round2(((netSales - cogsRaw) / netSales) * 100);
            cell.netWeightMT = round2(weight);

            ProductRow row = rowByProduct.get((Id) ar.get('pid'));
            if (row != null) { row.cells.put(divCode, cell); }
        }

        // ---- 4) per-row TOTAL across divisions --------------------------
        for (ProductRow row : rowByProduct.values()) {
            if (row.cells.isEmpty()) { continue; }
            Decimal net = 0, cogs = 0, wt = 0;
            for (DivisionCell c : row.cells.values()) {
                net += nz(c.netSalesLakhs); cogs += nz(c.aeiCogsLakhs); wt += nz(c.netWeightMT);
            }
            DivisionCell tot = new DivisionCell();
            tot.netSalesLakhs = round2(net);
            tot.aeiCogsLakhs = round2(cogs);
            tot.marginPercent = (net == 0) ? 0 : round2(((net - cogs) / net) * 100);
            tot.netWeightMT = round2(wt);
            row.total = tot;
        }

        for (Product2 p : prods) { res.rows.add(rowByProduct.get(p.Id)); }
        res.summary = buildSummary(yr, monthInts, nameFilter, withGst, scopeAccts);
        return res;
    }

    /** Period-wide totals across every invoiced product (honours name filter). */
    private static Summary buildSummary(Integer yr, List<Integer> monthInts, String nameFilter, Boolean withGst, Set<Id> scopeAccts) {
        Summary s = new Summary();
        s.netSalesLakhs = 0; s.aeiCogsLakhs = 0; s.marginPercent = 0; s.productsWithSales = 0;

        String q =
            'SELECT Order_Product__r.Product2Id pid, SUM(Amount__c) amt, SUM(Total_Discount__c) disc, ' +
                   'SUM(SGST_Amount__c) sgst, SUM(CGST_Amount__c) cgst, SUM(IGST_Amount__c) igst, SUM(Cess_Value__c) cess, ' +
                   'SUM(AEI_COGS__c) cogs ' +
            'FROM Invoice_Line_Item__c ' +
            'WHERE Order_Product__r.Product2Id != null ' +
              'AND Invoice__r.Order__r.Opportunity.Division_Code__c != null ' +
              'AND Invoice__r.Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES ' +
              'AND CALENDAR_YEAR(Invoice__r.Inv_Date__c) = :yr ' +
              'AND CALENDAR_MONTH(Invoice__r.Inv_Date__c) IN :monthInts' +
              (nameFilter != null ? ' AND (Order_Product__r.Product2.Name LIKE :nameFilter'
                                     + ' OR Order_Product__r.Product2.ProductCode LIKE :nameFilter)' : '') +
              (scopeAccts != null ? ' AND Invoice__r.Order__r.AccountId IN :scopeAccts' : '') +
            ' GROUP BY Order_Product__r.Product2Id';
        List<AggregateResult> agg = (List<AggregateResult>) Database.query(q);
        if (agg.isEmpty()) { return s; }

        Decimal totalNet = 0, totalCogs = 0; Integer count = 0;
        for (AggregateResult ar : agg) {
            Decimal gst = withGst ? (nz(ar.get('sgst')) + nz(ar.get('cgst')) + nz(ar.get('igst')) + nz(ar.get('cess'))) : 0;
            totalNet += (nz(ar.get('amt')) - nz(ar.get('disc')) + gst);
            totalCogs += nz(ar.get('cogs'));
            count++;
        }
        s.productsWithSales = count;
        s.netSalesLakhs = round2(totalNet / LAKH);
        s.aeiCogsLakhs = round2(totalCogs / LAKH);
        s.marginPercent = (totalNet == 0) ? 0 : round2(((totalNet - totalCogs) / totalNet) * 100);
        return s;
    }

    // ------------------------------------------------------------------ helpers

    private static ProductRow newRow(Product2 p, String monthLabel) {
        ProductRow row = new ProductRow();
        row.productId = p.Id;
        row.monthLabel = monthLabel;
        row.materialCode = p.ProductCode;
        row.materialDescription = p.Name;
        row.productCategory = p.Family;
        row.productCode = p.ProductCode;
        row.cells = new Map<String, DivisionCell>();
        return row;
    }

    private static List<String> activeDivisionCodes() {
        List<String> codes = new List<String>();
        for (Schema.PicklistEntry pe : Opportunity.Division_Code__c.getDescribe().getPicklistValues()) {
            if (pe.isActive()) { codes.add(pe.getValue()); }
        }
        codes.sort();
        return codes;
    }

    /** e.g. one month -> "Jul-26"; several -> "Jul, Sep, Nov-26". */
    private static String buildMonthLabel(List<Integer> monthInts, Integer yr) {
        List<Integer> sorted = new List<Integer>(monthInts);
        sorted.sort();
        String yy = String.valueOf(Math.mod(yr, 100));
        if (yy.length() == 1) { yy = '0' + yy; }
        List<String> parts = new List<String>();
        for (Integer m : sorted) { parts.add(MONTHS[m - 1]); }
        return String.join(parts, ', ') + '-' + yy;
    }

    private static Decimal round2(Decimal d) {
        return d == null ? null : d.setScale(2, System.RoundingMode.HALF_UP);
    }
    private static Decimal nz(Object o) { return o == null ? 0 : (Decimal) o; }
}