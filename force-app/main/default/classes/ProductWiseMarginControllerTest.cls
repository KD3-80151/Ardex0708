/**
 * Tests for ProductWiseMarginController.
 * Builds the full chain: Product2 -> PricebookEntry -> Opportunity(Division) ->
 * Order -> OrderItem -> Invoice__c(Inv_Date) -> Invoice_Line_Item__c.
 */
@IsTest
private class ProductWiseMarginControllerTest {

    @TestSetup
    static void setup() {
        Account acc = new Account(Name = 'Margin Test Account',
                                  Division_Code__c = '02;05');
        insert acc;

        // Two products with a known per-unit weight (COGS now lives on the invoice line).
        Product2 pA = new Product2(Name = 'ALPHA CEMENT 10KG', ProductCode = 'A-10',
                                   IsActive = true, Family = 'Miscellaneous',
                                   Weight_per_Unit__c = 100, CurrencyIsoCode = 'INR');
        Product2 pB = new Product2(Name = 'BETA SPACER 2MM', ProductCode = 'B-02',
                                   IsActive = true, Family = 'Tools',
                                   Weight_per_Unit__c = 50, CurrencyIsoCode = 'INR');
        insert new List<Product2>{ pA, pB };

        Id pbId = Test.getStandardPricebookId();
        PricebookEntry peA = new PricebookEntry(Pricebook2Id = pbId, Product2Id = pA.Id,
                                                UnitPrice = 500, IsActive = true);
        PricebookEntry peB = new PricebookEntry(Pricebook2Id = pbId, Product2Id = pB.Id,
                                                UnitPrice = 200, IsActive = true);
        insert new List<PricebookEntry>{ peA, peB };

        // Opportunity requires a Project; Project requires a purpose and a
        // full location (street/city/state/pincode/country) per validation rules.
        Project__c proj = new Project__c(
            Account__c = acc.Id,
            Project_Purpose__c = 'New',
            Project_Location__Street__s = '1 Test Street',
            Project_Location__City__s = 'Los Angeles',
            Project_Location__PostalCode__s = '90001',
            Project_Location__StateCode__s = 'CA',
            Project_Location__CountryCode__s = 'US');
        insert proj;

        // Opportunity carries the single Division Code (02).
        Opportunity opp = new Opportunity(Name = 'Margin Opp 02', AccountId = acc.Id,
                                          StageName = 'Prospecting',
                                          CloseDate = Date.today(),
                                          Project__c = proj.Id,
                                          Division_Code__c = '02');
        insert opp;

        Order ord = new Order(AccountId = acc.Id, OpportunityId = opp.Id,
                              EffectiveDate = Date.today(), Status = 'Draft',
                              Pricebook2Id = pbId);
        insert ord;

        OrderItem oiA = new OrderItem(OrderId = ord.Id, PricebookEntryId = peA.Id,
                                      Product2Id = pA.Id, Quantity = 10, UnitPrice = 500);
        OrderItem oiB = new OrderItem(OrderId = ord.Id, PricebookEntryId = peB.Id,
                                      Product2Id = pB.Id, Quantity = 20, UnitPrice = 200);
        insert new List<OrderItem>{ oiA, oiB };

        // Invoice dated in the current month.
        Date invDate = Date.newInstance(Date.today().year(), Date.today().month(), 15);
        Invoice__c inv = new Invoice__c(Order__c = ord.Id, Inv_Date__c = invDate,
                                        Amount__c = 9000, CurrencyIsoCode = 'INR');
        insert inv;

        // Line items: Amount = net sales, Others_SAC__c = quantity. INR so SOQL
        // SUM() (which reports in corporate currency) needs no conversion.
        // AEI_COGS__c on the line = total line COGS (10000*10 and 5000*20).
        // GST amounts let the "gross" report add tax back: Alpha +50000, Beta +36000.
        Invoice_Line_Item__c iliA = new Invoice_Line_Item__c(
            Invoice__c = inv.Id, Order_Product__c = oiA.Id,
            Amount__c = 500000, Others_SAC__c = 10, AEI_COGS__c = 100000, CurrencyIsoCode = 'INR',
            SGST_Amount__c = 25000, CGST_Amount__c = 25000);
        Invoice_Line_Item__c iliB = new Invoice_Line_Item__c(
            Invoice__c = inv.Id, Order_Product__c = oiB.Id,
            Amount__c = 200000, Others_SAC__c = 20, AEI_COGS__c = 100000, CurrencyIsoCode = 'INR',
            IGST_Amount__c = 36000);
        insert new List<Invoice_Line_Item__c>{ iliA, iliB };
    }

