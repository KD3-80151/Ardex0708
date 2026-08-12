/**
 * OutstandingReceivableController
 * -----------------------------------------------------------------------------
 * Powers the "Customer wise Receivable Amount" report inside the Outstanding
 * Receivable Statement app.
 *
 * One row per Customer (Account) that has any outstanding invoices. For each
 * customer the outstanding amount is bucketed by how long each invoice has been
 * outstanding (today - Invoice Inv_Date__c):
 *
 *   Div          distinct Division Codes of the customer's outstanding
 *                invoices (Order → Opportunity.Division_Code__c), comma-separated
 *   Region       Territory_Pincode_Mapping__c.Region__c matched on the account's
 *                Billing pincode + its sales business unit(s)
 *   SO Name      Account Team Members with role 'Sales I and I' / 'Sales R and I'
 *   Customer Code Account.SAP_Customer_Code__c
 *   Customer Name Account.Name
 *   SG Code/Name  blank for now
 *   Amount        Σ Invoice.Pending_Amount__c
 *   0-30 … 730+   the outstanding amount split into ageing buckets
 */
public with sharing class OutstandingReceivableController {

    private static final String BU_II = 'Infrastructure and Industrial';
    private static final String BU_RI = 'Retail and Institutional';
    private static final String ROLE_II = 'Sales I and I';
    private static final String ROLE_RI = 'Sales R and I';
    // Invoices whose Opportunity is in one of these stages are NOT counted.
    private static final Set<String> EXCLUDED_STAGES = new Set<String>{
        'Discovery', 'Sampling', 'Pricing', 'Quote', 'Closed Lost'
    };

    // ---- wrapper types ---------------------------------------------------

    public class ReceivableResponse {
        @AuraEnabled public List<ReceivableRow> rows;
        @AuraEnabled public Integer totalCustomers;
        @AuraEnabled public Integer pageNumber;
        @AuraEnabled public Integer pageSize;
        @AuraEnabled public Integer totalPages;
        @AuraEnabled public Buckets summary;      // grand totals across ALL customers
    }

    public class ReceivableRow {
        @AuraEnabled public String accountId;
        @AuraEnabled public String divisions;      // comma separated
        @AuraEnabled public String region;         // comma separated
        @AuraEnabled public String soName;         // comma separated
        @AuraEnabled public String customerCode;   // SAP Customer Code
        @AuraEnabled public String customerName;
        @AuraEnabled public String sgCode;         // blank for now
        @AuraEnabled public String sgName;         // blank for now
        @AuraEnabled public Buckets amounts;
    }

    public class Buckets {
        @AuraEnabled public Decimal amount;        // total outstanding
        @AuraEnabled public Decimal d0_30;
        @AuraEnabled public Decimal d31_60;
        @AuraEnabled public Decimal d61_90;
        @AuraEnabled public Decimal d91_180;
        @AuraEnabled public Decimal d181_365;
        @AuraEnabled public Decimal d366_730;
        @AuraEnabled public Decimal dAbove730;
        @AuraEnabled public Integer customerCount; // only populated on the summary

        public Buckets() {
            amount = 0; d0_30 = 0; d31_60 = 0; d61_90 = 0;
            d91_180 = 0; d181_365 = 0; d366_730 = 0; dAbove730 = 0;
        }

        public void add(Decimal amt, Integer ageDays) {
            if (amt == null) { return; }
            amount += amt;
            if (ageDays <= 30) { d0_30 += amt; }
            else if (ageDays <= 60) { d31_60 += amt; }
            else if (ageDays <= 90) { d61_90 += amt; }
            else if (ageDays <= 180) { d91_180 += amt; }
            else if (ageDays <= 365) { d181_365 += amt; }
            else if (ageDays <= 730) { d366_730 += amt; }
            else { dAbove730 += amt; }
        }

        public void addBuckets(Buckets b) {
            amount += b.amount; d0_30 += b.d0_30; d31_60 += b.d31_60;
            d61_90 += b.d61_90; d91_180 += b.d91_180; d181_365 += b.d181_365;
            d366_730 += b.d366_730; dAbove730 += b.dAbove730;
        }

        public void round() {
            amount = r(amount); d0_30 = r(d0_30); d31_60 = r(d31_60);
            d61_90 = r(d61_90); d91_180 = r(d91_180); d181_365 = r(d181_365);
            d366_730 = r(d366_730); dAbove730 = r(dAbove730);
        }
        private Decimal r(Decimal d) { return d == null ? 0 : d.setScale(2, System.RoundingMode.HALF_UP); }
    }

    // ---- main entry point ------------------------------------------------

    /**
     * @param customerCode optional filter on SAP Customer Code (contains)
     * @param customerName optional filter on Account Name (contains)
     * @param pageSize     rows per page (default 25, 1..200)
     * @param pageNumber   1-based page index
     */
    @AuraEnabled(cacheable=true)
    public static ReceivableResponse getReceivableAgeing(String customerCode, String customerName,
                                                         Integer pageSize, Integer pageNumber) {
        if (pageSize == null || pageSize <= 0) { pageSize = 25; }
        if (pageSize > 200) { pageSize = 200; }
        if (pageNumber == null || pageNumber < 1) { pageNumber = 1; }

        Set<Id> scopeAccts = ReportVisibilityService.accountScopeOrThrow();

        String codeFilter = String.isBlank(customerCode) ? null : '%' + customerCode.trim() + '%';
        String nameFilter = String.isBlank(customerName) ? null : '%' + customerName.trim() + '%';

        ReceivableResponse res = new ReceivableResponse();
        res.pageSize = pageSize;
        res.pageNumber = pageNumber;
        res.rows = new List<ReceivableRow>();
        res.totalCustomers = 0;
        res.totalPages = 0;
        res.summary = new Buckets();

        Date today = Date.today();

        // ---- 1) accounts that have outstanding invoices -----------------
        Set<Id> accWithOutstanding = new Set<Id>();
        for (AggregateResult ar : [
            SELECT Order__r.AccountId acc
            FROM Invoice__c
            WHERE Pending_Amount__c > 0
              AND Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES
              AND Order__r.AccountId != null
            GROUP BY Order__r.AccountId
        ]) {
            accWithOutstanding.add((Id) ar.get('acc'));
        }
        if (scopeAccts != null) {
            accWithOutstanding.retainAll(scopeAccts);
            if (accWithOutstanding.isEmpty()) { return res; }
        }
        if (accWithOutstanding.isEmpty()) {
            return res;
        }

        // ---- 2) matching accounts (with filters), sorted, paginated -----
        List<Account> allAccts;
        if (codeFilter == null && nameFilter == null) {
            allAccts = [
                SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode, Business_Unit__c
                FROM Account WHERE Id IN :accWithOutstanding ORDER BY Name
            ];
        } else if (codeFilter != null && nameFilter == null) {
            allAccts = [
                SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode, Business_Unit__c
                FROM Account WHERE Id IN :accWithOutstanding
                  AND SAP_Customer_Code__c LIKE :codeFilter ORDER BY Name
            ];
        } else if (codeFilter == null && nameFilter != null) {
            allAccts = [
                SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode, Business_Unit__c
                FROM Account WHERE Id IN :accWithOutstanding
                  AND Name LIKE :nameFilter ORDER BY Name
            ];
        } else {
            allAccts = [
                SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode, Business_Unit__c
                FROM Account WHERE Id IN :accWithOutstanding
                  AND SAP_Customer_Code__c LIKE :codeFilter
                  AND Name LIKE :nameFilter ORDER BY Name
            ];
        }

        res.totalCustomers = allAccts.size();
        res.totalPages = (Integer) Math.ceil((Decimal) res.totalCustomers / pageSize);
        if (allAccts.isEmpty()) {
            return res;
        }
        if (pageNumber > res.totalPages) {
            pageNumber = res.totalPages;
            res.pageNumber = pageNumber;
        }

        Integer fromIdx = (pageNumber - 1) * pageSize;
        Integer toIdx = Math.min(fromIdx + pageSize, allAccts.size());
        List<Account> pageAccts = new List<Account>();
        Set<Id> pageAccIds = new Set<Id>();
        Set<String> pincodes = new Set<String>();
        for (Integer i = fromIdx; i < toIdx; i++) {
            pageAccts.add(allAccts[i]);
            pageAccIds.add(allAccts[i].Id);
            if (String.isNotBlank(allAccts[i].BillingPostalCode)) {
                pincodes.add(allAccts[i].BillingPostalCode.trim());
            }
        }

        // ---- 3) ageing buckets + divisions per page account -------------
        Map<Id, Buckets> bucketsByAcc = new Map<Id, Buckets>();
        Map<Id, Set<String>> divsByAcc = new Map<Id, Set<String>>();
        for (Invoice__c inv : [
            SELECT Order__r.AccountId, Inv_Date__c, Pending_Amount__c,
                   Order__r.Opportunity.Division_Code__c
            FROM Invoice__c
            WHERE Pending_Amount__c > 0
              AND Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES
              AND Order__r.AccountId IN :pageAccIds
        ]) {
            Id accId = inv.Order__r.AccountId;
            Integer age = (inv.Inv_Date__c == null) ? 0 : inv.Inv_Date__c.daysBetween(today);
            if (age < 0) { age = 0; } // future-dated -> current bucket

            if (!bucketsByAcc.containsKey(accId)) {
                bucketsByAcc.put(accId, new Buckets());
                divsByAcc.put(accId, new Set<String>());
            }
            bucketsByAcc.get(accId).add(inv.Pending_Amount__c, age);

            String div = inv.Order__r.Opportunity != null
                ? inv.Order__r.Opportunity.Division_Code__c : null;
            if (String.isNotBlank(div)) { divsByAcc.get(accId).add(div); }
        }

        // ---- 4) Region + Branch by pincode ------------------------------
        Map<String, Set<String>> regionByPincode = new Map<String, Set<String>>();
        Map<String, String> branchByPincode = new Map<String, String>();
        if (!pincodes.isEmpty()) {
            for (Territory_Pincode_Mapping__c tpm : [
                SELECT Pincode__c, Region__c, Branch__c
                FROM Territory_Pincode_Mapping__c
                WHERE Pincode__c IN :pincodes
            ]) {
                if (String.isNotBlank(tpm.Region__c)) {
                    if (!regionByPincode.containsKey(tpm.Pincode__c)) {
                        regionByPincode.put(tpm.Pincode__c, new Set<String>());
                    }
                    regionByPincode.get(tpm.Pincode__c).add(tpm.Region__c);
                }
                if (String.isNotBlank(tpm.Branch__c) && !branchByPincode.containsKey(tpm.Pincode__c)) {
                    branchByPincode.put(tpm.Pincode__c, tpm.Branch__c);
                }
            }
        }

        // ---- 6) assemble rows -------------------------------------------
        for (Account acc : pageAccts) {
            Buckets b = bucketsByAcc.containsKey(acc.Id) ? bucketsByAcc.get(acc.Id) : new Buckets();
            b.round();

            ReceivableRow row = new ReceivableRow();
            row.accountId = acc.Id;
            row.customerCode = acc.SAP_Customer_Code__c;
            row.customerName = acc.Name;
            row.sgCode = null;
            row.sgName = null;
            row.amounts = b;

            // divisions (sorted, comma separated)
            Set<String> divs = divsByAcc.get(acc.Id);
            if (divs != null && !divs.isEmpty()) {
                List<String> ordered = new List<String>(divs);
                ordered.sort();
                row.divisions = String.join(ordered, ', ');
            }

            // region
            String pin = String.isBlank(acc.BillingPostalCode) ? null : acc.BillingPostalCode.trim();
            if (pin != null && regionByPincode.containsKey(pin)) {
                List<String> regs = new List<String>(regionByPincode.get(pin));
                regs.sort();
                row.region = String.join(regs, ', ');
            }

            // Branch (shown in the "Branch" column, formerly "SO Name") from pincode
            if (pin != null && branchByPincode.containsKey(pin)) {
                row.soName = branchByPincode.get(pin);
            }

            res.rows.add(row);
        }

        // ---- 7) grand-total summary across ALL matching customers -------
        Set<Id> allAccIds = new Map<Id, Account>(allAccts).keySet();
        Buckets sum = new Buckets();
        for (Invoice__c inv : [
            SELECT Inv_Date__c, Pending_Amount__c
            FROM Invoice__c
            WHERE Pending_Amount__c > 0
              AND Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES
              AND Order__r.AccountId IN :allAccIds
        ]) {
            Integer age = (inv.Inv_Date__c == null) ? 0 : inv.Inv_Date__c.daysBetween(today);
            if (age < 0) { age = 0; }
            sum.add(inv.Pending_Amount__c, age);
        }
        sum.customerCount = res.totalCustomers;
        sum.round();
        res.summary = sum;

        return res;
    }
}