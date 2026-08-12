/**
 * Tests for ProductGroupMonthlySalesController.
 * Chain: Product2(Family) -> PricebookEntry -> Opportunity(div 05, R&I) ->
 * Order -> OrderItem -> Invoice(2025 baseline + 2026 report) -> Invoice_Line_Item.
 */
@IsTest
private class ProductGroupMonthlySalesControllerTest {

    @TestSetup
    static void setup() {
        insert new Territory_Pincode_Mapping__c(Pincode__c = '995001',
            Business_Unit__c = 'Retail and Institutional', Region__c = 'South 1',
            Territory_Zone_Name__c = 'South1_Retail_and_Institutional', Assigned_To__c = UserInfo.getUserId());

        Account acc = new Account(Name = 'PG Test Account', Division_Code__c = '05',
            Business_Unit__c = 'Retail and Institutional', BillingPostalCode = '995001');
        insert acc;

        Product2 p = new Product2(Name = 'PG TILE FIX 20KG', ProductCode = 'PG-20',
            IsActive = true, Family = 'Tools', CurrencyIsoCode = 'INR');
        insert p;

        Id pbId = Test.getStandardPricebookId();
        PricebookEntry pe = new PricebookEntry(Pricebook2Id = pbId, Product2Id = p.Id,
            UnitPrice = 500, IsActive = true);
        insert pe;

        Project__c proj = new Project__c(Account__c = acc.Id, Project_Purpose__c = 'New',
            Project_Location__Street__s = '1 St', Project_Location__City__s = 'LA',
            Project_Location__PostalCode__s = '90001', Project_Location__StateCode__s = 'CA',
            Project_Location__CountryCode__s = 'US');
        insert proj;

        Opportunity opp = new Opportunity(Name = 'PG Opp 05', AccountId = acc.Id,
            StageName = 'Prospecting', CloseDate = Date.today(), Project__c = proj.Id,
            Division_Code__c = '05');
        insert opp;

        Order ord = new Order(AccountId = acc.Id, OpportunityId = opp.Id,
            EffectiveDate = Date.newInstance(2026, 1, 1), Status = 'Draft',
            Pricebook2Id = pbId);
        insert ord;

        OrderItem oi = new OrderItem(OrderId = ord.Id, PricebookEntryId = pe.Id,
            Product2Id = p.Id, Quantity = 10, UnitPrice = 500);
        insert oi;

        // baseline 2025 = 60000 ; report 2026: Jan 100000, Mar 50000
        insert new List<Invoice__c>{
            new Invoice__c(Order__c = ord.Id, Inv_Date__c = Date.newInstance(2025, 6, 15), CurrencyIsoCode = 'INR'),
            new Invoice__c(Order__c = ord.Id, Inv_Date__c = Date.newInstance(2026, 1, 15), CurrencyIsoCode = 'INR'),
            new Invoice__c(Order__c = ord.Id, Inv_Date__c = Date.newInstance(2026, 3, 15), CurrencyIsoCode = 'INR')
        };
        List<Invoice__c> invs = [SELECT Id, Inv_Date__c FROM Invoice__c WHERE Order__c = :ord.Id ORDER BY Inv_Date__c];
        // baseline 2025: Amount 60000, no discount -> net 60000
        // report 2026 Jan: Amount 100000, discount 10000 -> net 90000; +SGST 8100 +CGST 8100 -> gross 106200
        // report 2026 Mar: Amount 50000, no discount/tax -> net 50000, gross 50000
        insert new List<Invoice_Line_Item__c>{
            new Invoice_Line_Item__c(Invoice__c = invs[0].Id, Order_Product__c = oi.Id, Amount__c = 60000, Others_SAC__c = 10, CurrencyIsoCode = 'INR'),
            new Invoice_Line_Item__c(Invoice__c = invs[1].Id, Order_Product__c = oi.Id, Amount__c = 100000, Total_Discount__c = 10000, SGST_Amount__c = 8100, CGST_Amount__c = 8100, Others_SAC__c = 10, CurrencyIsoCode = 'INR'),
            new Invoice_Line_Item__c(Invoice__c = invs[2].Id, Order_Product__c = oi.Id, Amount__c = 50000, Others_SAC__c = 10, CurrencyIsoCode = 'INR')
        };
    }

