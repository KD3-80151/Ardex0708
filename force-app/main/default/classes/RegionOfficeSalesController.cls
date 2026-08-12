/**
 * RegionOfficeSalesController
 * -----------------------------------------------------------------------------
 * Powers the "Region & Sales Office wise Sales" report (child of the app,
 * under Sales and Order Status).
 *
 * Rows = Region -> Sales Office (with a subtotal per region and a grand total).
 * Columns = per Division: OrderValue (Σ Order.Total_Amount__c, i.e. "Sales Indent
 *           Amount With Discount & Tax") and InvoicedValue (Σ Invoice_Line_Item__c
 *           Amount__c − Total_Discount__c + SGST_Amount__c + CGST_Amount__c
 *           + IGST_Amount__c + Cess_Value__c), plus a Total group.
 * Both exclude Opportunity stages that are not real sales — same rule as
 * SalespersonSalesTargetController, so the two reports reconcile.
 *
 * Region + Sales Office are resolved from each order/invoice's Account billing
 * pincode + the division's business unit, via Territory_Pincode_Mapping__c.
 */
public with sharing class RegionOfficeSalesController {

    private static final String BU_II = 'Infrastructure and Industrial';
    private static final String BU_RI = 'Retail and Institutional';
    private static final Set<String> II_DIVS = new Set<String>{ '02', '23' };
    private static final List<String> MONTHS = new List<String>{
        'January','February','March','April','May','June',
        'July','August','September','October','November','December'
    };

    public class RegionSalesResponse {
        @AuraEnabled public List<String> divisionCodes;
        @AuraEnabled public List<SalesRow> rows;
        @AuraEnabled public List<Option> fiscalYears;
        @AuraEnabled public List<Option> months;
        @AuraEnabled public List<Option> businessUnits;
        @AuraEnabled public String selectedFiscalYearId;
        @AuraEnabled public String selectedFiscalYearName;
        @AuraEnabled public String selectedMonth;
        @AuraEnabled public String selectedBusinessUnit;
        @AuraEnabled public Decimal grandOrderValue;
        @AuraEnabled public Decimal grandNetSales;
        @AuraEnabled public Integer regionCount;
        @AuraEnabled public Integer officeCount;
    }

    public class Option {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
        public Option(String l, String v) { label = l; value = v; }
    }

    public class SalesRow {
        @AuraEnabled public String region;
        @AuraEnabled public String salesOffice;
        @AuraEnabled public String city;           // Account.BillingCity (blank if none)
        @AuraEnabled public String rowType;        // 'office' | 'subtotal' | 'grand'
        @AuraEnabled public Decimal totalOrderValue;
        @AuraEnabled public Decimal totalNetSales;
        @AuraEnabled public Map<String, DivCell> cells;
    }

    public class DivCell {
        @AuraEnabled public Decimal orderValue;
        @AuraEnabled public Decimal netSales;
    }

    @AuraEnabled(cacheable=true)
    public static RegionSalesResponse getRegionSales(String fiscalYearId, String monthName,
                                                     String businessUnit) {
        Set<Id> scopeAccts = ReportVisibilityService.accountScopeOrThrow();
        RegionSalesResponse res = new RegionSalesResponse();
        res.rows = new List<SalesRow>();
        res.divisionCodes = new List<String>();
        res.grandOrderValue = 0;
        res.grandNetSales = 0;
        res.regionCount = 0;
        res.officeCount = 0;

        // Business Unit filter options (map to divisions: II = 02/23, RI = the rest).
        res.businessUnits = new List<Option>{
            new Option(BU_II, BU_II), new Option(BU_RI, BU_RI)
        };
        String buFilter = (String.isNotBlank(businessUnit)
            && (businessUnit == BU_II || businessUnit == BU_RI)) ? businessUnit : null;
        res.selectedBusinessUnit = buFilter;

        // ---- filter options -----------------------------------------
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

        // Opportunity stages whose orders/invoices are NOT counted as sales.
        // Kept identical to SalespersonSalesTargetController so both reports agree.
        Set<String> excludedStages = new Set<String>{
            'Discovery', 'Sampling', 'Pricing', 'Quote', 'Closed Lost'
        };

        // ---- 1) order value by pincode + city + division ------------
        //          Order Value = Σ Order.Total_Amount__c ("Sales Indent Amount With
        //          Discount & Tax"). Each order's amount is counted in the month its
        //          INVOICE falls (aligns Order Value with Invoiced Value for the
        //          period), and only for non-excluded Opportunity stages.
        //          key = pin | city | div   (city = Account.BillingCity, may be blank)
        Map<String, Decimal> ovByKey = new Map<String, Decimal>();
        Set<String> pincodes = new Set<String>();
        Set<String> divisionsPresent = new Set<String>();
        Map<Id, Order> ordSeenRo = new Map<Id, Order>();
        String ovQ = 'SELECT Order__c, Order__r.Total_Amount__c, Order__r.Account.BillingCity, '
            + 'Order__r.Account.BillingPostalCode, Order__r.Opportunity.Division_Code__c, '
            + 'Order__r.OpportunityId, Order__r.Pricebook2.Name '
            + 'FROM Invoice__c '
            + 'WHERE Inv_Date__c >= :startDate AND Inv_Date__c <= :endDate '
            + 'AND Order__r.Account.BillingPostalCode != null '
            + 'AND Order__r.Opportunity.StageName NOT IN :excludedStages';
        if (scopeAccts != null) { ovQ += ' AND Order__r.AccountId IN :scopeAccts'; }
        for (Invoice__c inv : (List<Invoice__c>) Database.query(ovQ)) {
            if (inv.Order__c != null) { ordSeenRo.put(inv.Order__c, inv.Order__r); }
        }
        for (Order o : ordSeenRo.values()) {
            String div = resolveDivision(o.OpportunityId, o.Opportunity.Division_Code__c,
                                         (o.Pricebook2 != null) ? o.Pricebook2.Name : null);
            if (div == null) { continue; }   // no division we can attribute the order to
            if (buFilter != null && !divInBu(div, buFilter)) { continue; }
            String pin = o.Account.BillingPostalCode.trim();
            String city = String.isBlank(o.Account.BillingCity) ? '' : o.Account.BillingCity.trim();
            String k = pin + '|' + city + '|' + div;
            Decimal ov = o.Total_Amount__c == null ? 0 : o.Total_Amount__c;
            ovByKey.put(k, (ovByKey.containsKey(k) ? ovByKey.get(k) : 0) + ov);
            pincodes.add(pin); divisionsPresent.add(div);
        }

        // ---- 2) invoiced value by pincode + city + division ---------
        //          Invoiced Value = Σ (Amount − Total Discount + SGST + CGST + IGST + Cess).
        //          SOQL cannot evaluate an expression inside SUM(), but Σ(a−b+c) ≡ Σa − Σb + Σc,
        //          so each component is summed separately and combined below.
        //          Same excluded-stage rule as the Order Value query above.
        Map<String, Decimal> nsByKey = new Map<String, Decimal>();
        String nsQ = 'SELECT Invoice__r.Order__r.Account.BillingPostalCode pin, '
            + 'Invoice__r.Order__r.Account.BillingCity city, '
            + 'Invoice__r.Order__r.Opportunity.Division_Code__c div, '
            + 'Invoice__r.Order__r.OpportunityId oppId, '
            + 'Invoice__r.Order__r.Pricebook2.Name pb, '
            + 'SUM(Amount__c) amt, '
            + 'SUM(Total_Discount__c) disc, '
            + 'SUM(SGST_Amount__c) sgst, '
            + 'SUM(CGST_Amount__c) cgst, '
            + 'SUM(IGST_Amount__c) igst, '
            + 'SUM(Cess_Value__c) cess '
            + 'FROM Invoice_Line_Item__c '
            + 'WHERE Invoice__r.Order__r.Account.BillingPostalCode != null '
            + 'AND Invoice__r.Order__r.Opportunity.StageName NOT IN :excludedStages '
            + 'AND Invoice__r.Inv_Date__c >= :startDate AND Invoice__r.Inv_Date__c <= :endDate';
        if (scopeAccts != null) { nsQ += ' AND Invoice__r.Order__r.AccountId IN :scopeAccts'; }
        nsQ += ' GROUP BY Invoice__r.Order__r.Account.BillingPostalCode, '
            + 'Invoice__r.Order__r.Account.BillingCity, '
            + 'Invoice__r.Order__r.Opportunity.Division_Code__c, '
            + 'Invoice__r.Order__r.OpportunityId, '
            + 'Invoice__r.Order__r.Pricebook2.Name';
        for (AggregateResult ar : (List<AggregateResult>) Database.query(nsQ)) {
            String div = resolveDivision((Id) ar.get('oppId'), (String) ar.get('div'),
                                         (String) ar.get('pb'));
            if (div == null) { continue; }   // no division we can attribute the invoice to
            if (buFilter != null && !divInBu(div, buFilter)) { continue; }
            String pin = ((String) ar.get('pin')).trim();
            String cityRaw = (String) ar.get('city');
            String city = String.isBlank(cityRaw) ? '' : cityRaw.trim();
            Decimal ns = nz((Decimal) ar.get('amt'))
                       - nz((Decimal) ar.get('disc'))
                       + nz((Decimal) ar.get('sgst'))
                       + nz((Decimal) ar.get('cgst'))
                       + nz((Decimal) ar.get('igst'))
                       + nz((Decimal) ar.get('cess'));
            String k = pin + '|' + city + '|' + div;
            nsByKey.put(k, (nsByKey.containsKey(k) ? nsByKey.get(k) : 0) + (ns == null ? 0 : ns));
            pincodes.add(pin); divisionsPresent.add(div);
        }

        if (pincodes.isEmpty()) { res.divisionCodes = orderedDivisions(divisionsPresent); return res; }

        // ---- 3) territory map: pincode|BU -> {region, office} -------
        Map<String, Territory_Pincode_Mapping__c> tpmByKey = new Map<String, Territory_Pincode_Mapping__c>();
        for (Territory_Pincode_Mapping__c tpm : [
            SELECT Pincode__c, Business_Unit__c, Region__c, Branch__c
            FROM Territory_Pincode_Mapping__c
            WHERE Pincode__c IN :pincodes AND Business_Unit__c IN (:BU_II, :BU_RI)
              AND Region__c != null
        ]) {
            String key = tpm.Pincode__c + '|' + tpm.Business_Unit__c;
            if (!tpmByKey.containsKey(key)) { tpmByKey.put(key, tpm); }
        }

        res.divisionCodes = orderedDivisions(divisionsPresent);

        // ---- 4) accumulate region -> office -> city -> division ----
        // ov/ns keyed region||office||city||div
        Map<String, Decimal> ov = new Map<String, Decimal>();
        Map<String, Decimal> ns = new Map<String, Decimal>();
        // region -> ordered set of "office||city" rows
        Map<String, Set<String>> ocByRegion = new Map<String, Set<String>>();
        Set<String> distinctOffices = new Set<String>();  // region||office

        for (String pinCityDiv : new Set<String>(joinKeys(ovByKey.keySet(), nsByKey.keySet()))) {
            List<String> parts = pinCityDiv.split('\\|', -1);   // keep empty city
            String pin = parts[0];
            String city = parts.size() > 1 ? parts[1] : '';
            String div = parts.size() > 2 ? parts[2] : '';
            String bu = II_DIVS.contains(div) ? BU_II : BU_RI;
            Territory_Pincode_Mapping__c tpm = tpmByKey.get(pin + '|' + bu);
            if (tpm == null) { continue; } // no territory match -> skipped
            String region = tpm.Region__c;
            String office = String.isBlank(tpm.Branch__c) ? '(Unnamed)' : tpm.Branch__c;
            String oc = office + '||' + city;
            String key = region + '||' + office + '||' + city + '||' + div;

            Decimal ovVal = ovByKey.containsKey(pinCityDiv) ? ovByKey.get(pinCityDiv) : 0;
            Decimal nsVal = nsByKey.containsKey(pinCityDiv) ? nsByKey.get(pinCityDiv) : 0;
            ov.put(key, (ov.containsKey(key) ? ov.get(key) : 0) + ovVal);
            ns.put(key, (ns.containsKey(key) ? ns.get(key) : 0) + nsVal);

            if (!ocByRegion.containsKey(region)) { ocByRegion.put(region, new Set<String>()); }
            ocByRegion.get(region).add(oc);
            distinctOffices.add(region + '||' + office);
        }

        // ---- 5) build ordered rows with subtotals ------------------
        // rows: Region -> Sales Office -> City, then a per-region subtotal.
        List<String> regions = new List<String>(ocByRegion.keySet());
        regions.sort();
        res.regionCount = regions.size();
        Decimal grandOv = 0, grandNs = 0;

        for (String region : regions) {
            List<String> ocs = new List<String>(ocByRegion.get(region));
            ocs.sort();  // sorts by office then city
            Map<String, DivCell> regionAgg = new Map<String, DivCell>();
            Decimal regOv = 0, regNs = 0;

            for (String oc : ocs) {
                List<String> ocParts = oc.split('\\|\\|', -1);
                String office = ocParts[0];
                String city = ocParts.size() > 1 ? ocParts[1] : '';
                SalesRow row = new SalesRow();
                row.region = region;
                row.salesOffice = office;
                row.city = city;
                row.rowType = 'office';
                row.cells = new Map<String, DivCell>();
                Decimal rowOv = 0, rowNs = 0;

                for (String div : res.divisionCodes) {
                    String key = region + '||' + office + '||' + city + '||' + div;
                    Decimal cellOv = ov.containsKey(key) ? ov.get(key) : 0;
                    Decimal cellNs = ns.containsKey(key) ? ns.get(key) : 0;
                    if (cellOv == 0 && cellNs == 0) { continue; }
                    DivCell c = new DivCell();
                    c.orderValue = round2(cellOv);
                    c.netSales = round2(cellNs);
                    row.cells.put(div, c);
                    rowOv += cellOv; rowNs += cellNs;
                    accum(regionAgg, div, cellOv, cellNs);
                }
                row.totalOrderValue = round2(rowOv);
                row.totalNetSales = round2(rowNs);
                res.rows.add(row);
                regOv += rowOv; regNs += rowNs;
            }

            // region subtotal
            SalesRow sub = new SalesRow();
            sub.region = region + ' Total';
            sub.salesOffice = '';
            sub.city = '';
            sub.rowType = 'subtotal';
            sub.cells = new Map<String, DivCell>();
            for (String div : res.divisionCodes) {
                if (regionAgg.containsKey(div)) { sub.cells.put(div, roundCell(regionAgg.get(div))); }
            }
            sub.totalOrderValue = round2(regOv);
            sub.totalNetSales = round2(regNs);
            res.rows.add(sub);

            grandOv += regOv; grandNs += regNs;
        }

        // grand total row
        SalesRow grand = new SalesRow();
        grand.region = 'Grand Total';
        grand.salesOffice = '';
        grand.city = '';
        grand.rowType = 'grand';
        grand.cells = new Map<String, DivCell>();
        for (String div : res.divisionCodes) {
            Decimal gOv = 0, gNs = 0;
            for (String key : ov.keySet()) { if (key.endsWith('||' + div)) { gOv += ov.get(key); } }
            for (String key : ns.keySet()) { if (key.endsWith('||' + div)) { gNs += ns.get(key); } }
            if (gOv != 0 || gNs != 0) {
                DivCell c = new DivCell();
                c.orderValue = round2(gOv); c.netSales = round2(gNs);
                grand.cells.put(div, c);
            }
        }
        grand.totalOrderValue = round2(grandOv);
        grand.totalNetSales = round2(grandNs);
        res.rows.add(grand);

        res.grandOrderValue = round2(grandOv);
        res.grandNetSales = round2(grandNs);
        res.officeCount = distinctOffices.size();
        return res;
    }

    // ---- helpers ----
    private static void accum(Map<String, DivCell> m, String div, Decimal ov, Decimal ns) {
        if (!m.containsKey(div)) { DivCell c = new DivCell(); c.orderValue = 0; c.netSales = 0; m.put(div, c); }
        m.get(div).orderValue += ov;
        m.get(div).netSales += ns;
    }
    private static DivCell roundCell(DivCell c) {
        DivCell r = new DivCell(); r.orderValue = round2(c.orderValue); r.netSales = round2(c.netSales); return r;
    }
    private static Set<String> joinKeys(Set<String> a, Set<String> b) {
        Set<String> s = new Set<String>(); s.addAll(a); s.addAll(b); return s;
    }
    private static List<String> orderedDivisions(Set<String> present) {
        List<String> ordered = new List<String>();
        Set<String> remaining = new Set<String>(present);
        for (String code : activeDivisionCodes()) {
            if (remaining.contains(code)) { ordered.add(code); remaining.remove(code); }
        }
        List<String> leftovers = new List<String>(remaining); leftovers.sort();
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
    /**
     * Division for an order.
     *   Linked to an Opportunity -> the Opportunity's Division_Code__c.
     *   Raised without an Opportunity -> the division is carried as the Pricebook
     *   name on the Order (e.g. pricebook "02" == division 02).
     * Returns null when neither yields a real division code (e.g. pricebook
     * "Standard Price Book", or no pricebook at all) — such orders cannot be
     * placed in a division column and are skipped.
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

    /** Does a division belong to the selected Business Unit? (II = 02/23, RI = the rest.) */
    private static Boolean divInBu(String div, String bu) {
        if (bu == BU_II) { return II_DIVS.contains(div); }
        if (bu == BU_RI) { return !II_DIVS.contains(div); }
        return true;
    }

    /** SUM() returns null when every row in the group is null; treat that as zero. */
    private static Decimal nz(Decimal d) { return d == null ? 0 : d; }

    private static Decimal round2(Decimal d) { return d == null ? 0 : d.setScale(2, System.RoundingMode.HALF_UP); }
}