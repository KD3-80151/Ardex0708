/**
 * CustomerMonthlySalesController
 * -----------------------------------------------------------------------------
 * Powers the "Customer wise Sales" report (Monthly Sales Report section).
 * One row per Customer (Account) with Jan..Dec Invoiced Value for the report
 * year, plus a baseline-year average, 12-month average and growth %.
 *
 * Invoiced Value = Σ Invoice_Line_Item__c (Amount__c − Total_Discount__c
 *   + SGST_Amount__c + CGST_Amount__c + IGST_Amount__c + Cess_Value__c),
 * matching the other sales reports. Opportunity-linked orders in a non-sale
 * stage are excluded; orders without an Opportunity keep counting.
 *
 * Parent query = Invoice_Line_Item__c aggregated UP TO the Account (+ month);
 * Division is derived (distinct codes, comma-separated) since one account may
 * bill across multiple divisions.
 */
public with sharing class CustomerMonthlySalesController {

    // Opportunity stages whose invoices are NOT counted as sales.
    // Kept identical to the other sales reports — change all of them together.
    private static final Set<String> EXCLUDED_STAGES = new Set<String>{
        'Discovery', 'Sampling', 'Pricing', 'Quote', 'Closed Lost'
    };

    private static final List<String> MON = new List<String>{
        'Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'
    };
    private static final String ROLE_II = 'Sales I and I';
    private static final String ROLE_RI = 'Sales R and I';

    public class MonthlyResponse {
        @AuraEnabled public List<String> monthLabels;
        @AuraEnabled public List<SalesRow> rows;
        @AuraEnabled public Integer totalCustomers;
        @AuraEnabled public Integer pageNumber;
        @AuraEnabled public Integer pageSize;
        @AuraEnabled public Integer totalPages;
        @AuraEnabled public List<Option> years;
        @AuraEnabled public String selectedReportYear;
        @AuraEnabled public String selectedBaselineYear;
        @AuraEnabled public Decimal grandTotal;
    }

    public class Option {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
        public Option(String l, String v) { label = l; value = v; }
    }

    public class SalesRow {
        @AuraEnabled public String divisions;      // comma separated
        @AuraEnabled public String sapCode;
        @AuraEnabled public String tradeDescription;
        @AuraEnabled public String salesGroup;      // SG Code = AccountTeamMember.Territory_Code__c
        @AuraEnabled public String salesGroupName;  // SG Name = AccountTeamMember salesperson
        @AuraEnabled public String branch;          // AccountTeamMember.Branch__c
        @AuraEnabled public String region;
        @AuraEnabled public Decimal baseAvg;        // baseline year avg (÷12)
        @AuraEnabled public List<Decimal> months;   // 12
        @AuraEnabled public Decimal total;
        @AuraEnabled public Decimal avg12m;
        @AuraEnabled public Decimal growthPct;      // (avg12m - baseAvg)/baseAvg*100
    }

    /** Distinct salesperson names (SG Name) from account teams, for the filter dropdown. */
    @AuraEnabled(cacheable=true)
    public static List<String> getSalespersonOptions() {
        List<String> names = new List<String>();
        for (AggregateResult ar : [
            SELECT User.Name n FROM AccountTeamMember
            WHERE TeamMemberRole IN (:ROLE_II, :ROLE_RI) AND User.Name != null
            GROUP BY User.Name ORDER BY User.Name
        ]) { names.add((String) ar.get('n')); }
        return names;
    }

    @AuraEnabled(cacheable=true)
    public static MonthlyResponse getMonthlySales(String reportYearStr, String baselineYearStr,
                                                  String customerCode, String customerName,
                                                  String salesperson,
                                                  Integer pageSize, Integer pageNumber) {
        if (pageSize == null || pageSize <= 0) { pageSize = 25; }
        if (pageSize > 200) { pageSize = 200; }
        if (pageNumber == null || pageNumber < 1) { pageNumber = 1; }
        Set<Id> scopeAccts = ReportVisibilityService.accountScopeOrThrow();
        String codeF = String.isBlank(customerCode) ? null : '%' + customerCode.trim() + '%';
        String nameF = String.isBlank(customerName) ? null : '%' + customerName.trim() + '%';

        MonthlyResponse res = new MonthlyResponse();
        res.pageSize = pageSize;
        res.pageNumber = pageNumber;
        res.rows = new List<SalesRow>();
        res.totalCustomers = 0;
        res.totalPages = 0;
        res.grandTotal = 0;
        res.years = new List<Option>();

        // ---- year options (from all invoice billing) ----------------
        List<Integer> yrs = new List<Integer>();
        for (AggregateResult ar : [
            SELECT CALENDAR_YEAR(Invoice__r.Inv_Date__c) yr FROM Invoice_Line_Item__c
            WHERE Invoice__r.Order__r.AccountId != null AND Invoice__r.Inv_Date__c != null
            GROUP BY CALENDAR_YEAR(Invoice__r.Inv_Date__c)
            ORDER BY CALENDAR_YEAR(Invoice__r.Inv_Date__c) DESC
        ]) {
            yrs.add((Integer) ar.get('yr'));
        }
        // Always offer the current & last year so the dynamic defaults are selectable.
        Integer curYear = Date.today().year();
        Set<Integer> yrSet = new Set<Integer>(yrs);
        yrSet.add(curYear);
        yrSet.add(curYear - 1);
        List<Integer> yearList = new List<Integer>(yrSet);
        yearList.sort();
        for (Integer i = yearList.size() - 1; i >= 0; i--) {
            res.years.add(new Option(String.valueOf(yearList[i]), String.valueOf(yearList[i])));
        }

        // Report year = current year (dynamic); baseline = last year.
        Integer reportYear = String.isNotBlank(reportYearStr) ? Integer.valueOf(reportYearStr) : curYear;
        Integer baselineYear = String.isNotBlank(baselineYearStr) ? Integer.valueOf(baselineYearStr) : (reportYear - 1);
        res.selectedReportYear = String.valueOf(reportYear);
        res.selectedBaselineYear = String.valueOf(baselineYear);

        String yy = twoDigit(reportYear);
        res.monthLabels = new List<String>();
        for (String m : MON) { res.monthLabels.add(m + '-' + yy); }

        Date rStart = Date.newInstance(reportYear, 1, 1);
        Date rEnd = Date.newInstance(reportYear, 12, 31);
        Date bStart = Date.newInstance(baselineYear, 1, 1);
        Date bEnd = Date.newInstance(baselineYear, 12, 31);

        // ---- report-year Invoiced Value by account + month ---------
        //          Invoiced Value = Σ (Amount − Total Discount + SGST + CGST + IGST + Cess).
        //          SOQL cannot evaluate an expression inside SUM(), but Σ(a−b+c) ≡ Σa − Σb + Σc,
        //          so each component is summed separately and combined below.
        //          Opportunity-linked orders in a non-sale stage are excluded; orders
        //          without an Opportunity keep counting (StageName NOT IN passes nulls).
        Map<Id, Map<Integer, Decimal>> byAccMonth = new Map<Id, Map<Integer, Decimal>>();
        Set<Id> accSet = new Set<Id>();
        String rQ = 'SELECT Invoice__r.Order__r.AccountId acc, CALENDAR_MONTH(Invoice__r.Inv_Date__c) mth, '
            + 'SUM(Amount__c) amt, SUM(Total_Discount__c) disc, SUM(SGST_Amount__c) sgst, '
            + 'SUM(CGST_Amount__c) cgst, SUM(IGST_Amount__c) igst, SUM(Cess_Value__c) cess '
            + 'FROM Invoice_Line_Item__c '
            + 'WHERE Invoice__r.Order__r.AccountId != null '
            + 'AND Invoice__r.Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES '
            + 'AND Invoice__r.Inv_Date__c >= :rStart AND Invoice__r.Inv_Date__c <= :rEnd';
        if (scopeAccts != null) { rQ += ' AND Invoice__r.Order__r.AccountId IN :scopeAccts'; }
        rQ += ' GROUP BY Invoice__r.Order__r.AccountId, CALENDAR_MONTH(Invoice__r.Inv_Date__c)';
        for (AggregateResult ar : (List<AggregateResult>) Database.query(rQ)) {
            Id acc = (Id) ar.get('acc');
            if (!byAccMonth.containsKey(acc)) { byAccMonth.put(acc, new Map<Integer, Decimal>()); }
            byAccMonth.get(acc).put((Integer) ar.get('mth'), invoicedValue(ar));
            accSet.add(acc);
        }

        // ---- baseline-year total by account ------------------------
        Map<Id, Decimal> baseByAcc = new Map<Id, Decimal>();
        String bQ = 'SELECT Invoice__r.Order__r.AccountId acc, '
            + 'SUM(Amount__c) amt, SUM(Total_Discount__c) disc, SUM(SGST_Amount__c) sgst, '
            + 'SUM(CGST_Amount__c) cgst, SUM(IGST_Amount__c) igst, SUM(Cess_Value__c) cess '
            + 'FROM Invoice_Line_Item__c '
            + 'WHERE Invoice__r.Order__r.AccountId != null '
            + 'AND Invoice__r.Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES '
            + 'AND Invoice__r.Inv_Date__c >= :bStart AND Invoice__r.Inv_Date__c <= :bEnd';
        if (scopeAccts != null) { bQ += ' AND Invoice__r.Order__r.AccountId IN :scopeAccts'; }
        bQ += ' GROUP BY Invoice__r.Order__r.AccountId';
        for (AggregateResult ar : (List<AggregateResult>) Database.query(bQ)) {
            Id acc = (Id) ar.get('acc');
            baseByAcc.put(acc, invoicedValue(ar));
            accSet.add(acc);
        }
        if (accSet.isEmpty()) { return res; }

        // ---- SG Name (salesperson) filter -> restrict accounts ------
        if (String.isNotBlank(salesperson)) {
            Set<Id> spAccts = new Set<Id>();
            for (AccountTeamMember m : [
                SELECT AccountId FROM AccountTeamMember
                WHERE AccountId IN :accSet AND TeamMemberRole IN (:ROLE_II, :ROLE_RI)
                  AND User.Name = :salesperson
            ]) { spAccts.add(m.AccountId); }
            accSet.retainAll(spAccts);
            if (accSet.isEmpty()) { return res; }
        }

        // ---- divisions per account (report year) -------------------
        Map<Id, Set<String>> divsByAcc = new Map<Id, Set<String>>();
        for (AggregateResult ar : [
            SELECT Invoice__r.Order__r.AccountId acc, Invoice__r.Order__r.Opportunity.Division_Code__c div
            FROM Invoice_Line_Item__c
            WHERE Invoice__r.Order__r.AccountId IN :accSet
              AND Invoice__r.Order__r.Opportunity.Division_Code__c != null
              AND Invoice__r.Inv_Date__c >= :rStart AND Invoice__r.Inv_Date__c <= :rEnd
            GROUP BY Invoice__r.Order__r.AccountId, Invoice__r.Order__r.Opportunity.Division_Code__c
        ]) {
            Id acc = (Id) ar.get('acc');
            if (!divsByAcc.containsKey(acc)) { divsByAcc.put(acc, new Set<String>()); }
            divsByAcc.get(acc).add((String) ar.get('div'));
        }

        // ---- matching customers (filters), sorted, paginated -------
        List<Account> allAccts;
        if (codeF == null && nameF == null) {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode
                        FROM Account WHERE Id IN :accSet ORDER BY Name];
        } else if (codeF != null && nameF == null) {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode
                        FROM Account WHERE Id IN :accSet AND SAP_Customer_Code__c LIKE :codeF ORDER BY Name];
        } else if (codeF == null && nameF != null) {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode
                        FROM Account WHERE Id IN :accSet AND Name LIKE :nameF ORDER BY Name];
        } else {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode
                        FROM Account WHERE Id IN :accSet AND SAP_Customer_Code__c LIKE :codeF AND Name LIKE :nameF ORDER BY Name];
        }

        res.totalCustomers = allAccts.size();
        res.totalPages = (Integer) Math.ceil((Decimal) res.totalCustomers / pageSize);

        Decimal grand = 0;
        for (Account a : allAccts) {
            if (byAccMonth.containsKey(a.Id)) {
                for (Decimal v : byAccMonth.get(a.Id).values()) { grand += (v == null ? 0 : v); }
            }
        }
        res.grandTotal = round2(grand);
        if (allAccts.isEmpty()) { return res; }
        if (pageNumber > res.totalPages) { pageNumber = res.totalPages; res.pageNumber = pageNumber; }

        Integer fromIdx = (pageNumber - 1) * pageSize;
        Integer toIdx = Math.min(fromIdx + pageSize, allAccts.size());
        List<Account> pageAccts = new List<Account>();
        Set<Id> pageAccIds = new Set<Id>();
        Set<String> pincodes = new Set<String>();
        for (Integer i = fromIdx; i < toIdx; i++) {
            pageAccts.add(allAccts[i]);
            pageAccIds.add(allAccts[i].Id);
            if (String.isNotBlank(allAccts[i].BillingPostalCode)) { pincodes.add(allAccts[i].BillingPostalCode.trim()); }
        }

        // ---- region by pincode -------------------------------------
        Map<String, Set<String>> regionByPin = new Map<String, Set<String>>();
        if (!pincodes.isEmpty()) {
            for (Territory_Pincode_Mapping__c tpm : [
                SELECT Pincode__c, Region__c FROM Territory_Pincode_Mapping__c
                WHERE Pincode__c IN :pincodes AND Region__c != null
                  AND Business_Unit__c IN ('Infrastructure and Industrial', 'Retail and Institutional')
            ]) {
                if (!regionByPin.containsKey(tpm.Pincode__c)) { regionByPin.put(tpm.Pincode__c, new Set<String>()); }
                regionByPin.get(tpm.Pincode__c).add(tpm.Region__c);
            }
        }

        // ---- SG Code / SG Name / Branch from the Account Team Member
        Map<Id, Set<String>> sgCodeByAcc = new Map<Id, Set<String>>();
        Map<Id, Set<String>> spNameByAcc = new Map<Id, Set<String>>();
        Map<Id, Set<String>> branchByAcc = new Map<Id, Set<String>>();
        for (AccountTeamMember atm : [
            SELECT AccountId, User.Name, Territory_Code__c, Branch__c
            FROM AccountTeamMember
            WHERE AccountId IN :pageAccIds AND TeamMemberRole IN (:ROLE_II, :ROLE_RI)
            ORDER BY TeamMemberRole
        ]) {
            addTo(sgCodeByAcc, atm.AccountId, atm.Territory_Code__c);
            addTo(branchByAcc, atm.AccountId, atm.Branch__c);
            if (atm.User != null) { addTo(spNameByAcc, atm.AccountId, atm.User.Name); }
        }

        // ---- build rows --------------------------------------------
        for (Account acc : pageAccts) {
            SalesRow row = new SalesRow();
            row.sapCode = acc.SAP_Customer_Code__c;
            row.tradeDescription = acc.Name;
            row.salesGroup = joinSet(sgCodeByAcc.get(acc.Id));
            row.salesGroupName = joinSet(spNameByAcc.get(acc.Id));
            row.branch = joinSet(branchByAcc.get(acc.Id));

            Set<String> divs = divsByAcc.get(acc.Id);
            if (divs != null && !divs.isEmpty()) {
                List<String> d = new List<String>(divs); d.sort();
                row.divisions = String.join(d, ', ');
            }

            row.months = new List<Decimal>();
            Decimal total = 0;
            Map<Integer, Decimal> mm = byAccMonth.containsKey(acc.Id) ? byAccMonth.get(acc.Id) : new Map<Integer, Decimal>();
            for (Integer m = 1; m <= 12; m++) {
                Decimal v = mm.containsKey(m) ? mm.get(m) : 0;
                row.months.add(round2(v));
                total += v;
            }
            row.total = round2(total);
            row.avg12m = round2(total / 12);

            Decimal baseTotal = baseByAcc.containsKey(acc.Id) ? baseByAcc.get(acc.Id) : 0;
            row.baseAvg = round2(baseTotal / 12);
            row.growthPct = (baseTotal == 0) ? null : round2(((total / 12 - baseTotal / 12) / (baseTotal / 12)) * 100);

            String pin = String.isBlank(acc.BillingPostalCode) ? null : acc.BillingPostalCode.trim();
            if (pin != null && regionByPin.containsKey(pin)) {
                List<String> r = new List<String>(regionByPin.get(pin)); r.sort();
                row.region = String.join(r, ', ');
            }
            res.rows.add(row);
        }
        return res;
    }

    private static void addTo(Map<Id, Set<String>> m, Id acc, String val) {
        if (String.isBlank(val)) { return; }
        if (!m.containsKey(acc)) { m.put(acc, new Set<String>()); }
        m.get(acc).add(val);
    }
    /** Sorted, comma-separated string from a set (null/empty -> null). */
    private static String joinSet(Set<String> vals) {
        if (vals == null || vals.isEmpty()) { return null; }
        List<String> items = new List<String>(vals);
        items.sort();
        return String.join(items, ', ');
    }

    private static String twoDigit(Integer year) {
        String yy = String.valueOf(Math.mod(year, 100));
        return yy.length() == 1 ? '0' + yy : yy;
    }
    /** SUM() returns null when every row in the group is null; treat that as zero. */
    private static Decimal nz(Decimal d) { return d == null ? 0 : d; }

    /** Invoiced Value from an AggregateResult carrying amt/disc/sgst/cgst/igst/cess sums. */
    private static Decimal invoicedValue(AggregateResult ar) {
        return nz((Decimal) ar.get('amt'))
             - nz((Decimal) ar.get('disc'))
             + nz((Decimal) ar.get('sgst'))
             + nz((Decimal) ar.get('cgst'))
             + nz((Decimal) ar.get('igst'))
             + nz((Decimal) ar.get('cess'));
    }

    private static Decimal round2(Decimal d) { return d == null ? 0 : d.setScale(2, System.RoundingMode.HALF_UP); }
}