    @IsTest
    static void testMarginsForCurrentMonth() {
        String yr = String.valueOf(Date.today().year());
        List<String> mths = new List<String>{ String.valueOf(Date.today().month()) };

        Test.startTest();
        ProductWiseMarginController.MarginResponse res =
            ProductWiseMarginController.getProductWiseMargins(yr, mths, null, 25, 1);
        Test.stopTest();

        System.assertEquals(2, res.totalProducts, 'Two products should have invoiced lines');
        System.assertEquals(1, res.totalPages, 'One page expected');
        System.assert(res.divisionCodes.contains('02'), 'Division 02 should be present');

        // Rows are ordered by product name: ALPHA first.
        ProductWiseMarginController.ProductRow alpha = res.rows[0];
        System.assertEquals('ALPHA CEMENT 10KG', alpha.materialDescription);
        System.assertEquals('A-10', alpha.materialCode);
        System.assertEquals('Miscellaneous', alpha.productCategory);
        System.assertEquals('A-10', alpha.productCode);

        ProductWiseMarginController.DivisionCell cell = alpha.cells.get('02');
        System.assertNotEquals(null, cell, 'Alpha should have a cell for division 02');
        System.assertEquals(5.00, cell.netSalesLakhs, 'Net sales = 500000/100000');
        System.assertEquals(1.00, cell.aeiCogsLakhs, 'COGS = 10000 * 10 / 100000');
        // Margin % = (500000 - 100000) / 500000 * 100 = 80.00
        System.assertEquals(80.00, cell.marginPercent, 'Margin % check');
        // Net weight = Product2.Weight_per_Unit__c(100) * qty(10) / 1000 = 1.00 ton
        System.assertEquals(1.00, cell.netWeightMT, 'Net weight from Total_Weight_in_Tons__c');

        // Per-row TOTAL across divisions (Alpha only sells in 02, so total = 02).
        System.assertNotEquals(null, alpha.total, 'Alpha total present');
        System.assertEquals(5.00, alpha.total.netSalesLakhs, 'Total net sales');
        System.assertEquals(1.00, alpha.total.aeiCogsLakhs, 'Total COGS');
        System.assertEquals(80.00, alpha.total.marginPercent, 'Total margin %');

        // Month-wide KPI summary across both products (700000 sales, 200000 COGS).
        System.assertNotEquals(null, res.summary, 'Summary present');
        System.assertEquals(2, res.summary.productsWithSales, 'Two products sold');
        System.assertEquals(7.00, res.summary.netSalesLakhs, 'Summary net sales');
        System.assertEquals(2.00, res.summary.aeiCogsLakhs, 'Summary COGS');
        System.assertEquals(71.43, res.summary.marginPercent, 'Summary margin %');
    }

    @IsTest
    static void testMarginsGrossIncludesGst() {
        String yr = String.valueOf(Date.today().year());
        List<String> mths = new List<String>{ String.valueOf(Date.today().month()) };

        Test.startTest();
        ProductWiseMarginController.MarginResponse gross =
            ProductWiseMarginController.getProductWiseMarginsGross(yr, mths, null, 25, 1);
        Test.stopTest();

        // Alpha invoiced value INCLUDING GST = (500000 + 50000)/100000 = 5.50 lakhs.
        ProductWiseMarginController.DivisionCell cell = gross.rows[0].cells.get('02');
        System.assertEquals(5.50, cell.netSalesLakhs, 'Alpha invoiced value incl GST');
        // Margin % = (550000 - 100000)/550000*100 = 81.82
        System.assertEquals(81.82, cell.marginPercent, 'Margin recomputed on gross value');
        // Summary across both products: (700000 + 86000)/100000 = 7.86 lakhs.
        System.assertEquals(7.86, gross.summary.netSalesLakhs, 'Summary invoiced value incl GST');
    }

    @IsTest
    static void testProductNameFilterAndPaging() {
        String yr = String.valueOf(Date.today().year());
        List<String> mths = new List<String>{ String.valueOf(Date.today().month()) };

        Test.startTest();
        ProductWiseMarginController.MarginResponse res =
            ProductWiseMarginController.getProductWiseMargins(yr, mths, 'BETA', 1, 1);
        Test.stopTest();

        System.assertEquals(1, res.totalProducts, 'Only BETA matches the filter');
        System.assertEquals('BETA SPACER 2MM', res.rows[0].materialDescription);
    }

    @IsTest
    static void testEmptyMonthAndClamping() {
        // A month with no invoices.
        Date past = Date.today().addMonths(-24);
        String pastYr = String.valueOf(past.year());
        List<String> pastM = new List<String>{ String.valueOf(past.month()) };

        Test.startTest();
        ProductWiseMarginController.MarginResponse noInvoices =
            ProductWiseMarginController.getProductWiseMargins(pastYr, pastM, null, 25, 1);
        // Blank year/months + oversized page number should not fail.
        ProductWiseMarginController.MarginResponse clamp =
            ProductWiseMarginController.getProductWiseMargins(null, null, null, 500, 99);
        Test.stopTest();

        // All products still listed even when the month has no invoices;
        // the division cells are simply blank.
        System.assertEquals(2, noInvoices.totalProducts, 'All products listed regardless of invoices');
        System.assertEquals(2, noInvoices.rows.size(), 'Both product rows returned');
        System.assert(noInvoices.rows[0].cells.isEmpty(), 'No division cells for a month without invoices');
        System.assert(!noInvoices.divisionCodes.isEmpty(), 'Full division column set always returned');
        System.assertEquals(200, clamp.pageSize, 'Page size capped at 200');
    }
}