    private static ProductGroupMonthlySalesController.GroupRow rowFor(
            ProductGroupMonthlySalesController.Response res, String grp) {
        for (ProductGroupMonthlySalesController.GroupRow r : res.rows) {
            if (r.productGroup == grp) { return r; }
        }
        return null;
    }

    @IsTest
    static void testReport() {
        Test.startTest();
        ProductGroupMonthlySalesController.Response res =
            ProductGroupMonthlySalesController.getReport('2026', '2025', 'R&I', 'All');
        Test.stopTest();

        System.assertEquals(12, res.monthLabels.size());
        System.assertEquals('Jan-26', res.monthLabels[0]);
        System.assertEquals('R&I', res.selectedBusinessUnit);
        System.assertEquals(3, res.businessUnits.size());
        System.assert(res.regions.size() >= 2, 'All + at least one region');

        ProductGroupMonthlySalesController.GroupRow tools = rowFor(res, 'Tools');
        System.assertNotEquals(null, tools, 'Tools row exists');
        System.assertEquals(90000.00, tools.months[0].netSales, 'Jan net = 100000 - 10000 discount');
        System.assertEquals(106200.00, tools.months[0].grossValue, 'Jan gross = 90000 + 8100 + 8100');
        System.assertEquals(50000.00, tools.months[2].netSales, 'Mar net');
        System.assertEquals(50000.00, tools.months[2].grossValue, 'Mar gross = net (no tax)');
        System.assertEquals(140000.00, tools.total, 'Year net total (90000 + 50000)');
        System.assertEquals(11666.67, tools.yearAvg, 'Net total / 12');
        // gross = (90000 + 8100 + 8100) + 50000 = 156200
        System.assertEquals(156200.00, tools.grossValue, 'Gross value with tax');
        System.assertEquals(5000.00, tools.baseAvg, 'Baseline 60000/12');
        // growth = ((11666.67 - 5000)/5000)*100 = 133.33
        System.assertEquals(133.33, tools.growthPct, 'Growth %');

        // TOTAL row (only Tools has data)
        System.assertEquals(140000.00, res.totalRow.total, 'Grand net total');
        System.assertEquals(156200.00, res.totalRow.grossValue, 'Grand gross value');
        System.assertEquals(133.33, res.totalRow.growthPct, 'Grand growth');
    }

    @IsTest
    static void testDynamicDefaultsAndII() {
        Test.startTest();
        ProductGroupMonthlySalesController.Response def =
            ProductGroupMonthlySalesController.getReport(null, null, null, null);
        ProductGroupMonthlySalesController.Response ii =
            ProductGroupMonthlySalesController.getReport('2026', '2025', 'I&I', 'All');
        ProductGroupMonthlySalesController.Response all =
            ProductGroupMonthlySalesController.getReport('2026', '2025', 'All', 'All');
        Test.stopTest();

        System.assertEquals(String.valueOf(Date.today().year()), def.selectedReportYear, 'Report year = current');
        System.assertEquals(String.valueOf(Date.today().year() - 1), def.selectedBaselineYear, 'Baseline = last year');
        System.assertEquals('All', def.selectedBusinessUnit, 'Default BU = All');
        System.assertEquals(3, def.businessUnits.size(), 'All + R&I + I&I options');
        System.assertEquals('I&I', ii.selectedBusinessUnit, 'I&I selected');
        System.assert(!def.rows.isEmpty(), 'Product groups listed');
        // div 05 (R&I) data is visible under All, hidden under I&I
        ProductGroupMonthlySalesController.GroupRow allTools = rowFor(all, 'Tools');
        System.assertEquals(140000.00, allTools.total, 'All BU includes div-05 Tools');
        ProductGroupMonthlySalesController.GroupRow iiTools = rowFor(ii, 'Tools');
        System.assertEquals(0, iiTools.total, 'I&I excludes div-05 Tools');
    }
}