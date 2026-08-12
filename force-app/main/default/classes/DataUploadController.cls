/**
 * DataUploadController
 * -----------------------------------------------------------------------------
 * Backs the "Data Uploads" tool (dataUploads LWC). Three CSV-driven bulk updates:
 *   product  -> Product2 (matched by StockKeepingUnit)
 *   cogs     -> Invoice_Line_Item__c.AEI_COGS__c (matched by Invoice SAP # + ILI SAP #)
 *   pending  -> Invoice__c.Pending_Amount__c (matched by Invoice SAP # + Customer SAP code)
 *
 * processUpload is ATOMIC: every row is validated first; if ANY row is invalid,
 * NO record is updated and the per-row errors are returned for display.
 */
public with sharing class DataUploadController {

    // ---- wrappers --------------------------------------------------------
    public class ExistingResponse {
        @AuraEnabled public List<Map<String, String>> rows = new List<Map<String, String>>();
        @AuraEnabled public Integer total = 0;
        @AuraEnabled public Integer pageNumber = 1;
        @AuraEnabled public Integer pageSize = 10;
        @AuraEnabled public Integer totalPages = 0;
    }
    public class RowResult {
        @AuraEnabled public Integer rowNum;
        @AuraEnabled public List<String> values;
        @AuraEnabled public String status;    // 'ok' | 'error'
        @AuraEnabled public String message;
        public RowResult(Integer n, List<String> v) { rowNum = n; values = v; status = 'ok'; message = ''; }
    }
    public class UploadResult {
        @AuraEnabled public Boolean overallSuccess = true;
        @AuraEnabled public Integer totalRows = 0;
        @AuraEnabled public Integer successCount = 0;
        @AuraEnabled public Integer errorCount = 0;
        @AuraEnabled public List<RowResult> rows = new List<RowResult>();
    }

    // =====================================================================
    /**
     * @param doCommit  false = validate only (show the result table); true = validate
     *                  AND, if every row is valid, commit the updates (Save button).
     */
    @AuraEnabled
    public static UploadResult processUpload(String mode, String rowsJson, Boolean doCommit) {
        List<List<String>> data = (List<List<String>>) JSON.deserialize(rowsJson, List<List<String>>.class);
        UploadResult res = new UploadResult();
        res.totalRows = data.size();
        for (Integer i = 0; i < data.size(); i++) { res.rows.add(new RowResult(i + 1, data[i])); }

        if (mode == 'product')      { validateProduct(res); }
        else if (mode == 'cogs')    { validateCogs(res); }
        else if (mode == 'pending') { validatePending(res); }
        else { throw new AuraHandledException('Unknown upload mode: ' + mode); }

        for (RowResult r : res.rows) { if (r.status == 'error') { res.errorCount++; } else { res.successCount++; } }
        res.overallSuccess = (res.errorCount == 0 && res.totalRows > 0);

        // atomic: only commit on Save AND when every row is valid
        if (doCommit == true && res.overallSuccess) {
            if (mode == 'product')      { commitProduct(res); }
            else if (mode == 'cogs')    { commitCogs(res); }
            else if (mode == 'pending') { commitPending(res); }
        }
        return res;
    }

    // ---- PRODUCT ---------------------------------------------------------
    // columns: SKU | Family | Tax% | Include as part of kit | Product is color
    private static Map<Integer, Product2> pendingProducts = new Map<Integer, Product2>();
    private static void validateProduct(UploadResult res) {
        Set<String> skus = new Set<String>();
        for (RowResult r : res.rows) { if (r.values.size() > 0 && String.isNotBlank(r.values[0])) skus.add(r.values[0].trim()); }
        Map<String, Product2> bySku = new Map<String, Product2>();
        for (Product2 p : [SELECT Id, StockKeepingUnit FROM Product2 WHERE StockKeepingUnit IN :skus]) {
            bySku.put(p.StockKeepingUnit, p);
        }
        Set<String> validFamilies = picklistValues(Product2.Family);
        Set<String> seenSku = new Set<String>();
        pendingProducts.clear();

        for (RowResult r : res.rows) {
            List<String> v = padTo(r.values, 5);
            String sku = v[0].trim(), fam = v[1].trim(), tax = v[2].trim(), kit = v[3].trim(), col = v[4].trim();
            if (String.isBlank(sku)) { err(r, 'Product SKU Code is required'); continue; }
            if (!bySku.containsKey(sku)) { err(r, 'No product found with SKU "' + sku + '"'); continue; }
            if (seenSku.contains(sku)) { err(r, 'Duplicate SKU "' + sku + '" in file'); continue; }
            if (String.isNotBlank(fam) && !validFamilies.contains(fam)) { err(r, 'Invalid Product Family "' + fam + '"'); continue; }
            Decimal taxVal = null;
            if (String.isNotBlank(tax)) { taxVal = toDecimal(tax); if (taxVal == null) { err(r, 'Tax % "' + tax + '" is not a number'); continue; } }
            Boolean kitVal = toBool(kit); if (kitVal == null) { err(r, 'Include as part of kit "' + kit + '" is not true/false'); continue; }
            Boolean colVal = toBool(col); if (colVal == null) { err(r, 'Product is color "' + col + '" is not true/false'); continue; }

            seenSku.add(sku);
            Product2 p = new Product2(Id = bySku.get(sku).Id,
                Include_As_Part_Of_Kit__c = kitVal, Product_Is_Color__c = colVal);
            if (String.isNotBlank(fam)) { p.Family = fam; }
            if (taxVal != null) { p.Tax__c = taxVal; }
            pendingProducts.put(r.rowNum, p);
        }
    }
    private static void commitProduct(UploadResult res) { update pendingProducts.values(); }

    // ---- COGS ------------------------------------------------------------
    // columns: Invoice SAP Id | Invoice Line Item SAP Id | COGS Value
    private static Map<Integer, Invoice_Line_Item__c> pendingCogs = new Map<Integer, Invoice_Line_Item__c>();
    private static void validateCogs(UploadResult res) {
        Set<String> iliSaps = new Set<String>();
        for (RowResult r : res.rows) { List<String> v = padTo(r.values, 3); if (String.isNotBlank(v[1])) iliSaps.add(v[1].trim()); }
        Map<String, Invoice_Line_Item__c> byKey = new Map<String, Invoice_Line_Item__c>();
        for (Invoice_Line_Item__c l : [SELECT Id, SAP_Line_Item_Id__c, Invoice__r.SAP_Invoice_Number__c
                FROM Invoice_Line_Item__c WHERE SAP_Line_Item_Id__c IN :iliSaps]) {
            byKey.put(l.Invoice__r.SAP_Invoice_Number__c + '||' + l.SAP_Line_Item_Id__c, l);
        }
        pendingCogs.clear();
        for (RowResult r : res.rows) {
            List<String> v = padTo(r.values, 3);
            String invSap = v[0].trim(), iliSap = v[1].trim(), cogs = v[2].trim();
            if (String.isBlank(invSap)) { err(r, 'Invoice SAP Id is required'); continue; }
            if (String.isBlank(iliSap)) { err(r, 'Invoice Line Item SAP Id is required'); continue; }
            Decimal cogsVal = toDecimal(cogs);
            if (cogsVal == null) { err(r, 'COGS Value "' + cogs + '" is not a number'); continue; }
            Invoice_Line_Item__c l = byKey.get(invSap + '||' + iliSap);
            if (l == null) { err(r, 'No invoice line for Invoice "' + invSap + '" + Line "' + iliSap + '"'); continue; }
            pendingCogs.put(r.rowNum, new Invoice_Line_Item__c(Id = l.Id, AEI_COGS__c = cogsVal));
        }
    }
    private static void commitCogs(UploadResult res) { update pendingCogs.values(); }

    // ---- PENDING ---------------------------------------------------------
    // columns: Customer SAP code | Invoice SAP Id | Pending Amount
    private static Map<Integer, Invoice__c> pendingInv = new Map<Integer, Invoice__c>();
    private static void validatePending(UploadResult res) {
        Set<String> invSaps = new Set<String>();
        for (RowResult r : res.rows) { List<String> v = padTo(r.values, 3); if (String.isNotBlank(v[1])) invSaps.add(v[1].trim()); }
        Map<String, Invoice__c> byInv = new Map<String, Invoice__c>();
        for (Invoice__c inv : [SELECT Id, SAP_Invoice_Number__c, Order__r.Account.SAP_Customer_Code__c
                FROM Invoice__c WHERE SAP_Invoice_Number__c IN :invSaps]) {
            byInv.put(inv.SAP_Invoice_Number__c, inv);
        }
        pendingInv.clear();
        Set<String> seenInv = new Set<String>();
        for (RowResult r : res.rows) {
            List<String> v = padTo(r.values, 3);
            String cust = v[0].trim(), invSap = v[1].trim(), amt = v[2].trim();
            if (String.isBlank(cust)) { err(r, 'Customer SAP code is required'); continue; }
            if (String.isBlank(invSap)) { err(r, 'Invoice SAP Id is required'); continue; }
            Decimal amtVal = toDecimal(amt);
            if (amtVal == null) { err(r, 'Pending Amount "' + amt + '" is not a number'); continue; }
            Invoice__c inv = byInv.get(invSap);
            if (inv == null) { err(r, 'No invoice found with SAP Id "' + invSap + '"'); continue; }
            String invCust = (inv.Order__r != null && inv.Order__r.Account != null) ? inv.Order__r.Account.SAP_Customer_Code__c : null;
            if (invCust == null || invCust != cust) { err(r, 'Invoice "' + invSap + '" does not belong to customer "' + cust + '"'); continue; }
            if (seenInv.contains(invSap)) { err(r, 'Duplicate Invoice "' + invSap + '" in file'); continue; }
            seenInv.add(invSap);
            pendingInv.put(r.rowNum, new Invoice__c(Id = inv.Id, Pending_Amount__c = amtVal));
        }
    }
    private static void commitPending(UploadResult res) { update pendingInv.values(); }

    // =====================================================================
    @AuraEnabled(cacheable=true)
    public static ExistingResponse getExisting(String mode, Integer pageSize, Integer pageNumber) {
        if (pageSize == null || pageSize <= 0) { pageSize = 10; }
        if (pageSize > 100) { pageSize = 100; }
        if (pageNumber == null || pageNumber < 1) { pageNumber = 1; }
        ExistingResponse res = new ExistingResponse();
        res.pageSize = pageSize; res.pageNumber = pageNumber;

        if (mode == 'product') {
            res.total = [SELECT COUNT() FROM Product2 WHERE StockKeepingUnit != null];
            res.totalPages = pages(res.total, pageSize);
            Integer off = (pageNumber - 1) * pageSize;
            for (Product2 p : [SELECT StockKeepingUnit, Name, Family, Tax__c, Include_As_Part_Of_Kit__c, Product_Is_Color__c
                    FROM Product2 WHERE StockKeepingUnit != null ORDER BY Name NULLS LAST LIMIT :pageSize OFFSET :off]) {
                res.rows.add(new Map<String, String>{
                    'sku' => p.StockKeepingUnit, 'name' => p.Name, 'family' => str(p.Family),
                    'tax' => str(p.Tax__c), 'kit' => yn(p.Include_As_Part_Of_Kit__c), 'color' => yn(p.Product_Is_Color__c) });
            }
        } else if (mode == 'cogs') {
            res.total = [SELECT COUNT() FROM Invoice_Line_Item__c WHERE SAP_Line_Item_Id__c != null];
            res.totalPages = pages(res.total, pageSize);
            Integer off = (pageNumber - 1) * pageSize;
            for (Invoice_Line_Item__c l : [SELECT Invoice__r.SAP_Invoice_Number__c, SAP_Line_Item_Id__c,
                    Order_Product__r.Product2.Name, AEI_COGS__c
                    FROM Invoice_Line_Item__c WHERE SAP_Line_Item_Id__c != null
                    ORDER BY CreatedDate DESC LIMIT :pageSize OFFSET :off]) {
                res.rows.add(new Map<String, String>{
                    'invoiceSap' => str(l.Invoice__r.SAP_Invoice_Number__c), 'iliSap' => str(l.SAP_Line_Item_Id__c),
                    'product' => (l.Order_Product__r != null && l.Order_Product__r.Product2 != null) ? str(l.Order_Product__r.Product2.Name) : '',
                    'cogs' => str(l.AEI_COGS__c) });
            }
        } else if (mode == 'pending') {
            res.total = [SELECT COUNT() FROM Invoice__c WHERE SAP_Invoice_Number__c != null];
            res.totalPages = pages(res.total, pageSize);
            Integer off = (pageNumber - 1) * pageSize;
            for (Invoice__c inv : [SELECT SAP_Invoice_Number__c, Order__r.Account.SAP_Customer_Code__c,
                    Order__r.Account.Name, Amount__c, Pending_Amount__c
                    FROM Invoice__c WHERE SAP_Invoice_Number__c != null
                    ORDER BY CreatedDate DESC LIMIT :pageSize OFFSET :off]) {
                String cust = (inv.Order__r != null && inv.Order__r.Account != null) ? inv.Order__r.Account.SAP_Customer_Code__c : '';
                String custName = (inv.Order__r != null && inv.Order__r.Account != null) ? inv.Order__r.Account.Name : '';
                res.rows.add(new Map<String, String>{
                    'custCode' => str(cust), 'custName' => str(custName), 'invoiceSap' => str(inv.SAP_Invoice_Number__c),
                    'amount' => str(inv.Amount__c), 'pending' => str(inv.Pending_Amount__c) });
            }
        }
        return res;
    }

    // ---- helpers ---------------------------------------------------------
    private static void err(RowResult r, String msg) { r.status = 'error'; r.message = msg; }
    private static Integer pages(Integer total, Integer size) { return (Integer) Math.ceil((Decimal) total / size); }
    private static List<String> padTo(List<String> v, Integer n) {
        List<String> out = (v == null) ? new List<String>() : new List<String>(v);
        while (out.size() < n) { out.add(''); }
        return out;
    }
    private static Decimal toDecimal(String s) { try { return Decimal.valueOf(s.trim()); } catch (Exception e) { return null; } }
    private static Boolean toBool(String s) {
        if (String.isBlank(s)) { return false; }
        String t = s.trim().toLowerCase();
        if (t == 'true' || t == 'yes' || t == 'y' || t == '1') { return true; }
        if (t == 'false' || t == 'no' || t == 'n' || t == '0') { return false; }
        return null;
    }
    private static Set<String> picklistValues(Schema.SObjectField f) {
        Set<String> vals = new Set<String>();
        for (Schema.PicklistEntry pe : f.getDescribe().getPicklistValues()) { if (pe.isActive()) vals.add(pe.getValue()); }
        return vals;
    }
    private static String str(Object o) { return o == null ? '' : String.valueOf(o); }
    private static String yn(Boolean b) { return (b == true) ? 'Yes' : 'No'; }
}