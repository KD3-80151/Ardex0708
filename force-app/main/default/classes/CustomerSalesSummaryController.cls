/**
 * CustomerSalesSummaryController
 * -----------------------------------------------------------------------------
 * Powers the "Customer wise Order & Net Sales" report (Sales and Order Status).
 * One row per customer with Sales Value (order) + Invoiced Value (net sales,
 * NET of GST) for the selected Fiscal Year + Month, plus Business Unit, Branch,
 * region and salesperson.
 *
 * Business Unit is derived per Opportunity from its Division Code
 * (I&I = 02/23, R&I = everything else) — a customer can therefore span both.
 * A Business Unit filter restricts the Sales/Invoiced values to opportunities of
 * that BU only. Orders/invoice-lines whose Opportunity stage is Discovery,
 * Sampling, Pricing, Quote or Closed Lost are excluded (not real sales).
 *
 * Branch Name = the Account Team Member's Branch__c. "Pending Order Value" =
 * Sales Value − Invoiced Value; "Pending Credit Limit" = Account.RemainingCreditLimit__c.
 */
public with sharing class CustomerSalesSummaryController {

    private static final String BU_II = 'Infrastructure and Industrial';
    private static final String BU_RI = 'Retail and Institutional';
    private static final String ROLE_II = 'Sales I and I';
    private static final String ROLE_RI = 'Sales R and I';
    private static final Set<String> II_DIVS = new Set<String>{ '02', '23' };
    // Orders / invoice lines whose Opportunity is in one of these stages are NOT counted.
    private static final Set<String> EXCLUDED_STAGES = new Set<String>{
        'Discovery', 'Sampling', 'Pricing', 'Quote', 'Closed Lost'
    };
    private static final List<String> MONTHS = new List<String>{
        'January','February','March','April','May','June',
        'July','August','September','October','November','December'
    };

    public class SalesSummaryResponse {
        @AuraEnabled public List<SalesRow> rows;
        @AuraEnabled public Integer totalCustomers;
        @AuraEnabled public Integer pageNumber;
        @AuraEnabled public Integer pageSize;
        @AuraEnabled public Integer totalPages;
        @AuraEnabled public List<Option> fiscalYears;
        @AuraEnabled public List<Option> months;
        @AuraEnabled public List<Option> businessUnits;
        @AuraEnabled public String selectedFiscalYearId;
        @AuraEnabled public String selectedFiscalYearName;
        @AuraEnabled public String selectedMonth;
        @AuraEnabled public String selectedBusinessUnit;
        @AuraEnabled public Decimal totalOrderValue;
        @AuraEnabled public Decimal totalNetSales;
    }

    public class Option {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
        public Option(String l, String v) { label = l; value = v; }
    }

    public class SalesRow {
        @AuraEnabled public String soldToParty;
        @AuraEnabled public String custCode;
        @AuraEnabled public String businessUnit;      // I&I / R&I (comma-sep)
        @AuraEnabled public String branchName;
        @AuraEnabled public String regionName;
        @AuraEnabled public String salesPerson;
        @AuraEnabled public Decimal orderValue;       // Sales Value
        @AuraEnabled public Decimal netSales;         // Invoiced Value (net of GST)
        @AuraEnabled public Decimal pendingOrder;     // Sales Value − Invoiced Value
        @AuraEnabled public Decimal remainingCreditLimit;
    }

    @AuraEnabled(cacheable=true)
    public static SalesSummaryResponse getCustomerSales(String fiscalYearId, String monthName,
                                                        String customerCode, String customerName,
                                                        String businessUnit,
                                                        Integer pageSize, Integer pageNumber) {
        if (pageSize == null || pageSize <= 0) { pageSize = 25; }
        if (pageSize > 200) { pageSize = 200; }
        if (pageNumber == null || pageNumber < 1) { pageNumber = 1; }
        Set<Id> scopeAccts = ReportVisibilityService.accountScopeOrThrow();

        String codeF = String.isBlank(customerCode) ? null : '%' + customerCode.trim() + '%';
        String nameF = String.isBlank(customerName) ? null : '%' + customerName.trim() + '%';
        String buFilter = String.isBlank(businessUnit) ? 'All' : businessUnit;

        SalesSummaryResponse res = new SalesSummaryResponse();
        res.pageSize = pageSize;
        res.pageNumber = pageNumber;
        res.rows = new List<SalesRow>();
        res.totalCustomers = 0;
        res.totalPages = 0;
        res.totalOrderValue = 0;
        res.totalNetSales = 0;
        res.selectedBusinessUnit = buFilter;
        res.businessUnits = new List<Option>{
            new Option('All Business Units', 'All'),
            new Option('I&I  (Infrastructure and Industrial)', 'I&I'),
            new Option('R&I  (Retail and Institutional)', 'R&I')
        };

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

        // ---- order value + net sales by account + division (BU) -----
        Map<Id, Decimal> ovByAcc = new Map<Id, Decimal>();
        Map<Id, Decimal> nsByAcc = new Map<Id, Decimal>();
        Map<Id, Set<String>> buByAcc = new Map<Id, Set<String>>();
        Set<Id> accSet = new Set<Id>();

        // Sales Value = each order's Total_Amount__c counted in the month its
        // INVOICE falls (so Sales Value aligns with Invoiced Value for the period).
        // Drive off invoices in the period, then sum each distinct order once.
        Map<Id, Order> ordSeen = new Map<Id, Order>();
        for (Invoice__c inv : [
            SELECT Order__c, Order__r.Total_Amount__c,
                   Order__r.Opportunity.AccountId, Order__r.Opportunity.Division_Code__c,
                   Order__r.OpportunityId, Order__r.AccountId, Order__r.Pricebook2.Name
            FROM Invoice__c
            WHERE Inv_Date__c >= :startDate AND Inv_Date__c <= :endDate
              AND Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES
        ]) {
            if (inv.Order__c != null) { ordSeen.put(inv.Order__c, inv.Order__r); }
        }
        for (Order o : ordSeen.values()) {
            Id a = resolveAccount(o.OpportunityId, o.Opportunity.AccountId, o.AccountId);
            String div = resolveDivision(o.OpportunityId, o.Opportunity.Division_Code__c,
                                         (o.Pricebook2 != null) ? o.Pricebook2.Name : null);
            if (a == null || div == null) { continue; }
            String bu = divToBu(div);
            if (buFilter != 'All' && bu != buFilter) { continue; }
            Decimal ov = o.Total_Amount__c;
            ovByAcc.put(a, (ovByAcc.containsKey(a) ? ovByAcc.get(a) : 0) + (ov == null ? 0 : ov));
            addBu(buByAcc, a, bu); accSet.add(a);
        }
        // Invoiced Value = Σ (Amount − Total Discount)  ·  NET of GST.
        for (AggregateResult ar : [
            SELECT Invoice__r.Order__r.Opportunity.AccountId acc,
                   Invoice__r.Order__r.Opportunity.Division_Code__c div,
                   Invoice__r.Order__r.OpportunityId oppId,
                   Invoice__r.Order__r.AccountId ordAcc,
                   Invoice__r.Order__r.Pricebook2.Name pb,
                   SUM(Amount__c) amt,
                   SUM(Total_Discount__c) disc
            FROM Invoice_Line_Item__c
            WHERE Invoice__r.Order__r.Opportunity.StageName NOT IN :EXCLUDED_STAGES
              AND Invoice__r.Inv_Date__c >= :startDate AND Invoice__r.Inv_Date__c <= :endDate
            GROUP BY Invoice__r.Order__r.Opportunity.AccountId,
                     Invoice__r.Order__r.Opportunity.Division_Code__c,
                     Invoice__r.Order__r.OpportunityId,
                     Invoice__r.Order__r.AccountId,
                     Invoice__r.Order__r.Pricebook2.Name
        ]) {
            Id a = resolveAccount((Id) ar.get('oppId'), (Id) ar.get('acc'), (Id) ar.get('ordAcc'));
            String div = resolveDivision((Id) ar.get('oppId'), (String) ar.get('div'),
                                         (String) ar.get('pb'));
            if (a == null || div == null) { continue; }
            String bu = divToBu(div);
            if (buFilter != 'All' && bu != buFilter) { continue; }
            Decimal ns = nz((Decimal) ar.get('amt')) - nz((Decimal) ar.get('disc'));
            nsByAcc.put(a, (nsByAcc.containsKey(a) ? nsByAcc.get(a) : 0) + ns);
            addBu(buByAcc, a, bu); accSet.add(a);
        }
        if (accSet.isEmpty()) { return res; }

        // Account-level visibility scope (null = sees all -> unchanged behaviour).
        if (scopeAccts != null) { accSet.retainAll(scopeAccts); if (accSet.isEmpty()) { return res; } }

        // ---- matching accounts (filters), sorted, paginated ---------
        List<Account> allAccts;
        if (codeF == null && nameF == null) {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode, RemainingCreditLimit__c
                        FROM Account WHERE Id IN :accSet ORDER BY Name];
        } else if (codeF != null && nameF == null) {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode, RemainingCreditLimit__c
                        FROM Account WHERE Id IN :accSet AND SAP_Customer_Code__c LIKE :codeF ORDER BY Name];
        } else if (codeF == null && nameF != null) {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode, RemainingCreditLimit__c
                        FROM Account WHERE Id IN :accSet AND Name LIKE :nameF ORDER BY Name];
        } else {
            allAccts = [SELECT Id, Name, SAP_Customer_Code__c, BillingPostalCode, RemainingCreditLimit__c
                        FROM Account WHERE Id IN :accSet AND SAP_Customer_Code__c LIKE :codeF AND Name LIKE :nameF ORDER BY Name];
        }

        res.totalCustomers = allAccts.size();
        res.totalPages = (Integer) Math.ceil((Decimal) res.totalCustomers / pageSize);

        Decimal gOv = 0, gNs = 0;
        for (Account a : allAccts) {
            gOv += ovByAcc.containsKey(a.Id) ? ovByAcc.get(a.Id) : 0;
            gNs += nsByAcc.containsKey(a.Id) ? nsByAcc.get(a.Id) : 0;
        }
        res.totalOrderValue = round2(gOv);
        res.totalNetSales = round2(gNs);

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

        // ---- region by pincode --------------------------------------
        Map<String, Set<String>> regionByPin = new Map<String, Set<String>>();
        if (!pincodes.isEmpty()) {
            for (Territory_Pincode_Mapping__c tpm : [
                SELECT Pincode__c, Region__c
                FROM Territory_Pincode_Mapping__c
                WHERE Pincode__c IN :pincodes AND Business_Unit__c IN (:BU_II, :BU_RI)
                  AND Region__c != null
            ]) {
                if (!regionByPin.containsKey(tpm.Pincode__c)) { regionByPin.put(tpm.Pincode__c, new Set<String>()); }
                regionByPin.get(tpm.Pincode__c).add(tpm.Region__c);
            }
        }

        // ---- sales persons + Branch from account team ---------------
        //   Branch Name now comes from the Account Team Member's Branch__c.
        Map<Id, List<String>> spByAcc = new Map<Id, List<String>>();
        Map<Id, Set<String>> branchByAcc = new Map<Id, Set<String>>();
        for (AccountTeamMember atm : [
            SELECT AccountId, User.Name, Branch__c FROM AccountTeamMember
            WHERE AccountId IN :pageAccIds AND TeamMemberRole IN (:ROLE_II, :ROLE_RI)
            ORDER BY TeamMemberRole
        ]) {
            if (!spByAcc.containsKey(atm.AccountId)) { spByAcc.put(atm.AccountId, new List<String>()); }
            if (atm.User != null && String.isNotBlank(atm.User.Name)
                    && !spByAcc.get(atm.AccountId).contains(atm.User.Name)) {
                spByAcc.get(atm.AccountId).add(atm.User.Name);
            }
            if (String.isNotBlank(atm.Branch__c)) {
                if (!branchByAcc.containsKey(atm.AccountId)) { branchByAcc.put(atm.AccountId, new Set<String>()); }
                branchByAcc.get(atm.AccountId).add(atm.Branch__c);
            }
        }

        // ---- build rows ---------------------------------------------
        for (Account acc : pageAccts) {
            SalesRow row = new SalesRow();
            row.soldToParty = acc.Name;
            row.custCode = acc.SAP_Customer_Code__c;
            row.orderValue = round2(ovByAcc.containsKey(acc.Id) ? ovByAcc.get(acc.Id) : 0);
            row.netSales = round2(nsByAcc.containsKey(acc.Id) ? nsByAcc.get(acc.Id) : 0);
            // Pending Order Value = Sales Value − Invoiced Value (what's ordered but not yet billed).
            row.pendingOrder = round2(row.orderValue - row.netSales);
            row.remainingCreditLimit = acc.RemainingCreditLimit__c;

            if (buByAcc.containsKey(acc.Id)) {
                List<String> bus = new List<String>(buByAcc.get(acc.Id)); bus.sort();
                row.businessUnit = String.join(bus, ', ');
            }

            String pin = String.isBlank(acc.BillingPostalCode) ? null : acc.BillingPostalCode.trim();
            if (pin != null && regionByPin.containsKey(pin)) {
                List<String> regs = new List<String>(regionByPin.get(pin)); regs.sort();
                row.regionName = String.join(regs, ', ');
            }
            if (branchByAcc.containsKey(acc.Id)) {
                List<String> brs = new List<String>(branchByAcc.get(acc.Id)); brs.sort();
                row.branchName = String.join(brs, ', ');
            }
            if (spByAcc.containsKey(acc.Id)) { row.salesPerson = String.join(spByAcc.get(acc.Id), ', '); }

            res.rows.add(row);
        }
        return res;
    }

    private static String divToBu(String div) {
        return (div != null && II_DIVS.contains(div)) ? 'I&I' : 'R&I';
    }
    private static void addBu(Map<Id, Set<String>> m, Id acc, String bu) {
        if (!m.containsKey(acc)) { m.put(acc, new Set<String>()); }
        m.get(acc).add(bu);
    }
    /** SUM() returns null when every row in the group is null; treat that as zero. */
    private static Decimal nz(Decimal d) { return d == null ? 0 : d; }

    /**
     * Customer for an order. Prefer the Opportunity's Account (unchanged behaviour
     * for opportunity-linked orders), and fall back to the Order's own Account for
     * orders raised without an Opportunity.
     */
    private static Id resolveAccount(Id oppId, Id oppAccountId, Id orderAccountId) {
        if (oppId != null && oppAccountId != null) { return oppAccountId; }
        return orderAccountId;
    }

    /**
     * Division for an order.
     *   Linked to an Opportunity -> the Opportunity's Division_Code__c.
     *   Raised without an Opportunity -> the division is carried as the Pricebook
     *   name on the Order (e.g. pricebook "02" == division 02).
     * Returns null when neither yields a real division code (e.g. pricebook
     * "Standard Price Book", or no pricebook at all).
     */
    private static String resolveDivision(Id oppId, String oppDivision, String pricebookName) {
        if (oppId != null && String.isNotBlank(oppDivision)) { return oppDivision; }
        if (String.isBlank(pricebookName)) { return null; }
        String pb = pricebookName.trim();
        return validDivisionCodes().contains(pb) ? pb : null;
    }

    private static Set<String> divCodeCache;
    /** Active Division_Code__c picklist values — the only strings that are real divisions. */
    private static Set<String> validDivisionCodes() {
        if (divCodeCache == null) {
            divCodeCache = new Set<String>();
            for (Schema.PicklistEntry pe : Opportunity.Division_Code__c.getDescribe().getPicklistValues()) {
                if (pe.isActive()) { divCodeCache.add(pe.getValue()); }
            }
        }
        return divCodeCache;
    }

    private static Decimal round2(Decimal d) { return d == null ? 0 : d.setScale(2, System.RoundingMode.HALF_UP); }
}