/**
 * EmployeePerformanceController
 * -----------------------------------------------------------------------------
 * Powers the "Employee Performance" report. One row per Salesperson (employee =
 * Opportunity Owner) showing monthly Actual Sales per DIVISION (all divisions
 * that have data — nothing hardcoded) in the REPORT YEAR, the prior-year average
 * per division, the budget (all divisions), totals, avg sales / month and
 * achievement %.
 *
 * Actual Sales = Invoiced Value: Σ Invoice_Line_Item__c (Amount__c − Total_Discount__c)
 *   · NET of GST. Opportunity stages that are not real sales are excluded.
 *
 * Region / Branch / SG Code (Territory Code) / Segment (Business Unit) all come
 * from the employee's Territory Pincode Mapping assignment (Assigned_To__c).
 * SG Name = the employee's own name (the Opportunity owner / salesperson).
 */
public with sharing class EmployeePerformanceController {

    private static final String ROLE_II = 'Sales I and I';
    private static final String ROLE_RI = 'Sales R and I';

    // Opportunity stages whose invoices are NOT counted as sales.
    // Kept identical to the other sales reports — change all of them together.
    private static final Set<String> EXCLUDED_STAGES = new Set<String>{
        'Discovery', 'Sampling', 'Pricing', 'Quote', 'Closed Lost'
    };
    private static final List<String> MON = new List<String>{
        'Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'
    };
    private static final List<String> MONTHS_FULL = new List<String>{
        'January','February','March','April','May','June',
        'July','August','September','October','November','December'
    };

    public class PerfResponse {
        @AuraEnabled public List<String> monthLabels;
        @AuraEnabled public List<String> divisionCodes;   // dynamic divisions present
        @AuraEnabled public List<PerfRow> rows;
        @AuraEnabled public Integer totalEmployees;
        @AuraEnabled public Integer pageNumber;
        @AuraEnabled public Integer pageSize;
        @AuraEnabled public Integer totalPages;
        @AuraEnabled public List<Option> years;
        @AuraEnabled public List<Option> regions;
        @AuraEnabled public List<Option> branches;
        @AuraEnabled public String selectedReportYear;
        @AuraEnabled public String selectedBaselineYear;
        @AuraEnabled public String selectedRegion;
        @AuraEnabled public String selectedBranch;
        @AuraEnabled public Decimal totalBudget;
        @AuraEnabled public Decimal totalActuals;
        @AuraEnabled public Decimal overallAchieved;
    }

    public class Option {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
        public Option(String l, String v) { label = l; value = v; }
    }

    public class PerfRow {
        @AuraEnabled public String employeeName;
        @AuraEnabled public String empCode;
        @AuraEnabled public String region;
        @AuraEnabled public String branch;
        @AuraEnabled public String sgCode;          // TPM Territory_Code__c (by Assigned_To)
        @AuraEnabled public String sgName;          // salesperson name = the employee (opp owner)
        @AuraEnabled public String segment;         // TPM Business_Unit__c (by Assigned_To)
        @AuraEnabled public Decimal budgetAvg;      // budget (all divisions) ÷ 12
        @AuraEnabled public List<DivBlock> divisions; // one per division, in divisionCodes order
        @AuraEnabled public Decimal total;          // grand total across divisions
        @AuraEnabled public Decimal avgSalesPM;
        @AuraEnabled public Decimal achievedPct;
    }

    public class DivBlock {
        @AuraEnabled public String code;
        @AuraEnabled public Decimal baseAvg;        // prior-year division ÷ 12
        @AuraEnabled public List<Decimal> months;   // 12 report-year actuals
        @AuraEnabled public Decimal total;          // Σ 12 months
    }

    @AuraEnabled(cacheable=true)
    public static PerfResponse getPerformance(String reportYearStr, String baselineYearStr,
                                              String salespersonName, String region, String branch,
                                              Integer pageSize, Integer pageNumber) {
        if (pageSize == null || pageSize <= 0) { pageSize = 25; }
        if (pageSize > 200) { pageSize = 200; }
        if (pageNumber == null || pageNumber < 1) { pageNumber = 1; }

        Set<Id> scopeUsers = ReportVisibilityService.userScopeOrThrow();

        String nameF = String.isBlank(salespersonName) ? null : salespersonName.trim().toLowerCase();
        String regionF = String.isBlank(region) ? null : region.trim();
        String branchF = String.isBlank(branch) ? null : branch.trim();

        PerfResponse res = new PerfResponse();
        res.pageSize = pageSize;
        res.pageNumber = pageNumber;
        res.rows = new List<PerfRow>();
        res.totalEmployees = 0;
        res.totalPages = 0;
        res.totalBudget = 0;
        res.totalActuals = 0;
        res.overallAchieved = 0;
        res.years = new List<Option>();
        res.divisionCodes = new List<String>();

        // Region / Branch filter options (from all Territory Pincode Mappings).
        res.regions = new List<Option>();
        for (AggregateResult ar : [
            SELECT Region__c r FROM Territory_Pincode_Mapping__c
            WHERE Region__c != null GROUP BY Region__c ORDER BY Region__c
        ]) { res.regions.add(new Option((String) ar.get('r'), (String) ar.get('r'))); }
        res.branches = new List<Option>();
        for (AggregateResult ar : [
            SELECT Branch__c b FROM Territory_Pincode_Mapping__c
            WHERE Branch__c != null GROUP BY Branch__c ORDER BY Branch__c
        ]) { res.branches.add(new Option((String) ar.get('b'), (String) ar.get('b'))); }
        res.selectedRegion = regionF;
        res.selectedBranch = branchF;

        // ---- dynamic year options (data ∪ current & last) ----------
        Set<Integer> yrSet = new Set<Integer>();
        for (AggregateResult ar : [
            SELECT CALENDAR_YEAR(Invoice__r.Inv_Date__c) yr FROM Invoice_Line_Item__c
            WHERE Invoice__r.Order__r.Opportunity.Division_Code__c != null
              AND Invoice__r.Inv_Date__c != null
            GROUP BY CALENDAR_YEAR(Invoice__r.Inv_Date__c)
        ]) {
            yrSet.add((Integer) ar.get('yr'));
        }
        Integer curYear = Date.today().year();
        yrSet.add(curYear);
        yrSet.add(curYear - 1);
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

        Date rStart = Date.newInstance(reportYear, 1, 1);
        Date rEnd = Date.newInstance(reportYear, 12, 31);
        Date bStart = Date.newInstance(baselineYear, 1, 1);
        Date bEnd = Date.newInstance(baselineYear, 12, 31);

        // ---- actuals (report year) by owner + div + month ----------
        //          Actuals = Invoiced Value: Σ (Amount − Total Discount + SGST + CGST + IGST + Cess).
        //          SOQL cannot evaluate an expression inside SUM(), but Σ(a−b+c) ≡ Σa − Σb + Σc,
        //          so each component is summed separately and combined via invoicedValue().
        //          Opportunity stages that are not real sales are excluded.
        Map<Id, Map<String, Map<Integer, Decimal>>> actByUser = new Map<Id, Map<String, Map<Integer, Decimal>>>();
        Set<Id> userIds = new Set<Id>();
        Set<String> divsPresent = new Set<String>();
        String actQ = 'SELECT Invoice__r.Order__r.Opportunity.OwnerId uid,'
            + ' Invoice__r.Order__r.Opportunity.Division_Code__c div,'
            + ' CALENDAR_MONTH(Invoice__r.Inv_Date__c) mth,'
            + ' SUM(Amount__c) amt, SUM(Total_Discount__c) disc'
            + ' FROM Invoice_Line_Item__c'
            + ' WHERE Invoice__r.Order__r.Opportunity.OwnerId != null'
            + ' AND Invoice__r.Order__r.Opportunity.Division_Code__c != null'
            + ' AND Invoice__r.Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES'
            + ' AND Invoice__r.Inv_Date__c >= :rStart AND Invoice__r.Inv_Date__c <= :rEnd';
        if (scopeUsers != null) { actQ += ' AND Invoice__r.Order__r.Opportunity.OwnerId IN :scopeUsers'; }
        actQ += ' GROUP BY Invoice__r.Order__r.Opportunity.OwnerId,'
            + ' Invoice__r.Order__r.Opportunity.Division_Code__c,'
            + ' CALENDAR_MONTH(Invoice__r.Inv_Date__c)';
        for (AggregateResult ar : (List<AggregateResult>) Database.query(actQ)) {
            Id uid = (Id) ar.get('uid');
            String div = (String) ar.get('div');
            if (!actByUser.containsKey(uid)) { actByUser.put(uid, new Map<String, Map<Integer, Decimal>>()); }
            if (!actByUser.get(uid).containsKey(div)) { actByUser.get(uid).put(div, new Map<Integer, Decimal>()); }
            actByUser.get(uid).get(div).put((Integer) ar.get('mth'), invoicedValue(ar));
            userIds.add(uid);
            divsPresent.add(div);
        }

        // ---- baseline (prior year) by owner + div ------------------
        Map<Id, Map<String, Decimal>> baseByUser = new Map<Id, Map<String, Decimal>>();
        String baseQ = 'SELECT Invoice__r.Order__r.Opportunity.OwnerId uid,'
            + ' Invoice__r.Order__r.Opportunity.Division_Code__c div,'
            + ' SUM(Amount__c) amt, SUM(Total_Discount__c) disc'
            + ' FROM Invoice_Line_Item__c'
            + ' WHERE Invoice__r.Order__r.Opportunity.OwnerId != null'
            + ' AND Invoice__r.Order__r.Opportunity.Division_Code__c != null'
            + ' AND Invoice__r.Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES'
            + ' AND Invoice__r.Inv_Date__c >= :bStart AND Invoice__r.Inv_Date__c <= :bEnd';
        if (scopeUsers != null) { baseQ += ' AND Invoice__r.Order__r.Opportunity.OwnerId IN :scopeUsers'; }
        baseQ += ' GROUP BY Invoice__r.Order__r.Opportunity.OwnerId,'
            + ' Invoice__r.Order__r.Opportunity.Division_Code__c';
        for (AggregateResult ar : (List<AggregateResult>) Database.query(baseQ)) {
            Id uid = (Id) ar.get('uid');
            String div = (String) ar.get('div');
            if (!baseByUser.containsKey(uid)) { baseByUser.put(uid, new Map<String, Decimal>()); }
            baseByUser.get(uid).put(div, invoicedValue(ar));
            userIds.add(uid);
            divsPresent.add(div);
        }

        // ---- budget (Monthly_Target all divisions, calendar year = report) -
        Map<Id, Decimal> budgetByUser = new Map<Id, Decimal>();
        String budgetQ = 'SELECT User__c, Division_Code__c, Target_Amount__c, Month__c, Fiscal_Year__r.Start_Date__c'
            + ' FROM Monthly_Target__c'
            + ' WHERE User__c != null AND Target_Amount__c != null AND Division_Code__c != null';
        if (scopeUsers != null) { budgetQ += ' AND User__c IN :scopeUsers'; }
        for (Monthly_Target__c t : (List<Monthly_Target__c>) Database.query(budgetQ)) {
            Integer calYear = targetCalendarYear(t.Month__c, t.Fiscal_Year__r.Start_Date__c);
            if (calYear != reportYear) { continue; }
            budgetByUser.put(t.User__c,
                (budgetByUser.containsKey(t.User__c) ? budgetByUser.get(t.User__c) : 0) + t.Target_Amount__c);
            userIds.add(t.User__c);
            divsPresent.add(t.Division_Code__c);
        }

        if (userIds.isEmpty()) { return res; }

        // ---- ordered division columns (active-picklist order) ------
        res.divisionCodes = orderedDivisions(divsPresent);

        // ---- users + region/branch ---------------------------------
        Map<Id, User> userById = new Map<Id, User>([
            SELECT Id, Name, EmployeeNumber FROM User WHERE Id IN :userIds
        ]);
        // Region / Branch / SG Code / Segment all come from the employee's
        // Territory Pincode Mapping assignment (Assigned_To__c).
        Map<Id, Set<String>> regionByUser = new Map<Id, Set<String>>();
        Map<Id, Set<String>> branchByUser = new Map<Id, Set<String>>();
        Map<Id, Set<String>> sgCodeByUser = new Map<Id, Set<String>>();
        Map<Id, Set<String>> segmentByUser = new Map<Id, Set<String>>();
        for (Territory_Pincode_Mapping__c tpm : [
            SELECT Assigned_To__c, Region__c, Branch__c, Territory_Code__c, Business_Unit__c
            FROM Territory_Pincode_Mapping__c WHERE Assigned_To__c IN :userIds
        ]) {
            addTo(regionByUser, tpm.Assigned_To__c, tpm.Region__c);
            addTo(branchByUser, tpm.Assigned_To__c, tpm.Branch__c);
            addTo(sgCodeByUser, tpm.Assigned_To__c, tpm.Territory_Code__c);
            addTo(segmentByUser, tpm.Assigned_To__c, tpm.Business_Unit__c);
        }

        // ---- matching employees (name + region + branch), sorted ---
        List<User> matching = new List<User>();
        for (User u : userById.values()) {
            if (nameF != null && (u.Name == null || !u.Name.toLowerCase().contains(nameF))) { continue; }
            if (regionF != null && !setHas(regionByUser.get(u.Id), regionF)) { continue; }
            if (branchF != null && !setHas(branchByUser.get(u.Id), branchF)) { continue; }
            matching.add(u);
        }
        matching.sort(new UserNameComparator());
        res.totalEmployees = matching.size();
        res.totalPages = (Integer) Math.ceil((Decimal) res.totalEmployees / pageSize);

        // grand totals across all matching employees
        Decimal gBudget = 0, gActual = 0;
        for (User u : matching) {
            gBudget += budgetByUser.containsKey(u.Id) ? budgetByUser.get(u.Id) : 0;
            gActual += userActualTotal(actByUser, u.Id);
        }
        res.totalBudget = round2(gBudget);
        res.totalActuals = round2(gActual);
        res.overallAchieved = (gBudget == 0) ? 0 : round2((gActual / gBudget) * 100);

        if (matching.isEmpty()) { return res; }
        if (pageNumber > res.totalPages) { pageNumber = res.totalPages; res.pageNumber = pageNumber; }
        Integer fromIdx = (pageNumber - 1) * pageSize;
        Integer toIdx = Math.min(fromIdx + pageSize, matching.size());

        for (Integer i = fromIdx; i < toIdx; i++) {
            User u = matching[i];
            PerfRow row = new PerfRow();
            row.employeeName = u.Name;
            row.empCode = u.EmployeeNumber;
            row.sgName = u.Name;                                 // salesperson = the opportunity owner
            row.region = joinSet(regionByUser.get(u.Id));
            row.branch = joinSet(branchByUser.get(u.Id));
            row.sgCode = joinSet(sgCodeByUser.get(u.Id));        // Territory Code
            row.segment = joinSet(segmentByUser.get(u.Id));      // Business Unit

            Decimal budget = budgetByUser.containsKey(u.Id) ? budgetByUser.get(u.Id) : 0;
            row.budgetAvg = round2(budget / 12);

            // one block per division (in divisionCodes order)
            row.divisions = new List<DivBlock>();
            Decimal grand = 0;
            for (String div : res.divisionCodes) {
                DivBlock blk = new DivBlock();
                blk.code = div;
                blk.months = monthList(actByUser, u.Id, div);
                blk.total = round2(sumList(blk.months));
                Decimal base = (baseByUser.containsKey(u.Id) && baseByUser.get(u.Id).containsKey(div))
                    ? baseByUser.get(u.Id).get(div) : 0;
                blk.baseAvg = round2(base / 12);
                row.divisions.add(blk);
                grand += blk.total;
            }
            row.total = round2(grand);
            row.avgSalesPM = round2(grand / 12);
            row.achievedPct = (budget == 0) ? null : round2((row.avgSalesPM / (budget / 12)) * 100);
            res.rows.add(row);
        }
        return res;
    }

    private static List<String> orderedDivisions(Set<String> present) {
        List<String> ordered = new List<String>();
        Set<String> remaining = new Set<String>(present);
        for (Schema.PicklistEntry pe : Opportunity.Division_Code__c.getDescribe().getPicklistValues()) {
            if (pe.isActive() && remaining.contains(pe.getValue())) { ordered.add(pe.getValue()); remaining.remove(pe.getValue()); }
        }
        List<String> leftover = new List<String>(remaining); leftover.sort();
        ordered.addAll(leftover);
        return ordered;
    }
    private static void addTo(Map<Id, Set<String>> m, Id key, String val) {
        if (key == null || String.isBlank(val)) { return; }
        if (!m.containsKey(key)) { m.put(key, new Set<String>()); }
        m.get(key).add(val);
    }
    private static Boolean setHas(Set<String> s, String v) { return s != null && s.contains(v); }
    private static String joinSet(Set<String> vals) {
        if (vals == null || vals.isEmpty()) { return null; }
        List<String> items = new List<String>(vals);
        items.sort();
        return String.join(items, ', ');
    }

    // ---- helpers ----
    private static List<Decimal> monthList(Map<Id, Map<String, Map<Integer, Decimal>>> m, Id uid, String div) {
        List<Decimal> out = new List<Decimal>();
        Map<Integer, Decimal> mm = (m.containsKey(uid) && m.get(uid).containsKey(div)) ? m.get(uid).get(div) : new Map<Integer, Decimal>();
        for (Integer i = 1; i <= 12; i++) { out.add(round2(mm.containsKey(i) ? mm.get(i) : 0)); }
        return out;
    }
    private static Decimal sumList(List<Decimal> l) { Decimal s = 0; for (Decimal d : l) { s += (d == null ? 0 : d); } return s; }
    private static Decimal userActualTotal(Map<Id, Map<String, Map<Integer, Decimal>>> m, Id uid) {
        Decimal s = 0;
        if (m.containsKey(uid)) {
            for (Map<Integer, Decimal> mm : m.get(uid).values()) { for (Decimal d : mm.values()) { s += (d == null ? 0 : d); } }
        }
        return s;
    }
    private static Integer targetCalendarYear(String monthName, Date fyStart) {
        Integer monthNum = MONTHS_FULL.indexOf(monthName) + 1;
        if (monthNum <= 0) { return -1; }
        Integer startMonth = (fyStart != null) ? fyStart.month() : 4;
        Integer baseYear = (fyStart != null) ? fyStart.year() : Date.today().year();
        return (monthNum < startMonth) ? baseYear + 1 : baseYear;
    }
    private static String twoDigit(Integer year) {
        String yy = String.valueOf(Math.mod(year, 100));
        return yy.length() == 1 ? '0' + yy : yy;
    }
    /** SUM() returns null when every row in the group is null; treat that as zero. */
    private static Decimal nz(Decimal d) { return d == null ? 0 : d; }

    /** Invoiced Value (NET of GST) from an AggregateResult carrying amt/disc sums. */
    private static Decimal invoicedValue(AggregateResult ar) {
        return nz((Decimal) ar.get('amt')) - nz((Decimal) ar.get('disc'));
    }

    private static Decimal round2(Decimal d) { return d == null ? 0 : d.setScale(2, System.RoundingMode.HALF_UP); }

    public class UserNameComparator implements Comparator<User> {
        public Integer compare(User a, User b) {
            String an = (a.Name == null) ? '' : a.Name;
            String bn = (b.Name == null) ? '' : b.Name;
            return an.compareTo(bn);
        }
    }
}