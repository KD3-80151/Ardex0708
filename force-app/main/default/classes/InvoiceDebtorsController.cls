/**
 * InvoiceDebtorsController
 * -----------------------------------------------------------------------------
 * Powers the "Invoice wise Debtors Ageing" report (child of the Outstanding
 * Receivable Statement app). One row per OPEN invoice document
 * (Outstanding_Received_Amount__c > 0), with SAP-style columns and the
 * outstanding amount dropped into the calendar-month bucket of its due date.
 */
public with sharing class InvoiceDebtorsController {

    private static final String BU_II = 'Infrastructure and Industrial';
    private static final String BU_RI = 'Retail and Institutional';
    private static final String ROLE_II = 'Sales I and I';
    private static final String ROLE_RI = 'Sales R and I';
    private static final Set<String> II_DIVS = new Set<String>{ '02', '23' };
    private static final List<String> MONTHS = new List<String>{
        'January','February','March','April','May','June',
        'July','August','September','October','November','December'
    };

    // ---- wrapper types ---------------------------------------------------

    public class DebtorsResponse {
        @AuraEnabled public List<String> bucketLabels;   // dynamic month buckets
        @AuraEnabled public List<DebtorRow> rows;
        @AuraEnabled public Integer totalInvoices;
        @AuraEnabled public Integer pageNumber;
        @AuraEnabled public Integer pageSize;
        @AuraEnabled public Integer totalPages;
        @AuraEnabled public Decimal totalAmount;
        @AuraEnabled public Decimal overdueAmount;
    }

    public class DebtorRow {
        @AuraEnabled public String cCode;
        @AuraEnabled public String customerName;
        @AuraEnabled public String division;
        @AuraEnabled public String salesOffice;
        @AuraEnabled public String soName;
        @AuraEnabled public String region;
        @AuraEnabled public String sgCode;         // blank for now
        @AuraEnabled public String salesPerson;
        @AuraEnabled public String documentType;
        @AuraEnabled public String documentNumber;
        @AuraEnabled public Date documentDate;
        @AuraEnabled public Date postingDate;
        @AuraEnabled public String specialGL;
        @AuraEnabled public Decimal creditDays;
        @AuraEnabled public Date dueDate;
        @AuraEnabled public Decimal amount;
        @AuraEnabled public Integer osDueDays;
        @AuraEnabled public Map<String, Decimal> buckets;
    }

    @AuraEnabled(cacheable=true)
    public static DebtorsResponse getDebtors(String customerCode, String customerName,
                                             String region, String branch,
                                             Integer pageSize, Integer pageNumber) {
        if (pageSize == null || pageSize <= 0) { pageSize = 25; }
        if (pageSize > 200) { pageSize = 200; }
        if (pageNumber == null || pageNumber < 1) { pageNumber = 1; }

        Set<Id> scopeAccts = ReportVisibilityService.accountScopeOrThrow();

        String codeF = String.isBlank(customerCode) ? null : '%' + customerCode.trim() + '%';
        String nameF = String.isBlank(customerName) ? null : '%' + customerName.trim() + '%';

        DebtorsResponse res = new DebtorsResponse();
        res.pageSize = pageSize;
        res.pageNumber = pageNumber;
        res.rows = new List<DebtorRow>();
        res.totalInvoices = 0;
        res.totalPages = 0;
        res.totalAmount = 0;
        res.overdueAmount = 0;
        res.bucketLabels = buildBucketLabels();

        Date today = Date.today();

        // Region / Branch narrow the report to a set of accounts. When either is
        // set but nothing matches, there is nothing to show.
        Boolean filterAcc = String.isNotBlank(region) || String.isNotBlank(branch);
        Set<Id> accFilter = filterAcc ? resolveAccountFilter(region, branch) : null;
        if (filterAcc && accFilter.isEmpty()) { return res; }

        // Account-level row scoping: intersect the scope into the account filter.
        if (scopeAccts != null) {
            if (accFilter == null) { accFilter = new Set<Id>(scopeAccts); }
            else { accFilter.retainAll(scopeAccts); }
            filterAcc = true;
            if (accFilter.isEmpty()) { return res; }
        }

        // ---- totals (all matching open invoices) --------------------
        List<AggregateResult> tot = queryTotals(codeF, nameF, false, accFilter);
        if (!tot.isEmpty()) {
            res.totalInvoices = (tot[0].get('cnt') == null) ? 0 : (Integer) tot[0].get('cnt');
            res.totalAmount = round2(nz(tot[0].get('pending')));
        }
        if (res.totalInvoices == 0) { return res; }
        res.totalPages = (Integer) Math.ceil((Decimal) res.totalInvoices / pageSize);

        List<AggregateResult> ov = queryTotals(codeF, nameF, true, accFilter);
        if (!ov.isEmpty()) {
            res.overdueAmount = round2(nz(ov[0].get('pending')));
        }

        if (pageNumber > res.totalPages) { pageNumber = res.totalPages; res.pageNumber = pageNumber; }
        Integer offset = (pageNumber - 1) * pageSize;

        // ---- page of open invoices ----------------------------------
        List<Invoice__c> invs = queryPage(codeF, nameF, pageSize, offset, accFilter);

        Set<String> pincodes = new Set<String>();
        Set<Id> accIds = new Set<Id>();
        for (Invoice__c inv : invs) {
            if (inv.Order__r != null && inv.Order__r.Account != null) {
                accIds.add(inv.Order__r.AccountId);
                if (String.isNotBlank(inv.Order__r.Account.BillingPostalCode)) {
                    pincodes.add(inv.Order__r.Account.BillingPostalCode.trim());
                }
            }
        }

        // territory: (pincode + BU) -> office / soName / region
        Map<String, Territory_Pincode_Mapping__c> tpmByKey = new Map<String, Territory_Pincode_Mapping__c>();
        if (!pincodes.isEmpty()) {
            for (Territory_Pincode_Mapping__c tpm : [
                SELECT Pincode__c, Business_Unit__c, Territory_Code__c, Territory_Zone_Name__c, Region__c
                FROM Territory_Pincode_Mapping__c
                WHERE Pincode__c IN :pincodes AND Business_Unit__c IN (:BU_II, :BU_RI)
            ]) {
                tpmByKey.put(tpm.Pincode__c + '|' + tpm.Business_Unit__c, tpm);
            }
        }

        // account team: (accId + role) -> ATM (salesperson name + Branch + Territory Code)
        Map<String, AccountTeamMember> atmByKey = new Map<String, AccountTeamMember>();
        if (!accIds.isEmpty()) {
            for (AccountTeamMember atm : [
                SELECT AccountId, TeamMemberRole, User.Name, Branch__c, Territory_Code__c
                FROM AccountTeamMember
                WHERE AccountId IN :accIds AND TeamMemberRole IN (:ROLE_II, :ROLE_RI)
            ]) {
                atmByKey.put(atm.AccountId + '|' + atm.TeamMemberRole, atm);
            }
        }

        // ---- build rows ---------------------------------------------
        for (Invoice__c inv : invs) {
            DebtorRow row = new DebtorRow();
            Account acc = (inv.Order__r != null) ? inv.Order__r.Account : null;
            row.cCode = (acc != null) ? acc.SAP_Customer_Code__c : null;
            row.customerName = (acc != null) ? acc.Name : null;

            String div = (inv.Order__r != null && inv.Order__r.Opportunity != null)
                ? inv.Order__r.Opportunity.Division_Code__c : null;
            row.division = div;
            String bu = (div != null && II_DIVS.contains(div)) ? BU_II : BU_RI;
            String pin = (acc != null && String.isNotBlank(acc.BillingPostalCode))
                ? acc.BillingPostalCode.trim() : null;

            Territory_Pincode_Mapping__c tpm = (pin != null) ? tpmByKey.get(pin + '|' + bu) : null;
            if (tpm != null) {
                row.soName = tpm.Territory_Zone_Name__c;
                row.region = tpm.Region__c;
            }
            // Branch, SG Code (Territory Code) and salesperson all come from the Account Team Member
            AccountTeamMember atm = (acc != null)
                ? atmByKey.get(acc.Id + '|' + (bu == BU_II ? ROLE_II : ROLE_RI)) : null;
            row.salesOffice = (atm != null) ? atm.Branch__c : null;         // "Branch" column
            row.sgCode = (atm != null) ? atm.Territory_Code__c : null;      // "SG Code" column
            row.salesPerson = (atm != null && atm.User != null) ? atm.User.Name : null;

            row.documentType = inv.Invoice_Type__c;
            row.documentNumber = inv.SAP_Invoice_Number__c;
            row.documentDate = inv.Inv_Date__c;
            row.postingDate = inv.Inv_Date__c;
            row.specialGL = inv.Special_GL_Indicator__c;
            row.creditDays = (acc != null) ? acc.Credit_Days__c : null;     // from Account now
            row.dueDate = inv.Inv_Due_Date__c;
            row.amount = round2(inv.Pending_Amount__c);
            row.osDueDays = (inv.Inv_Due_Date__c != null) ? inv.Inv_Due_Date__c.daysBetween(today) : null;

            // month bucket by due date
            row.buckets = new Map<String, Decimal>();
            String bkt = bucketFor(inv.Inv_Due_Date__c, today);
            row.buckets.put(bkt, row.amount);

            res.rows.add(row);
        }

        return res;
    }

    // ------------------------------------------------------------ queries

    private static List<AggregateResult> queryTotals(String codeF, String nameF, Boolean overdueOnly, Set<Id> accFilter) {
        Date today = Date.today();
        // Pending = Amount__c − Received; a formula field can't be SUM()'d, so we
        // sum the two stored fields and subtract in Apex.
        String q = 'SELECT SUM(Pending_Amount__c) pending, COUNT(Id) cnt '
                 + 'FROM Invoice__c WHERE Pending_Amount__c > 0 '
                 + 'AND Order__r.AccountId != null';
        if (codeF != null) { q += ' AND Order__r.Account.SAP_Customer_Code__c LIKE :codeF'; }
        if (nameF != null) { q += ' AND Order__r.Account.Name LIKE :nameF'; }
        if (accFilter != null) { q += ' AND Order__r.AccountId IN :accFilter'; }
        if (overdueOnly) { q += ' AND Inv_Due_Date__c < :today'; }
        return Database.query(q);
    }

    private static List<Invoice__c> queryPage(String codeF, String nameF, Integer pageSize, Integer offset, Set<Id> accFilter) {
        String q = 'SELECT Id, Invoice_Type__c, SAP_Invoice_Number__c, Inv_Date__c, '
                 + 'Special_GL_Indicator__c, Inv_Due_Date__c, '
                 + 'Pending_Amount__c, Order__r.AccountId, Order__r.Account.Name, '
                 + 'Order__r.Account.SAP_Customer_Code__c, Order__r.Account.BillingPostalCode, '
                 + 'Order__r.Account.Credit_Days__c, '
                 + 'Order__r.Opportunity.Division_Code__c '
                 + 'FROM Invoice__c WHERE Pending_Amount__c > 0 '
                 + 'AND Order__r.AccountId != null';
        if (codeF != null) { q += ' AND Order__r.Account.SAP_Customer_Code__c LIKE :codeF'; }
        if (nameF != null) { q += ' AND Order__r.Account.Name LIKE :nameF'; }
        if (accFilter != null) { q += ' AND Order__r.AccountId IN :accFilter'; }
        q += ' ORDER BY Order__r.Account.Name NULLS LAST, Inv_Date__c '
           + 'LIMIT :pageSize OFFSET :offset';
        return Database.query(q);
    }

    // ---- Region / Branch filter -----------------------------------------

    /** Distinct Region + Branch values for the two searchable dropdowns. */
    @AuraEnabled(cacheable=true)
    public static FilterOptions getFilterOptions() {
        FilterOptions fo = new FilterOptions();
        fo.regions = new List<String>();
        for (AggregateResult ar : [
            SELECT Region__c r FROM Territory_Pincode_Mapping__c
            WHERE Region__c != null GROUP BY Region__c ORDER BY Region__c
        ]) { fo.regions.add((String) ar.get('r')); }
        fo.branches = new List<String>();
        for (AggregateResult ar : [
            SELECT Branch__c b FROM Territory_Pincode_Mapping__c
            WHERE Branch__c != null GROUP BY Branch__c ORDER BY Branch__c
        ]) { fo.branches.add((String) ar.get('b')); }
        return fo;
    }

    public class FilterOptions {
        @AuraEnabled public List<String> regions;
        @AuraEnabled public List<String> branches;
    }

    /**
     * Region and Branch aren't stored on the invoice, so resolve them to the set
     * of accounts they cover and let the invoice queries filter on AccountId.
     * Both are derived from the account's pincode via Territory Pincode Mapping:
     *   Account.BillingPostalCode -> Territory_Pincode_Mapping.Region__c / Branch__c.
     * Both set -> intersection. Returns an empty set when nothing matches.
     */
    private static Set<Id> resolveAccountFilter(String region, String branch) {
        // account -> its billing pincode
        Map<Id, String> accPin = new Map<Id, String>();
        for (Account a : [SELECT Id, BillingPostalCode FROM Account WHERE BillingPostalCode != null]) {
            accPin.put(a.Id, a.BillingPostalCode.trim());
        }
        Set<String> pins = new Set<String>(accPin.values());

        // pincode -> Region / Branch (Branch is prefix-driven, so consistent across BU rows)
        Map<String, String> pinRegion = new Map<String, String>();
        Map<String, String> pinBranch = new Map<String, String>();
        if (!pins.isEmpty()) {
            for (Territory_Pincode_Mapping__c t : [
                SELECT Pincode__c, Region__c, Branch__c FROM Territory_Pincode_Mapping__c
                WHERE Pincode__c IN :pins
            ]) {
                if (t.Region__c != null && !pinRegion.containsKey(t.Pincode__c)) { pinRegion.put(t.Pincode__c, t.Region__c); }
                if (t.Branch__c != null && !pinBranch.containsKey(t.Pincode__c)) { pinBranch.put(t.Pincode__c, t.Branch__c); }
            }
        }

        Set<Id> result = null;
        if (String.isNotBlank(region)) {
            Set<Id> r = new Set<Id>();
            for (Id aid : accPin.keySet()) {
                if (region.equals(pinRegion.get(accPin.get(aid)))) { r.add(aid); }
            }
            result = r;
        }
        if (String.isNotBlank(branch)) {
            Set<Id> b = new Set<Id>();
            for (Id aid : accPin.keySet()) {
                if (branch.equals(pinBranch.get(accPin.get(aid)))) { b.add(aid); }
            }
            result = (result == null) ? b : intersect(result, b);
        }

        return (result == null) ? new Set<Id>() : result;
    }

    private static Set<Id> intersect(Set<Id> a, Set<Id> b) {
        Set<Id> out = new Set<Id>();
        for (Id id : a) { if (b.contains(id)) { out.add(id); } }
        return out;
    }

    // ------------------------------------------------------------ helpers

    /** Buckets: current month back to January, then "December and prior". */
    private static List<String> buildBucketLabels() {
        List<String> labels = new List<String>();
        Integer cm = Date.today().month();
        for (Integer m = cm; m >= 1; m--) { labels.add(MONTHS[m - 1]); }
        labels.add('December and prior');
        return labels;
    }

    private static String bucketFor(Date due, Date today) {
        if (due == null) { return MONTHS[today.month() - 1]; } // no due date -> current month
        if (due.year() < today.year()) { return 'December and prior'; }
        if (due.year() > today.year()) { return MONTHS[today.month() - 1]; } // future year -> current
        // same year
        if (due.month() > today.month()) { return MONTHS[today.month() - 1]; } // future month -> current
        return MONTHS[due.month() - 1];
    }

    private static Decimal round2(Decimal d) {
        return d == null ? 0 : d.setScale(2, System.RoundingMode.HALF_UP);
    }
    private static Decimal nz(Object o) { return o == null ? 0 : (Decimal) o; }
}