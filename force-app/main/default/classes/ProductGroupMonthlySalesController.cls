/**
 * ProductGroupMonthlySalesController
 * -----------------------------------------------------------------------------
 * Powers the "Product Group wise Sales" report (inside the Product Wise Margins
 * section). One row per Product Group (Product2.Family) with Jan..Dec NET SALES
 * for the report year, a baseline-year average, the year total (net), the total
 * GROSS VALUE (with tax) and growth %.
 *
 * Measures are computed in the report from existing Invoice_Line_Item__c fields
 * (no custom fields):
 *   Net Sales   = SUM(Amount__c) - SUM(Total_Discount__c)                (without tax)
 *   Gross Value = Net Sales + SUM(SGST_Amount__c + CGST_Amount__c
 *                            + IGST_Amount__c + Cess_Value__c)           (with tax)
 *
 * Only ACTIVE products (Product2.IsActive = true) are considered. Scoped by
 * Business Unit (R&I / I&I) and optionally Region. Years are dynamic — Report
 * Year defaults to the CURRENT year, Baseline to the previous year.
 */
public with sharing class ProductGroupMonthlySalesController {

    private static final List<String> MON = new List<String>{
        'Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'
    };
    private static final Set<String> DIV_RI = new Set<String>{ '05','07','08','22','05A' };
    private static final Set<String> DIV_II = new Set<String>{ '02','23' };
    // Invoice lines whose Opportunity is in one of these stages are NOT counted.
    private static final Set<String> EXCLUDED_STAGES = new Set<String>{
        'Discovery', 'Sampling', 'Pricing', 'Quote', 'Closed Lost'
    };
    private static final String BU_RI_LABEL = 'Retail and Institutional';
    private static final String BU_II_LABEL = 'Infrastructure and Industrial';

    public class Response {
        @AuraEnabled public List<String> monthLabels;
        @AuraEnabled public List<GroupRow> rows;
        @AuraEnabled public GroupRow totalRow;
        @AuraEnabled public List<Option> years;
        @AuraEnabled public List<Option> businessUnits;
        @AuraEnabled public List<Option> regions;
        @AuraEnabled public String selectedReportYear;
        @AuraEnabled public String selectedBaselineYear;
        @AuraEnabled public String selectedBusinessUnit;
        @AuraEnabled public String selectedRegion;
    }
    public class Option {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
        public Option(String l, String v) { label = l; value = v; }
    }
    public class MonthCell {
        @AuraEnabled public Decimal netSales;    // without tax
        @AuraEnabled public Decimal grossValue;  // with tax
    }
    public class GroupRow {
        @AuraEnabled public String productGroup;
        @AuraEnabled public Decimal baseAvg;
        @AuraEnabled public List<MonthCell> months; // net + gross per month
        @AuraEnabled public Decimal total;          // NET SALES total (Jan-Dec)
        @AuraEnabled public Decimal grossValue;     // GROSS total (with tax)
        @AuraEnabled public Decimal yearAvg;        // net total / 12
        @AuraEnabled public Decimal growthPct;
    }

    @AuraEnabled(cacheable=true)
    public static Response getReport(String reportYearStr, String baselineYearStr,
                                     String businessUnit, String region) {
        Set<Id> scopeAccts = ReportVisibilityService.accountScopeOrThrow();
        Response res = new Response();
        res.rows = new List<GroupRow>();
        res.years = new List<Option>();
        res.businessUnits = new List<Option>{
            new Option('All Business Units', 'All'),
            new Option('R & I', 'R&I'),
            new Option('I & I', 'I&I')
        };

        String bu = String.isBlank(businessUnit) ? 'All' : businessUnit;
        res.selectedBusinessUnit = bu;

        // divisions in scope + BU labels for the territory/region lookup
        Set<String> divs;
        Set<String> buLabels;
        if (bu == 'I&I') {
            divs = DIV_II;
            buLabels = new Set<String>{ BU_II_LABEL };
        } else if (bu == 'R&I') {
            divs = DIV_RI;
            buLabels = new Set<String>{ BU_RI_LABEL };
        } else { // All — every active division across both business units
            divs = new Set<String>();
            for (Schema.PicklistEntry pe : Opportunity.Division_Code__c.getDescribe().getPicklistValues()) {
                if (pe.isActive()) { divs.add(pe.getValue()); }
            }
            divs.addAll(DIV_II); divs.addAll(DIV_RI);
            buLabels = new Set<String>{ BU_II_LABEL, BU_RI_LABEL };
        }

        // ---- dynamic year options (data ∪ current, -1, -2) --------
        Set<Integer> yrSet = new Set<Integer>();
        for (AggregateResult ar : [
            SELECT CALENDAR_YEAR(Invoice__r.Inv_Date__c) yr FROM Invoice_Line_Item__c
            WHERE Invoice__r.Order__r.Opportunity.Division_Code__c IN :divs
              AND Invoice__r.Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES
              AND Order_Product__r.Product2.IsActive = true
              AND Invoice__r.Inv_Date__c != null
            GROUP BY CALENDAR_YEAR(Invoice__r.Inv_Date__c)
        ]) {
            yrSet.add((Integer) ar.get('yr'));
        }
        Integer curYear = Date.today().year();
        yrSet.add(curYear); yrSet.add(curYear - 1); yrSet.add(curYear - 2);
        List<Integer> yearList = new List<Integer>(yrSet);
        yearList.sort();
        for (Integer i = yearList.size() - 1; i >= 0; i--) {
            res.years.add(new Option(String.valueOf(yearList[i]), String.valueOf(yearList[i])));
        }

        Integer reportYear = String.isNotBlank(reportYearStr) ? Integer.valueOf(reportYearStr) : curYear;
        Integer baselineYear = String.isNotBlank(baselineYearStr) ? Integer.valueOf(baselineYearStr) : (reportYear - 1);
        res.selectedReportYear = String.valueOf(reportYear);
        res.selectedBaselineYear = String.valueOf(baselineYear);

        String yy = twoDigit(reportYear);
        res.monthLabels = new List<String>();
        for (String m : MON) { res.monthLabels.add(m + '-' + yy); }

        // ---- region options (distinct — cheap; avoids loading all pincodes) ----
        res.regions = new List<Option>{ new Option('All Regions', 'All') };
        for (AggregateResult ar : [
            SELECT Region__c reg FROM Territory_Pincode_Mapping__c
            WHERE Business_Unit__c IN :buLabels AND Region__c != null
            GROUP BY Region__c ORDER BY Region__c
        ]) {
            res.regions.add(new Option((String) ar.get('reg'), (String) ar.get('reg')));
        }

        String reg = String.isBlank(region) ? 'All' : region;
        res.selectedRegion = reg;
        Boolean useRegion = (reg != 'All');
        // Load pincodes only for the chosen region (bounded), not every mapping.
        Set<String> pinFilter = null;
        if (useRegion) {
            pinFilter = new Set<String>();
            for (Territory_Pincode_Mapping__c tpm : [
                SELECT Pincode__c FROM Territory_Pincode_Mapping__c
                WHERE Business_Unit__c IN :buLabels AND Region__c = :reg AND Pincode__c != null
            ]) {
                pinFilter.add(tpm.Pincode__c);
            }
        }

        // ---- product group master list (active picklist order) ----
        List<String> families = new List<String>();
        for (Schema.PicklistEntry pe : Product2.Family.getDescribe().getPicklistValues()) {
            if (pe.isActive()) { families.add(pe.getValue()); }
        }
        if (families.isEmpty()) {
            for (AggregateResult ar : [
                SELECT Family fam FROM Product2 WHERE Family != null AND IsActive = true GROUP BY Family ORDER BY Family
            ]) { families.add((String) ar.get('fam')); }
        }

        Date rStart = Date.newInstance(reportYear, 1, 1);
        Date rEnd = Date.newInstance(reportYear, 12, 31);
        Date bStart = Date.newInstance(baselineYear, 1, 1);
        Date bEnd = Date.newInstance(baselineYear, 12, 31);

        // ---- report-year: net + gross per family per month --------
        Map<String, Map<Integer, Decimal>> netByFamMonth = new Map<String, Map<Integer, Decimal>>();
        Map<String, Map<Integer, Decimal>> grossByFamMonth = new Map<String, Map<Integer, Decimal>>();
        for (AggregateResult ar : reportYearRows(divs, rStart, rEnd, useRegion, pinFilter, scopeAccts)) {
            String fam = (String) ar.get('fam');
            if (fam == null) { continue; }
            Integer mth = (Integer) ar.get('mth');
            Decimal net = num(ar.get('amt')) - num(ar.get('disc'));
            Decimal gross = net + num(ar.get('sgst')) + num(ar.get('cgst')) + num(ar.get('igst')) + num(ar.get('cess'));
            if (!netByFamMonth.containsKey(fam)) {
                netByFamMonth.put(fam, new Map<Integer, Decimal>());
                grossByFamMonth.put(fam, new Map<Integer, Decimal>());
            }
            netByFamMonth.get(fam).put(mth, net);
            grossByFamMonth.get(fam).put(mth, gross);
        }
        // ---- baseline-year: net per family ------------------------
        Map<String, Decimal> baseNetByFam = new Map<String, Decimal>();
        for (AggregateResult ar : baselineRows(divs, bStart, bEnd, useRegion, pinFilter, scopeAccts)) {
            String fam = (String) ar.get('fam');
            if (fam == null) { continue; }
            baseNetByFam.put(fam, num(ar.get('amt')) - num(ar.get('disc')));
        }

        // ---- build rows (every active product group) --------------
        List<Decimal> totMonthsNet = new List<Decimal>();
        List<Decimal> totMonthsGross = new List<Decimal>();
        for (Integer i = 0; i < 12; i++) { totMonthsNet.add(0); totMonthsGross.add(0); }
        Decimal totBase = 0;
        for (String fam : families) {
            GroupRow row = new GroupRow();
            row.productGroup = fam;
            row.months = new List<MonthCell>();
            Decimal totalNet = 0, totalGross = 0;
            Map<Integer, Decimal> nm = netByFamMonth.containsKey(fam) ? netByFamMonth.get(fam) : new Map<Integer, Decimal>();
            Map<Integer, Decimal> gm = grossByFamMonth.containsKey(fam) ? grossByFamMonth.get(fam) : new Map<Integer, Decimal>();
            for (Integer m = 1; m <= 12; m++) {
                Decimal net = nm.containsKey(m) ? nm.get(m) : 0;
                Decimal gross = gm.containsKey(m) ? gm.get(m) : 0;
                MonthCell c = new MonthCell();
                c.netSales = round2(net);
                c.grossValue = round2(gross);
                row.months.add(c);
                totalNet += net; totalGross += gross;
                totMonthsNet[m - 1] += net; totMonthsGross[m - 1] += gross;
            }
            row.total = round2(totalNet);
            row.grossValue = round2(totalGross);
            row.yearAvg = round2(totalNet / 12);
            Decimal baseNet = baseNetByFam.containsKey(fam) ? baseNetByFam.get(fam) : 0;
            totBase += baseNet;
            row.baseAvg = round2(baseNet / 12);
            row.growthPct = (baseNet == 0) ? null : round2(((totalNet / 12 - baseNet / 12) / (baseNet / 12)) * 100);
            res.rows.add(row);
        }

        // ---- TOTAL row --------------------------------------------
        GroupRow tot = new GroupRow();
        tot.productGroup = 'TOTAL';
        tot.months = new List<MonthCell>();
        Decimal grandNet = 0, grandGross = 0;
        for (Integer m = 0; m < 12; m++) {
            MonthCell c = new MonthCell();
            c.netSales = round2(totMonthsNet[m]);
            c.grossValue = round2(totMonthsGross[m]);
            tot.months.add(c);
            grandNet += totMonthsNet[m]; grandGross += totMonthsGross[m];
        }
        tot.total = round2(grandNet);
        tot.grossValue = round2(grandGross);
        tot.yearAvg = round2(grandNet / 12);
        tot.baseAvg = round2(totBase / 12);
        tot.growthPct = (totBase == 0) ? null : round2(((grandNet / 12 - totBase / 12) / (totBase / 12)) * 100);
        res.totalRow = tot;
        return res;
    }

    private static List<AggregateResult> reportYearRows(Set<String> divs, Date s, Date e, Boolean useRegion, Set<String> pins, Set<Id> scopeAccts) {
        String q =
            'SELECT Order_Product__r.Product2.Family fam, CALENDAR_MONTH(Invoice__r.Inv_Date__c) mth, ' +
                   'SUM(Amount__c) amt, SUM(Total_Discount__c) disc, ' +
                   'SUM(SGST_Amount__c) sgst, SUM(CGST_Amount__c) cgst, ' +
                   'SUM(IGST_Amount__c) igst, SUM(Cess_Value__c) cess ' +
            'FROM Invoice_Line_Item__c ' +
            'WHERE Order_Product__r.Product2.Family != null ' +
              'AND Order_Product__r.Product2.IsActive = true ' +
              'AND Invoice__r.Order__r.Opportunity.Division_Code__c IN :divs ' +
              'AND Invoice__r.Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES ' +
              'AND Invoice__r.Inv_Date__c >= :s AND Invoice__r.Inv_Date__c <= :e' +
              (useRegion ? ' AND Invoice__r.Order__r.Account.BillingPostalCode IN :pins' : '') +
              (scopeAccts != null ? ' AND Invoice__r.Order__r.AccountId IN :scopeAccts' : '') +
            ' GROUP BY Order_Product__r.Product2.Family, CALENDAR_MONTH(Invoice__r.Inv_Date__c)';
        return (List<AggregateResult>) Database.query(q);
    }

    private static List<AggregateResult> baselineRows(Set<String> divs, Date s, Date e, Boolean useRegion, Set<String> pins, Set<Id> scopeAccts) {
        String q =
            'SELECT Order_Product__r.Product2.Family fam, SUM(Amount__c) amt, SUM(Total_Discount__c) disc ' +
            'FROM Invoice_Line_Item__c ' +
            'WHERE Order_Product__r.Product2.Family != null ' +
              'AND Order_Product__r.Product2.IsActive = true ' +
              'AND Invoice__r.Order__r.Opportunity.Division_Code__c IN :divs ' +
              'AND Invoice__r.Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES ' +
              'AND Invoice__r.Inv_Date__c >= :s AND Invoice__r.Inv_Date__c <= :e' +
              (useRegion ? ' AND Invoice__r.Order__r.Account.BillingPostalCode IN :pins' : '') +
              (scopeAccts != null ? ' AND Invoice__r.Order__r.AccountId IN :scopeAccts' : '') +
            ' GROUP BY Order_Product__r.Product2.Family';
        return (List<AggregateResult>) Database.query(q);
    }

    private static Decimal num(Object o) { return o == null ? 0 : (Decimal) o; }
    private static String twoDigit(Integer year) {
        String yy = String.valueOf(Math.mod(year, 100));
        return yy.length() == 1 ? '0' + yy : yy;
    }
    private static Decimal round2(Decimal d) { return d == null ? 0 : d.setScale(2, System.RoundingMode.HALF_UP); }
}