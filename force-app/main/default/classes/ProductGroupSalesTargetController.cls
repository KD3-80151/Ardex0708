/**
 * ProductGroupSalesTargetController
 * -----------------------------------------------------------------------------
 * Powers the "Product Group Sales vs Target" report. One flat row per
 * Salesperson × Division Code (product group) with Sales Target, Actuals and
 * % Achievement for the selected Fiscal Year + Month.
 *
 * Target  = Σ Monthly_Target__c.Target_Amount__c (User + Division + Month + FY)
 * Actuals = Invoiced Value: Σ Invoice_Line_Item__c (Amount__c − Total_Discount__c
 *           + SGST_Amount__c + CGST_Amount__c + IGST_Amount__c + Cess_Value__c)
 *           via Invoice→Order→Opportunity.OwnerId for the same division, in the period.
 *
 * Opportunity stages that are not real sales are excluded, matching
 * SalespersonSalesTarget / RegionOfficeSales / CustomerSalesSummary so the
 * reports reconcile.
 */
public with sharing class ProductGroupSalesTargetController {

    // Opportunity stages whose invoices are NOT counted as sales.
    // Kept identical to the other sales reports — change all of them together.
    private static final Set<String> EXCLUDED_STAGES = new Set<String>{
        'Discovery', 'Sampling', 'Pricing', 'Quote', 'Closed Lost'
    };

    private static final List<String> MONTHS = new List<String>{
        'January','February','March','April','May','June',
        'July','August','September','October','November','December'
    };

    public class TargetResponse {
        @AuraEnabled public List<TargetRow> rows;
        @AuraEnabled public Integer totalRows;
        @AuraEnabled public Integer pageNumber;
        @AuraEnabled public Integer pageSize;
        @AuraEnabled public Integer totalPages;
        @AuraEnabled public List<Option> fiscalYears;
        @AuraEnabled public List<Option> months;
        @AuraEnabled public String selectedFiscalYearId;
        @AuraEnabled public String selectedFiscalYearName;
        @AuraEnabled public String selectedMonth;
        @AuraEnabled public Decimal totalTarget;
        @AuraEnabled public Decimal totalActuals;
        @AuraEnabled public Decimal overallAchievement;
    }

    public class Option {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
        public Option(String l, String v) { label = l; value = v; }
    }

    public class TargetRow {
        @AuraEnabled public String salesUserCode;
        @AuraEnabled public String salesUserName;
        @AuraEnabled public String branch;
        @AuraEnabled public String region;
        @AuraEnabled public String divisionCode;
        @AuraEnabled public Decimal salesTarget;
        @AuraEnabled public Decimal actuals;
        @AuraEnabled public Decimal achievementPercent;
    }

    @AuraEnabled(cacheable=true)
    public static TargetResponse getTargetVsActuals(String fiscalYearId, String monthName,
                                                    String salespersonName,
                                                    Integer pageSize, Integer pageNumber) {
        if (pageSize == null || pageSize <= 0) { pageSize = 25; }
        if (pageSize > 200) { pageSize = 200; }
        if (pageNumber == null || pageNumber < 1) { pageNumber = 1; }
        String nameF = String.isBlank(salespersonName) ? null : salespersonName.trim().toLowerCase();

        Set<Id> scopeUsers = ReportVisibilityService.userScopeOrThrow();

        TargetResponse res = new TargetResponse();
        res.pageSize = pageSize;
        res.pageNumber = pageNumber;
        res.rows = new List<TargetRow>();
        res.totalRows = 0;
        res.totalPages = 0;
        res.totalTarget = 0;
        res.totalActuals = 0;
        res.overallAchievement = 0;

        // ---- filter options + period --------------------------------
        List<Fiscal_Year__c> fys = [
            SELECT Id, Name, Start_Date__c, End_Date__c FROM Fiscal_Year__c ORDER BY Start_Date__c DESC
        ];
        res.fiscalYears = new List<Option>();
        Map<Id, Fiscal_Year__c> fyById = new Map<Id, Fiscal_Year__c>();
        for (Fiscal_Year__c fy : fys) { res.fiscalYears.add(new Option(fy.Name, fy.Id)); fyById.put(fy.Id, fy); }
        res.months = new List<Option>();
        for (String m : MONTHS) { res.months.add(new Option(m, m)); }

        if (String.isBlank(fiscalYearId) && !fys.isEmpty()) {
            Date today = Date.today();
            Fiscal_Year__c chosen = fys[0];
            for (Fiscal_Year__c fy : fys) {
                if (fy.Start_Date__c != null && fy.End_Date__c != null
                        && today >= fy.Start_Date__c && today <= fy.End_Date__c) { chosen = fy; break; }
            }
            fiscalYearId = chosen.Id;
        }
        if (String.isBlank(monthName)) { monthName = MONTHS[Date.today().month() - 1]; }
        res.selectedFiscalYearId = fiscalYearId;
        res.selectedMonth = monthName;
        if (String.isBlank(fiscalYearId) || !fyById.containsKey((Id) fiscalYearId)) { return res; }
        Fiscal_Year__c fy = fyById.get((Id) fiscalYearId);
        res.selectedFiscalYearName = fy.Name;

        Integer monthNum = MONTHS.indexOf(monthName) + 1;
        Integer startMonthOfFy = (fy.Start_Date__c != null) ? fy.Start_Date__c.month() : 4;
        Integer baseYear = (fy.Start_Date__c != null) ? fy.Start_Date__c.year() : Date.today().year();
        Integer periodYear = (monthNum < startMonthOfFy) ? baseYear + 1 : baseYear;
        Date startDate = Date.newInstance(periodYear, monthNum, 1);
        Date endDate = startDate.addMonths(1).addDays(-1);

        // ---- targets by user + division -----------------------------
        Map<String, Decimal> targetMap = new Map<String, Decimal>();  // userId|div
        Set<Id> userIds = new Set<Id>();
        String tq = 'SELECT User__c uid, Division_Code__c div, SUM(Target_Amount__c) t'
            + ' FROM Monthly_Target__c'
            + ' WHERE Fiscal_Year__c = :fiscalYearId AND Month__c = :monthName'
            + ' AND User__c != null AND Division_Code__c != null';
        if (scopeUsers != null) { tq += ' AND User__c IN :scopeUsers'; }
        tq += ' GROUP BY User__c, Division_Code__c';
        for (AggregateResult ar : (List<AggregateResult>) Database.query(tq)) {
            Id uid = (Id) ar.get('uid');
            targetMap.put(uid + '|' + (String) ar.get('div'), (Decimal) ar.get('t'));
            userIds.add(uid);
        }

        // ---- actuals (Invoiced Value) by opp owner + division --------
        //          Invoiced Value = Σ (Amount − Total Discount + SGST + CGST + IGST + Cess).
        //          SOQL cannot evaluate an expression inside SUM(), but Σ(a−b+c) ≡ Σa − Σb + Σc,
        //          so each component is summed separately and combined below.
        Map<String, Decimal> actualMap = new Map<String, Decimal>();
        String aq = 'SELECT Invoice__r.Order__r.Opportunity.OwnerId uid,'
            + ' Invoice__r.Order__r.Opportunity.Division_Code__c div,'
            + ' SUM(Amount__c) amt,'
            + ' SUM(Total_Discount__c) disc,'
            + ' SUM(SGST_Amount__c) sgst,'
            + ' SUM(CGST_Amount__c) cgst,'
            + ' SUM(IGST_Amount__c) igst,'
            + ' SUM(Cess_Value__c) cess'
            + ' FROM Invoice_Line_Item__c'
            + ' WHERE Invoice__r.Order__r.Opportunity.OwnerId != null'
            + ' AND Invoice__r.Order__r.Opportunity.Division_Code__c != null'
            + ' AND Invoice__r.Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES'
            + ' AND Invoice__r.Inv_Date__c >= :startDate AND Invoice__r.Inv_Date__c <= :endDate';
        if (scopeUsers != null) { aq += ' AND Invoice__r.Order__r.Opportunity.OwnerId IN :scopeUsers'; }
        aq += ' GROUP BY Invoice__r.Order__r.Opportunity.OwnerId,'
            + ' Invoice__r.Order__r.Opportunity.Division_Code__c';
        for (AggregateResult ar : (List<AggregateResult>) Database.query(aq)) {
            Id uid = (Id) ar.get('uid');
            Decimal ns = nz((Decimal) ar.get('amt'))
                       - nz((Decimal) ar.get('disc'))
                       + nz((Decimal) ar.get('sgst'))
                       + nz((Decimal) ar.get('cgst'))
                       + nz((Decimal) ar.get('igst'))
                       + nz((Decimal) ar.get('cess'));
            actualMap.put(uid + '|' + (String) ar.get('div'), ns);
            userIds.add(uid);
        }

        if (userIds.isEmpty()) { return res; }

        // ---- user details (code + name) -----------------------------
        Map<Id, User> userById = new Map<Id, User>([
            SELECT Id, Name, EmployeeNumber FROM User WHERE Id IN :userIds
        ]);

        // ---- region / branch per user (via territory assignment) ----
        Map<Id, Set<String>> regionByUser = new Map<Id, Set<String>>();
        Map<Id, Set<String>> branchByUser = new Map<Id, Set<String>>();
        for (Territory_Pincode_Mapping__c tpm : [
            SELECT Assigned_To__c, Region__c, Territory_Zone_Name__c
            FROM Territory_Pincode_Mapping__c
            WHERE Assigned_To__c IN :userIds
        ]) {
            if (String.isNotBlank(tpm.Region__c)) {
                if (!regionByUser.containsKey(tpm.Assigned_To__c)) { regionByUser.put(tpm.Assigned_To__c, new Set<String>()); }
                regionByUser.get(tpm.Assigned_To__c).add(tpm.Region__c);
            }
            if (String.isNotBlank(tpm.Territory_Zone_Name__c)) {
                if (!branchByUser.containsKey(tpm.Assigned_To__c)) { branchByUser.put(tpm.Assigned_To__c, new Set<String>()); }
                branchByUser.get(tpm.Assigned_To__c).add(tpm.Territory_Zone_Name__c);
            }
        }

        // ---- build all rows (union of keys), apply name filter -------
        Set<String> allKeys = new Set<String>();
        allKeys.addAll(targetMap.keySet());
        allKeys.addAll(actualMap.keySet());

        List<TargetRow> allRows = new List<TargetRow>();
        Decimal gTarget = 0, gActual = 0;
        for (String key : allKeys) {
            List<String> parts = key.split('\\|');
            Id uid = (Id) parts[0];
            String div = parts[1];
            User u = userById.get(uid);
            if (u == null) { continue; }
            if (nameF != null && (u.Name == null || !u.Name.toLowerCase().contains(nameF))) { continue; }

            Decimal target = targetMap.containsKey(key) ? targetMap.get(key) : 0;
            Decimal actual = actualMap.containsKey(key) ? actualMap.get(key) : 0;
            if (target == null) { target = 0; }
            if (actual == null) { actual = 0; }

            TargetRow row = new TargetRow();
            row.salesUserCode = u.EmployeeNumber;
            row.salesUserName = u.Name;
            row.divisionCode = div;
            row.salesTarget = round2(target);
            row.actuals = round2(actual);
            row.achievementPercent = (target == 0) ? null : round2((actual / target) * 100);
            if (regionByUser.containsKey(uid)) {
                List<String> r = new List<String>(regionByUser.get(uid)); r.sort();
                row.region = String.join(r, ', ');
            }
            if (branchByUser.containsKey(uid)) {
                List<String> b = new List<String>(branchByUser.get(uid)); b.sort();
                row.branch = String.join(b, ', ');
            }
            allRows.add(row);
            gTarget += target; gActual += actual;
        }

        res.totalTarget = round2(gTarget);
        res.totalActuals = round2(gActual);
        res.overallAchievement = (gTarget == 0) ? 0 : round2((gActual / gTarget) * 100);

        allRows.sort(new RowComparator());
        res.totalRows = allRows.size();
        res.totalPages = (Integer) Math.ceil((Decimal) res.totalRows / pageSize);
        if (allRows.isEmpty()) { return res; }
        if (pageNumber > res.totalPages) { pageNumber = res.totalPages; res.pageNumber = pageNumber; }

        Integer fromIdx = (pageNumber - 1) * pageSize;
        Integer toIdx = Math.min(fromIdx + pageSize, allRows.size());
        for (Integer i = fromIdx; i < toIdx; i++) { res.rows.add(allRows[i]); }
        return res;
    }

    public class RowComparator implements Comparator<TargetRow> {
        public Integer compare(TargetRow a, TargetRow b) {
            String an = (a.salesUserName == null) ? '' : a.salesUserName;
            String bn = (b.salesUserName == null) ? '' : b.salesUserName;
            Integer c = an.compareTo(bn);
            if (c != 0) { return c; }
            String ad = (a.divisionCode == null) ? '' : a.divisionCode;
            String bd = (b.divisionCode == null) ? '' : b.divisionCode;
            return ad.compareTo(bd);
        }
    }

    /** SUM() returns null when every row in the group is null; treat that as zero. */
    private static Decimal nz(Decimal d) { return d == null ? 0 : d; }

    private static Decimal round2(Decimal d) { return d == null ? null : d.setScale(2, System.RoundingMode.HALF_UP); }
}