/**
 * DealerBillingController
 * -----------------------------------------------------------------------------
 * Powers the "New Dealer (05+08) Billed" report (Dealer Report section).
 * One row per Dealer (Account with record type Channel partner) that has billing
 * in divisions 05 or 08 for the selected calendar year, with Jan..Dec monthly
 * billed Invoiced Value and a row total.
 *
 * Invoiced Value = Σ Invoice_Line_Item__c (Amount__c − Total_Discount__c
 *   + SGST_Amount__c + CGST_Amount__c + IGST_Amount__c + Cess_Value__c),
 * matching the Salesperson / Region / Customer reports.
 *
 * NOTE: unlike those three reports, this one does NOT filter on Opportunity
 * stage — every dealer invoice in divisions 05/08 counts regardless of stage.
 */
public with sharing class DealerBillingController {

    private static final String RT_DEALER = 'Channel_partner';
    private static final List<String> DIVISIONS = new List<String>{ '05', '08' };
    private static final String BU_RI = 'Retail and Institutional';
    private static final String ROLE_II = 'Sales I and I';
    private static final String ROLE_RI = 'Sales R and I';
    private static final List<String> MON = new List<String>{
        'Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'
    };

    public class DealerResponse {
        @AuraEnabled public List<String> monthLabels;    // Jan-YY .. Dec-YY
        @AuraEnabled public List<DealerRow> rows;
        @AuraEnabled public Integer totalDealers;
        @AuraEnabled public Integer pageNumber;
        @AuraEnabled public Integer pageSize;
        @AuraEnabled public Integer totalPages;
        @AuraEnabled public List<Option> years;
        @AuraEnabled public String selectedYear;
        @AuraEnabled public Decimal grandTotal;
    }

    public class Option {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
        public Option(String l, String v) { label = l; value = v; }
    }

    public class DealerRow {
        @AuraEnabled public String custCode;
        @AuraEnabled public String dealerName;
        @AuraEnabled public String city;
        @AuraEnabled public String sgCode;          // AccountTeamMember.Territory_Code__c
        @AuraEnabled public String salesGroupName;  // AccountTeamMember salesperson (SG Name)
        @AuraEnabled public String branch;          // AccountTeamMember.Branch__c
        @AuraEnabled public String region;
        @AuraEnabled public Date dealerCreatedDate; // Account CreatedDate
        @AuraEnabled public List<Decimal> months;   // 12 values
        @AuraEnabled public Decimal total;
    }

    /** Distinct salesperson names (SG Name) from dealer account teams, for the filter dropdown. */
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
    public static DealerResponse getDealerBilling(String yearStr, String dealerCode,
                                                  String dealerName, String salesperson,
                                                  Integer pageSize, Integer pageNumber) {
        if (pageSize == null || pageSize <= 0) { pageSize = 25; }
        if (pageSize > 200) { pageSize = 200; }
        if (pageNumber == null || pageNumber < 1) { pageNumber = 1; }
        Set<Id> scopeAccts = ReportVisibilityService.accountScopeOrThrow();

        String codeF = String.isBlank(dealerCode) ? null : '%' + dealerCode.trim() + '%';
        String nameF = String.isBlank(dealerName) ? null : '%' + dealerName.trim() + '%';

        DealerResponse res = new DealerResponse();
        res.pageSize = pageSize;
        res.pageNumber = pageNumber;
        res.rows = new List<DealerRow>();
        res.totalDealers = 0;
        res.totalPages = 0;
        res.grandTotal = 0;
        res.years = new List<Option>();

        // ---- year options (from dealer billing in 05/08) ------------
        List<Integer> years = new List<Integer>();
        for (AggregateResult ar : [
            SELECT CALENDAR_YEAR(Invoice__r.Inv_Date__c) yr
            FROM Invoice_Line_Item__c
            WHERE Invoice__r.Order__r.Opportunity.Division_Code__c IN :DIVISIONS
              AND Invoice__r.Order__r.Account.RecordType.DeveloperName = :RT_DEALER
              AND Invoice__r.Inv_Date__c != null
            GROUP BY CALENDAR_YEAR(Invoice__r.Inv_Date__c)
            ORDER BY CALENDAR_YEAR(Invoice__r.Inv_Date__c) DESC
        ]) {
            years.add((Integer) ar.get('yr'));
        }
        // Always offer the current & last year so the dynamic default is selectable.
        Integer curYear = Date.today().year();
        Set<Integer> yrSet = new Set<Integer>(years);
        yrSet.add(curYear);
        yrSet.add(curYear - 1);
        List<Integer> yearList = new List<Integer>(yrSet);
        yearList.sort();
        for (Integer i = yearList.size() - 1; i >= 0; i--) {
            res.years.add(new Option(String.valueOf(yearList[i]), String.valueOf(yearList[i])));
        }

        // Default = current year (dynamic).
        Integer selYear = String.isNotBlank(yearStr) ? Integer.valueOf(yearStr) : curYear;
        res.selectedYear = String.valueOf(selYear);

        String yy = String.valueOf(Math.mod(selYear, 100));
        if (yy.length() == 1) { yy = '0' + yy; }
        res.monthLabels = new List<String>();
        for (String m : MON) { res.monthLabels.add(m + '-' + yy); }

        Date yearStart = Date.newInstance(selYear, 1, 1);
        Date yearEnd = Date.newInstance(selYear, 12, 31);

        // ---- invoiced value by dealer + calendar month --------------
        //          Invoiced Value = Σ (Amount − Total Discount)  ·  NET of GST.
        Map<Id, Map<Integer, Decimal>> byAccMonth = new Map<Id, Map<Integer, Decimal>>();
        Set<Id> accSet = new Set<Id>();
        String ilQ = 'SELECT Invoice__r.Order__r.AccountId acc, CALENDAR_MONTH(Invoice__r.Inv_Date__c) mth, '
            + 'SUM(Amount__c) amt, '
            + 'SUM(Total_Discount__c) disc '
            + 'FROM Invoice_Line_Item__c '
            + 'WHERE Invoice__r.Order__r.Opportunity.Division_Code__c IN :DIVISIONS '
            + 'AND Invoice__r.Order__r.Account.RecordType.DeveloperName = :RT_DEALER '
            + 'AND Invoice__r.Inv_Date__c >= :yearStart AND Invoice__r.Inv_Date__c <= :yearEnd';
        if (scopeAccts != null) { ilQ += ' AND Invoice__r.Order__r.AccountId IN :scopeAccts'; }
        ilQ += ' GROUP BY Invoice__r.Order__r.AccountId, CALENDAR_MONTH(Invoice__r.Inv_Date__c)';
        for (AggregateResult ar : (List<AggregateResult>) Database.query(ilQ)) {
            Id acc = (Id) ar.get('acc');
            Integer mth = (Integer) ar.get('mth');
            Decimal amt = nz((Decimal) ar.get('amt')) - nz((Decimal) ar.get('disc'));
            if (!byAccMonth.containsKey(acc)) { byAccMonth.put(acc, new Map<Integer, Decimal>()); }
            byAccMonth.get(acc).put(mth, amt);
            accSet.add(acc);
        }
        if (accSet.isEmpty()) { return res; }

        // ---- SG Name (salesperson) filter -> restrict dealer accounts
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

        // ---- matching dealers (filters), sorted, paginated ---------
        List<Account> allAccts;
        if (codeF == null && nameF == null) {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingCity, BillingPostalCode, CreatedDate
                        FROM Account WHERE Id IN :accSet ORDER BY Name];
        } else if (codeF != null && nameF == null) {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingCity, BillingPostalCode, CreatedDate
                        FROM Account WHERE Id IN :accSet AND SAP_Customer_Code__c LIKE :codeF ORDER BY Name];
        } else if (codeF == null && nameF != null) {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingCity, BillingPostalCode, CreatedDate
                        FROM Account WHERE Id IN :accSet AND Name LIKE :nameF ORDER BY Name];
        } else {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingCity, BillingPostalCode, CreatedDate
                        FROM Account WHERE Id IN :accSet AND SAP_Customer_Code__c LIKE :codeF AND Name LIKE :nameF ORDER BY Name];
        }

        res.totalDealers = allAccts.size();
        res.totalPages = (Integer) Math.ceil((Decimal) res.totalDealers / pageSize);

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

        // ---- region by pincode (05/08 -> R&I) ----------------------
        Map<String, Set<String>> regionByPin = new Map<String, Set<String>>();
        if (!pincodes.isEmpty()) {
            for (Territory_Pincode_Mapping__c tpm : [
                SELECT Pincode__c, Region__c
                FROM Territory_Pincode_Mapping__c
                WHERE Pincode__c IN :pincodes AND Business_Unit__c = :BU_RI AND Region__c != null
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
            DealerRow row = new DealerRow();
            row.custCode = acc.SAP_Customer_Code__c;
            row.dealerName = acc.Name;
            row.city = acc.BillingCity;
            row.dealerCreatedDate = (acc.CreatedDate != null) ? acc.CreatedDate.date() : null;
            row.sgCode = joinSet(sgCodeByAcc.get(acc.Id));
            row.salesGroupName = joinSet(spNameByAcc.get(acc.Id));
            row.branch = joinSet(branchByAcc.get(acc.Id));
            row.months = new List<Decimal>();
            Decimal rowTotal = 0;
            Map<Integer, Decimal> mm = byAccMonth.containsKey(acc.Id) ? byAccMonth.get(acc.Id) : new Map<Integer, Decimal>();
            for (Integer m = 1; m <= 12; m++) {
                Decimal v = mm.containsKey(m) ? mm.get(m) : 0;
                row.months.add(round2(v));
                rowTotal += v;
            }
            row.total = round2(rowTotal);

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

    /** SUM() returns null when every row in the group is null; treat that as zero. */
    private static Decimal nz(Decimal d) { return d == null ? 0 : d; }

    private static Decimal round2(Decimal d) { return d == null ? 0 : d.setScale(2, System.RoundingMode.HALF_UP); }
}