/**
 * SalespersonSalesTargetController
 * -----------------------------------------------------------------------------
 * Powers the "Salesperson wise Sales vs Target" report (child of the
 * Outstanding Receivable Statement app).
 *
 * One row per Salesperson (User). For a selected Fiscal Year + Month it pivots,
 * per Division Code:
 *   Target      Σ Monthly_Target__c.Target_Amount__c (User + Division + Month + FY)
 *   OrderValue  Σ Order.Total_Amount__c ("Sales Indent Amount With Discount & Tax")
 *               where Opportunity.OwnerId = user & division, in period
 *   NetSales    Σ Invoice_Line_Item__c (Amount__c − Total_Discount__c)  · net of GST
 *               via Invoice→Order→Opportunity.OwnerId, in period
 *
 * Salesperson attribution = Opportunity Owner. Region = the user's
 * Territory_Pincode_Mapping__c.Region__c. Amounts roll up in corporate currency (INR).
 */
public with sharing class SalespersonSalesTargetController {

    private static final Decimal LAKH = 100000;
    private static final List<String> MONTHS = new List<String>{
        'January','February','March','April','May','June',
        'July','August','September','October','November','December'
    };

    // ---- wrapper types ---------------------------------------------------

    public class SalesResponse {
        @AuraEnabled public List<String> divisionCodes;
        @AuraEnabled public List<SalesRow> rows;
        @AuraEnabled public Integer totalSalespersons;
        @AuraEnabled public Integer pageNumber;
        @AuraEnabled public Integer pageSize;
        @AuraEnabled public Integer totalPages;
        // filter state / options
        @AuraEnabled public List<Option> fiscalYears;
        @AuraEnabled public List<Option> months;
        @AuraEnabled public String selectedFiscalYearId;
        @AuraEnabled public String selectedFiscalYearName;
        @AuraEnabled public String selectedMonth;
        @AuraEnabled public Summary summary;
    }

    public class Option {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
        public Option(String l, String v) { label = l; value = v; }
    }

    public class SalesRow {
        @AuraEnabled public String userId;
        @AuraEnabled public String salesName;
        @AuraEnabled public String region;
        @AuraEnabled public String assignedBranches;      // TPM.Branch__c where user is Assigned_To
        @AuraEnabled public Decimal targetLakhs;          // overall target ÷ 1L
        @AuraEnabled public DivisionCell total;           // grand total across divisions
        @AuraEnabled public Map<String, DivisionCell> cells;
    }

    public class DivisionCell {
        @AuraEnabled public Decimal target;
        @AuraEnabled public Decimal orderValue;
        @AuraEnabled public Decimal netSales;
        @AuraEnabled public Decimal achievementPercent;   // netSales / target * 100
    }

    public class Summary {
        @AuraEnabled public Decimal totalTargetLakhs;
        @AuraEnabled public Decimal totalOrderValue;
        @AuraEnabled public Decimal totalNetSales;
        @AuraEnabled public Decimal achievementPercent;
        @AuraEnabled public Integer salespersonCount;
    }

    // ---- main entry point ------------------------------------------------

    @AuraEnabled(cacheable=true)
    public static SalesResponse getSalesVsTarget(String fiscalYearId, String monthName,
                                                 String salespersonName,
                                                 Integer pageSize, Integer pageNumber) {
        if (pageSize == null || pageSize <= 0) { pageSize = 25; }
        if (pageSize > 200) { pageSize = 200; }
        if (pageNumber == null || pageNumber < 1) { pageNumber = 1; }

        Set<Id> scopeUsers = ReportVisibilityService.userScopeOrThrow();

        SalesResponse res = new SalesResponse();
        res.pageSize = pageSize;
        res.pageNumber = pageNumber;
        res.rows = new List<SalesRow>();
        res.divisionCodes = new List<String>();
        res.totalSalespersons = 0;
        res.totalPages = 0;
        res.summary = new Summary();

        // ---- filter options -----------------------------------------
        List<Fiscal_Year__c> fys = [
            SELECT Id, Name, Start_Date__c, End_Date__c FROM Fiscal_Year__c ORDER BY Start_Date__c DESC
        ];
        res.fiscalYears = new List<Option>();
        Map<Id, Fiscal_Year__c> fyById = new Map<Id, Fiscal_Year__c>();
        for (Fiscal_Year__c fy : fys) {
            res.fiscalYears.add(new Option(fy.Name, fy.Id));
            fyById.put(fy.Id, fy);
        }
        res.months = new List<Option>();
        for (String m : MONTHS) { res.months.add(new Option(m, m)); }

        // default FY = the one containing today, else the most recent
        if (String.isBlank(fiscalYearId) && !fys.isEmpty()) {
            Date today = Date.today();
            Fiscal_Year__c chosen = fys[0];
            for (Fiscal_Year__c fy : fys) {
                if (fy.Start_Date__c != null && fy.End_Date__c != null
                        && today >= fy.Start_Date__c && today <= fy.End_Date__c) {
                    chosen = fy; break;
                }
            }
            fiscalYearId = chosen.Id;
        }
        if (String.isBlank(monthName)) {
            monthName = MONTHS[Date.today().month() - 1];
        }
        res.selectedFiscalYearId = fiscalYearId;
        res.selectedMonth = monthName;
        if (String.isBlank(fiscalYearId) || !fyById.containsKey((Id) fiscalYearId)) {
            return res; // no fiscal years configured
        }
        Fiscal_Year__c fy = fyById.get((Id) fiscalYearId);
        res.selectedFiscalYearName = fy.Name;

        // ---- period [start,end] from FY + month ---------------------
        Integer monthNum = MONTHS.indexOf(monthName) + 1;
        Integer startMonthOfFy = (fy.Start_Date__c != null) ? fy.Start_Date__c.month() : 4;
        Integer baseYear = (fy.Start_Date__c != null) ? fy.Start_Date__c.year() : Date.today().year();
        Integer periodYear = (monthNum < startMonthOfFy) ? baseYear + 1 : baseYear;
        Date startDate = Date.newInstance(periodYear, monthNum, 1);
        Date endDate = startDate.addMonths(1).addDays(-1);

        // ---- 1) targets by user + division --------------------------
        Map<Id, Map<String, Decimal>> targetByUserDiv = new Map<Id, Map<String, Decimal>>();
        Set<Id> allUsers = new Set<Id>();
        Set<String> divisionsPresent = new Set<String>();
        String tq = 'SELECT User__c uid, Division_Code__c div, SUM(Target_Amount__c) t'
            + ' FROM Monthly_Target__c'
            + ' WHERE Fiscal_Year__c = :fiscalYearId AND Month__c = :monthName'
            + ' AND User__c != null AND Division_Code__c != null';
        if (scopeUsers != null) { tq += ' AND User__c IN :scopeUsers'; }
        tq += ' GROUP BY User__c, Division_Code__c';
        for (AggregateResult ar : (List<AggregateResult>) Database.query(tq)) {
            Id uid = (Id) ar.get('uid');
            String div = (String) ar.get('div');
            Decimal t = (Decimal) ar.get('t');
            addNested(targetByUserDiv, uid, div, t);
            allUsers.add(uid);
            divisionsPresent.add(div);
        }

        // Opportunity stages whose orders/invoices are NOT counted as sales.
        Set<String> excludedStages = new Set<String>{
            'Discovery', 'Sampling', 'Pricing', 'Quote', 'Closed Lost'
        };

        // ---- 2) order value (Sales Value) by opportunity owner + division ---------
        //          each order's Total_Amount__c counted in the month its INVOICE
        //          falls (aligns Sales Value with Invoiced Value), non-excluded stage
        Map<Id, Map<String, Decimal>> orderByUserDiv = new Map<Id, Map<String, Decimal>>();
        Map<Id, Order> ordSeenSp = new Map<Id, Order>();
        String oq = 'SELECT Order__c, Order__r.Total_Amount__c,'
            + ' Order__r.Opportunity.OwnerId, Order__r.Opportunity.Division_Code__c'
            + ' FROM Invoice__c'
            + ' WHERE Inv_Date__c >= :startDate AND Inv_Date__c <= :endDate'
            + ' AND Order__r.Opportunity.OwnerId != null'
            + ' AND Order__r.Opportunity.Division_Code__c != null'
            + ' AND Order__r.Opportunity.StageName NOT IN :excludedStages';
        if (scopeUsers != null) { oq += ' AND Order__r.Opportunity.OwnerId IN :scopeUsers'; }
        for (Invoice__c inv : (List<Invoice__c>) Database.query(oq)) {
            if (inv.Order__c != null) { ordSeenSp.put(inv.Order__c, inv.Order__r); }
        }
        for (Order o : ordSeenSp.values()) {
            Id uid = o.Opportunity.OwnerId;
            String div = o.Opportunity.Division_Code__c;
            addNested(orderByUserDiv, uid, div, o.Total_Amount__c == null ? 0 : o.Total_Amount__c);
            allUsers.add(uid);
            divisionsPresent.add(div);
        }

        // ---- 3) net sales (Invoiced Value) by opportunity owner + division -----------
        //          Invoiced Value = Σ (Amount − Total Discount)   ·   NET of GST.
        //          Only non-excluded Opportunity stages count.
        Map<Id, Map<String, Decimal>> netByUserDiv = new Map<Id, Map<String, Decimal>>();
        String nq = 'SELECT Invoice__r.Order__r.Opportunity.OwnerId uid,'
            + ' Invoice__r.Order__r.Opportunity.Division_Code__c div,'
            + ' SUM(Amount__c) amt,'
            + ' SUM(Total_Discount__c) disc'
            + ' FROM Invoice_Line_Item__c'
            + ' WHERE Invoice__r.Order__r.Opportunity.OwnerId != null'
            + ' AND Invoice__r.Order__r.Opportunity.Division_Code__c != null'
            + ' AND Invoice__r.Order__r.Opportunity.StageName NOT IN :excludedStages'
            + ' AND Invoice__r.Inv_Date__c >= :startDate AND Invoice__r.Inv_Date__c <= :endDate';
        if (scopeUsers != null) { nq += ' AND Invoice__r.Order__r.Opportunity.OwnerId IN :scopeUsers'; }
        nq += ' GROUP BY Invoice__r.Order__r.Opportunity.OwnerId,'
            + ' Invoice__r.Order__r.Opportunity.Division_Code__c';
        for (AggregateResult ar : (List<AggregateResult>) Database.query(nq)) {
            Id uid = (Id) ar.get('uid');
            String div = (String) ar.get('div');
            Decimal ns = nz((Decimal) ar.get('amt')) - nz((Decimal) ar.get('disc'));
            addNested(netByUserDiv, uid, div, ns);
            allUsers.add(uid);
            divisionsPresent.add(div);
        }

        if (allUsers.isEmpty()) {
            res.divisionCodes = orderedDivisions(divisionsPresent);
            return res;
        }

        // ---- division column order ----------------------------------
        res.divisionCodes = orderedDivisions(divisionsPresent);

        // ---- 4) matching users (name filter), sorted, paginated -----
        String nameFilter = String.isBlank(salespersonName) ? null : '%' + salespersonName.trim() + '%';
        List<User> matchingUsers = (nameFilter == null)
            ? [SELECT Id, Name FROM User WHERE Id IN :allUsers ORDER BY Name]
            : [SELECT Id, Name FROM User WHERE Id IN :allUsers AND Name LIKE :nameFilter ORDER BY Name];

        res.totalSalespersons = matchingUsers.size();
        res.totalPages = (Integer) Math.ceil((Decimal) res.totalSalespersons / pageSize);

        // ---- 5) grand-total summary across ALL matching users -------
        Decimal sumTarget = 0, sumOrder = 0, sumNet = 0;
        for (User u : matchingUsers) {
            sumTarget += totalOf(targetByUserDiv, u.Id);
            sumOrder += totalOf(orderByUserDiv, u.Id);
            sumNet += totalOf(netByUserDiv, u.Id);
        }
        res.summary.totalTargetLakhs = round2(sumTarget / LAKH);
        res.summary.totalOrderValue = round2(sumOrder);
        res.summary.totalNetSales = round2(sumNet);
        res.summary.achievementPercent = (sumTarget == 0) ? 0 : round2((sumNet / sumTarget) * 100);
        res.summary.salespersonCount = res.totalSalespersons;

        if (matchingUsers.isEmpty()) { return res; }
        if (pageNumber > res.totalPages) { pageNumber = res.totalPages; res.pageNumber = pageNumber; }

        Integer fromIdx = (pageNumber - 1) * pageSize;
        Integer toIdx = Math.min(fromIdx + pageSize, matchingUsers.size());
        List<User> pageUsers = new List<User>();
        Set<Id> pageUserIds = new Set<Id>();
        for (Integer i = fromIdx; i < toIdx; i++) {
            pageUsers.add(matchingUsers[i]);
            pageUserIds.add(matchingUsers[i].Id);
        }

        // ---- 6) region + ASSIGNED branches per page user ------------
        //   Assigned branches = every Territory Pincode Mapping this user is
        //   Assigned_To, i.e. the branches they are responsible for.
        Map<Id, Set<String>> regionByUser = new Map<Id, Set<String>>();
        Map<Id, Set<String>> assignedBranchByUser = new Map<Id, Set<String>>();
        for (Territory_Pincode_Mapping__c tpm : [
            SELECT Assigned_To__c, Region__c, Branch__c
            FROM Territory_Pincode_Mapping__c
            WHERE Assigned_To__c IN :pageUserIds
        ]) {
            if (String.isNotBlank(tpm.Region__c)) {
                if (!regionByUser.containsKey(tpm.Assigned_To__c)) {
                    regionByUser.put(tpm.Assigned_To__c, new Set<String>());
                }
                regionByUser.get(tpm.Assigned_To__c).add(tpm.Region__c);
            }
            if (String.isNotBlank(tpm.Branch__c)) {
                if (!assignedBranchByUser.containsKey(tpm.Assigned_To__c)) {
                    assignedBranchByUser.put(tpm.Assigned_To__c, new Set<String>());
                }
                assignedBranchByUser.get(tpm.Assigned_To__c).add(tpm.Branch__c);
            }
        }

        // ---- 7) build rows ------------------------------------------
        for (User u : pageUsers) {
            SalesRow row = new SalesRow();
            row.userId = u.Id;
            row.salesName = u.Name;
            if (regionByUser.containsKey(u.Id)) {
                List<String> regs = new List<String>(regionByUser.get(u.Id));
                regs.sort();
                row.region = String.join(regs, ', ');
            }
            row.assignedBranches = joinSorted(assignedBranchByUser.get(u.Id));
            row.cells = new Map<String, DivisionCell>();

            Decimal rowTarget = 0, rowOrder = 0, rowNet = 0;
            for (String div : res.divisionCodes) {
                Decimal t = nestedVal(targetByUserDiv, u.Id, div);
                Decimal ov = nestedVal(orderByUserDiv, u.Id, div);
                Decimal ns = nestedVal(netByUserDiv, u.Id, div);
                if (t == 0 && ov == 0 && ns == 0) { continue; } // blank cell

                DivisionCell c = new DivisionCell();
                c.target = round2(t);
                c.orderValue = round2(ov);
                c.netSales = round2(ns);
                c.achievementPercent = (t == 0) ? null : round2((ns / t) * 100);
                row.cells.put(div, c);
                rowTarget += t; rowOrder += ov; rowNet += ns;
            }

            DivisionCell tot = new DivisionCell();
            tot.target = round2(rowTarget);
            tot.orderValue = round2(rowOrder);
            tot.netSales = round2(rowNet);
            tot.achievementPercent = (rowTarget == 0) ? null : round2((rowNet / rowTarget) * 100);
            row.total = tot;
            row.targetLakhs = round2(rowTarget / LAKH);

            res.rows.add(row);
        }

        return res;
    }

    // ------------------------------------------------------------ helpers

    /** SUM() returns null when every row in the group is null; treat that as zero. */
    private static Decimal nz(Decimal d) {
        return d == null ? 0 : d;
    }

    private static void addNested(Map<Id, Map<String, Decimal>> m, Id uid, String div, Decimal val) {
        if (val == null) { val = 0; }
        if (!m.containsKey(uid)) { m.put(uid, new Map<String, Decimal>()); }
        Map<String, Decimal> byDiv = m.get(uid);
        byDiv.put(div, (byDiv.containsKey(div) ? byDiv.get(div) : 0) + val);
    }

    private static Decimal nestedVal(Map<Id, Map<String, Decimal>> m, Id uid, String div) {
        if (m.containsKey(uid) && m.get(uid).containsKey(div)) { return m.get(uid).get(div); }
        return 0;
    }

    private static Decimal totalOf(Map<Id, Map<String, Decimal>> m, Id uid) {
        Decimal sum = 0;
        if (m.containsKey(uid)) {
            for (Decimal v : m.get(uid).values()) { sum += (v == null ? 0 : v); }
        }
        return sum;
    }

    private static List<String> orderedDivisions(Set<String> present) {
        List<String> ordered = new List<String>();
        Set<String> remaining = new Set<String>(present);
        for (String code : activeDivisionCodes()) {
            if (remaining.contains(code)) { ordered.add(code); remaining.remove(code); }
        }
        List<String> leftovers = new List<String>(remaining);
        leftovers.sort();
        ordered.addAll(leftovers);
        return ordered;
    }

    private static List<String> activeDivisionCodes() {
        List<String> codes = new List<String>();
        for (Schema.PicklistEntry pe : Opportunity.Division_Code__c.getDescribe().getPicklistValues()) {
            if (pe.isActive()) { codes.add(pe.getValue()); }
        }
        codes.sort();
        return codes;
    }

    private static Decimal round2(Decimal d) {
        return d == null ? null : d.setScale(2, System.RoundingMode.HALF_UP);
    }

    /** Sorted, comma-separated string from a set (null/empty -> null). */
    private static String joinSorted(Set<String> vals) {
        if (vals == null || vals.isEmpty()) { return null; }
        List<String> items = new List<String>(vals);
        items.sort();
        return String.join(items, ', ');
    }
}