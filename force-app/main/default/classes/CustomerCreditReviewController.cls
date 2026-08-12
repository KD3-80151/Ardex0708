/**
 * CustomerCreditReviewController
 * -----------------------------------------------------------------------------
 * Powers the "Customer Credit Review" report (child of the Outstanding
 * Receivable Statement app). One row per customer with open invoices, showing
 * month-wise outstanding ageing plus the customer's credit / status profile.
 *
 * Populated columns: Region, SO Name, Sales Person, Customer Code / Name,
 * Amount + month buckets, DCL Limit (Credit_Limit__c in Lacs), Status
 * (Engagement_Status__c). Other credit/compliance columns are intentionally
 * blank (maintained by the credit team / SAP feed).
 */
public with sharing class CustomerCreditReviewController {

    private static final String BU_II = 'Infrastructure and Industrial';
    private static final String BU_RI = 'Retail and Institutional';
    private static final String ROLE_II = 'Sales I and I';
    private static final String ROLE_RI = 'Sales R and I';
    private static final Decimal LAKH = 100000;
    private static final List<String> MONTHS = new List<String>{
        'January','February','March','April','May','June',
        'July','August','September','October','November','December'
    };

    public class CreditResponse {
        @AuraEnabled public List<String> bucketLabels;
        @AuraEnabled public List<CreditRow> rows;
        @AuraEnabled public Integer totalCustomers;
        @AuraEnabled public Integer pageNumber;
        @AuraEnabled public Integer pageSize;
        @AuraEnabled public Integer totalPages;
        @AuraEnabled public Decimal totalAmount;
        @AuraEnabled public Decimal overdueAmount;
    }

    public class CreditRow {
        @AuraEnabled public String region;
        @AuraEnabled public String soName;
        @AuraEnabled public String salesSegment;    // blank
        @AuraEnabled public String salesPerson;
        @AuraEnabled public String customerCode;
        @AuraEnabled public String customerName;
        @AuraEnabled public Decimal amount;
        @AuraEnabled public Map<String, Decimal> buckets;
        @AuraEnabled public String legalStatus;      // blank
        @AuraEnabled public String rmdnStatus;       // blank
        @AuraEnabled public Decimal dclLimitLakhs;   // Credit_Limit__c / 1L
        @AuraEnabled public String sbiLimit;         // blank
        @AuraEnabled public String rating;           // blank
        @AuraEnabled public String rhdhRecomd;       // blank
        @AuraEnabled public String securityCheque;   // blank
        @AuraEnabled public String gstSlab;          // blank
        @AuraEnabled public String gstRegDate;       // blank
        @AuraEnabled public String status;           // Engagement_Status__c
    }

    @AuraEnabled(cacheable=true)
    public static CreditResponse getCreditReview(String customerCode, String customerName,
                                                 String region, String branch, String salesperson,
                                                 Integer pageSize, Integer pageNumber) {
        if (pageSize == null || pageSize <= 0) { pageSize = 25; }
        if (pageSize > 200) { pageSize = 200; }
        if (pageNumber == null || pageNumber < 1) { pageNumber = 1; }

        Set<Id> scopeAccts = ReportVisibilityService.accountScopeOrThrow();

        String codeF = String.isBlank(customerCode) ? null : '%' + customerCode.trim() + '%';
        String nameF = String.isBlank(customerName) ? null : '%' + customerName.trim() + '%';

        CreditResponse res = new CreditResponse();
        res.pageSize = pageSize;
        res.pageNumber = pageNumber;
        res.rows = new List<CreditRow>();
        res.totalCustomers = 0;
        res.totalPages = 0;
        res.totalAmount = 0;
        res.overdueAmount = 0;
        res.bucketLabels = buildBucketLabels();

        Date today = Date.today();

        // ---- accounts with outstanding invoices ---------------------
        Set<Id> accWithOutstanding = new Set<Id>();
        for (AggregateResult ar : [
            SELECT Order__r.AccountId acc
            FROM Invoice__c
            WHERE Outstanding_Pending_Amount__c > 0 AND Order__r.AccountId != null
            GROUP BY Order__r.AccountId
        ]) {
            accWithOutstanding.add((Id) ar.get('acc'));
        }
        if (accWithOutstanding.isEmpty()) { return res; }

        if (scopeAccts != null) {
            accWithOutstanding.retainAll(scopeAccts);
            if (accWithOutstanding.isEmpty()) { return res; }
        }

        // Region / Branch / Salesperson narrow the account set (blank = ignored).
        if (String.isNotBlank(region) || String.isNotBlank(branch) || String.isNotBlank(salesperson)) {
            accWithOutstanding.retainAll(resolveAccountFilter(region, branch, salesperson, accWithOutstanding));
            if (accWithOutstanding.isEmpty()) { return res; }
        }

        // ---- matching accounts (filters), sorted --------------------
        List<Account> allAccts;
        if (codeF == null && nameF == null) {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode,
                        Credit_Limit__c, Engagement_Status__c, Business_Unit__c
                        FROM Account WHERE Id IN :accWithOutstanding ORDER BY Name];
        } else if (codeF != null && nameF == null) {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode,
                        Credit_Limit__c, Engagement_Status__c, Business_Unit__c
                        FROM Account WHERE Id IN :accWithOutstanding
                        AND SAP_Customer_Code__c LIKE :codeF ORDER BY Name];
        } else if (codeF == null && nameF != null) {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode,
                        Credit_Limit__c, Engagement_Status__c, Business_Unit__c
                        FROM Account WHERE Id IN :accWithOutstanding
                        AND Name LIKE :nameF ORDER BY Name];
        } else {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode,
                        Credit_Limit__c, Engagement_Status__c, Business_Unit__c
                        FROM Account WHERE Id IN :accWithOutstanding
                        AND SAP_Customer_Code__c LIKE :codeF AND Name LIKE :nameF ORDER BY Name];
        }

        res.totalCustomers = allAccts.size();
        res.totalPages = (Integer) Math.ceil((Decimal) res.totalCustomers / pageSize);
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

        // ---- month buckets + total per account ----------------------
        Map<Id, Map<String, Decimal>> bucketsByAcc = new Map<Id, Map<String, Decimal>>();
        Map<Id, Decimal> totalByAcc = new Map<Id, Decimal>();
        for (Invoice__c inv : [
            SELECT Order__r.AccountId, Inv_Due_Date__c, Outstanding_Pending_Amount__c
            FROM Invoice__c
            WHERE Outstanding_Pending_Amount__c > 0 AND Order__r.AccountId IN :pageAccIds
        ]) {
            Id accId = inv.Order__r.AccountId;
            Decimal amt = (inv.Outstanding_Pending_Amount__c == null) ? 0 : inv.Outstanding_Pending_Amount__c;
            if (!bucketsByAcc.containsKey(accId)) {
                bucketsByAcc.put(accId, new Map<String, Decimal>());
                totalByAcc.put(accId, 0);
            }
            String bkt = bucketFor(inv.Inv_Due_Date__c, today);
            Map<String, Decimal> m = bucketsByAcc.get(accId);
            m.put(bkt, (m.containsKey(bkt) ? m.get(bkt) : 0) + amt);
            totalByAcc.put(accId, totalByAcc.get(accId) + amt);
        }

        // ---- Region + Branch by pincode -----------------------------
        Map<String, Set<String>> regionByPin = new Map<String, Set<String>>();
        Map<String, String> branchByPin = new Map<String, String>();
        if (!pincodes.isEmpty()) {
            for (Territory_Pincode_Mapping__c tpm : [
                SELECT Pincode__c, Region__c, Branch__c
                FROM Territory_Pincode_Mapping__c
                WHERE Pincode__c IN :pincodes
            ]) {
                if (String.isNotBlank(tpm.Region__c)) {
                    if (!regionByPin.containsKey(tpm.Pincode__c)) { regionByPin.put(tpm.Pincode__c, new Set<String>()); }
                    regionByPin.get(tpm.Pincode__c).add(tpm.Region__c);
                }
                if (String.isNotBlank(tpm.Branch__c) && !branchByPin.containsKey(tpm.Pincode__c)) {
                    branchByPin.put(tpm.Pincode__c, tpm.Branch__c);
                }
            }
        }

        // ---- Sales persons from account team ------------------------
        Map<Id, List<String>> soByAcc = new Map<Id, List<String>>();
        for (AccountTeamMember atm : [
            SELECT AccountId, User.Name FROM AccountTeamMember
            WHERE AccountId IN :pageAccIds AND TeamMemberRole IN (:ROLE_II, :ROLE_RI)
            ORDER BY TeamMemberRole
        ]) {
            if (!soByAcc.containsKey(atm.AccountId)) { soByAcc.put(atm.AccountId, new List<String>()); }
            if (atm.User != null && String.isNotBlank(atm.User.Name)
                    && !soByAcc.get(atm.AccountId).contains(atm.User.Name)) {
                soByAcc.get(atm.AccountId).add(atm.User.Name);
            }
        }

        // ---- overdue amount (all matching) --------------------------
        // Pending = Amount__c − Outstanding_Received_Amount__c. A formula field can't
        // be used inside SUM(), so we sum the two stored fields and subtract.
        Set<Id> allAccIds = new Map<Id, Account>(allAccts).keySet();
        for (AggregateResult ar : [
            SELECT SUM(Amount__c) billed, SUM(Outstanding_Received_Amount__c) recv FROM Invoice__c
            WHERE Outstanding_Pending_Amount__c > 0 AND Order__r.AccountId IN :allAccIds
        ]) {
            res.totalAmount = round2(nz(ar.get('billed')) - nz(ar.get('recv')));
        }
        for (AggregateResult ar : [
            SELECT SUM(Amount__c) billed, SUM(Outstanding_Received_Amount__c) recv FROM Invoice__c
            WHERE Outstanding_Pending_Amount__c > 0 AND Order__r.AccountId IN :allAccIds
              AND Inv_Due_Date__c < :today
        ]) {
            res.overdueAmount = round2(nz(ar.get('billed')) - nz(ar.get('recv')));
        }

        // ---- build rows ---------------------------------------------
        for (Account acc : pageAccts) {
            CreditRow row = new CreditRow();
            row.customerCode = acc.SAP_Customer_Code__c;
            row.customerName = acc.Name;
            // Sales Segment = Account's Business Unit (multipicklist -> comma list).
            row.salesSegment = String.isBlank(acc.Business_Unit__c)
                ? null : acc.Business_Unit__c.replace(';', ', ');
            row.legalStatus = null;
            row.rmdnStatus = null;
            row.sbiLimit = null;
            row.rating = null;
            row.rhdhRecomd = null;
            row.securityCheque = null;
            row.gstSlab = null;
            row.gstRegDate = null;
            row.status = acc.Engagement_Status__c;
            row.dclLimitLakhs = (acc.Credit_Limit__c != null) ? round2(acc.Credit_Limit__c / LAKH) : null;
            row.amount = round2(totalByAcc.containsKey(acc.Id) ? totalByAcc.get(acc.Id) : 0);

            row.buckets = new Map<String, Decimal>();
            if (bucketsByAcc.containsKey(acc.Id)) {
                for (String k : bucketsByAcc.get(acc.Id).keySet()) {
                    row.buckets.put(k, round2(bucketsByAcc.get(acc.Id).get(k)));
                }
            }

            String pin = String.isBlank(acc.BillingPostalCode) ? null : acc.BillingPostalCode.trim();
            if (pin != null && regionByPin.containsKey(pin)) {
                List<String> regs = new List<String>(regionByPin.get(pin)); regs.sort();
                row.region = String.join(regs, ', ');
            }
            // "Branch" column (formerly "SO Name") from pincode
            if (pin != null && branchByPin.containsKey(pin)) {
                row.soName = branchByPin.get(pin);
            }
            if (soByAcc.containsKey(acc.Id)) { row.salesPerson = String.join(soByAcc.get(acc.Id), ', '); }

            res.rows.add(row);
        }
        return res;
    }

    // ---- Region / Branch / Salesperson filter ----------------------------

    /** Distinct Region + Branch (from TPM) and Salesperson (from account team). */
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
        fo.salespersons = new List<String>();
        for (AggregateResult ar : [
            SELECT User.Name n FROM AccountTeamMember
            WHERE TeamMemberRole IN (:ROLE_II, :ROLE_RI) AND User.Name != null
            GROUP BY User.Name ORDER BY User.Name
        ]) { fo.salespersons.add((String) ar.get('n')); }
        return fo;
    }

    public class FilterOptions {
        @AuraEnabled public List<String> regions;
        @AuraEnabled public List<String> branches;
        @AuraEnabled public List<String> salespersons;
    }

    /**
     * Resolve Region / Branch / Salesperson to the accounts they cover, within a
     * candidate scope. Region and Branch come from the account's pincode via
     * Territory Pincode Mapping; Salesperson from the Account Team Member name.
     * Multiple filters intersect. Empty set => nothing matches.
     */
    private static Set<Id> resolveAccountFilter(String region, String branch, String salesperson, Set<Id> scope) {
        Set<Id> result = null;

        if (String.isNotBlank(region) || String.isNotBlank(branch)) {
            Map<Id, String> accPin = new Map<Id, String>();
            for (Account a : [SELECT Id, BillingPostalCode FROM Account
                              WHERE Id IN :scope AND BillingPostalCode != null]) {
                accPin.put(a.Id, a.BillingPostalCode.trim());
            }
            Set<String> pins = new Set<String>(accPin.values());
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
            if (String.isNotBlank(region)) {
                Set<Id> r = new Set<Id>();
                for (Id aid : accPin.keySet()) { if (region.equals(pinRegion.get(accPin.get(aid)))) { r.add(aid); } }
                result = r;
            }
            if (String.isNotBlank(branch)) {
                Set<Id> b = new Set<Id>();
                for (Id aid : accPin.keySet()) { if (branch.equals(pinBranch.get(accPin.get(aid)))) { b.add(aid); } }
                result = (result == null) ? b : intersect(result, b);
            }
        }

        if (String.isNotBlank(salesperson)) {
            Set<Id> s = new Set<Id>();
            for (AccountTeamMember m : [
                SELECT AccountId FROM AccountTeamMember
                WHERE AccountId IN :scope AND TeamMemberRole IN (:ROLE_II, :ROLE_RI)
                  AND User.Name = :salesperson
            ]) { s.add(m.AccountId); }
            result = (result == null) ? s : intersect(result, s);
        }

        return (result == null) ? new Set<Id>() : result;
    }

    private static Set<Id> intersect(Set<Id> a, Set<Id> b) {
        Set<Id> out = new Set<Id>();
        for (Id id : a) { if (b.contains(id)) { out.add(id); } }
        return out;
    }

    // ---- helpers ----
    private static List<String> buildBucketLabels() {
        List<String> labels = new List<String>();
        Integer cm = Date.today().month();
        for (Integer m = cm; m >= 1; m--) { labels.add(MONTHS[m - 1]); }
        labels.add('December and prior');
        return labels;
    }

    private static String bucketFor(Date due, Date today) {
        if (due == null) { return MONTHS[today.month() - 1]; }
        if (due.year() < today.year()) { return 'December and prior'; }
        if (due.year() > today.year()) { return MONTHS[today.month() - 1]; }
        if (due.month() > today.month()) { return MONTHS[today.month() - 1]; }
        return MONTHS[due.month() - 1];
    }

    private static Decimal round2(Decimal d) { return d == null ? null : d.setScale(2, System.RoundingMode.HALF_UP); }
    private static Decimal nz(Object o) { return o == null ? 0 : (Decimal) o; }
}