/**
 * Tests for SalespersonSalesTargetController.
 * Builds Fiscal Year + Monthly Targets (2 divisions) + Opportunities (owner +
 * division) + Orders + Invoices for the running user, then asserts the pivot.
 */
@IsTest
private class SalespersonSalesTargetControllerTest {

    private static Id fyId;

    @TestSetup
    static void setup() {
        Id me = UserInfo.getUserId();

        Fiscal_Year__c fy = new Fiscal_Year__c(
            Name = 'FY Test 25-26',
            Start_Date__c = Date.newInstance(2026, 2, 1),
            End_Date__c = Date.newInstance(2026, 3, 31));
        insert fy;

        // A before-save flow requires the target's user to be assigned to the
        // division's business unit via Territory_Pincode_Mapping__c
        // (02 -> Infrastructure and Industrial, 05 -> Retail and Institutional).
        insert new List<Territory_Pincode_Mapping__c>{
            new Territory_Pincode_Mapping__c(Assigned_To__c = me, Pincode__c = '999001',
                Business_Unit__c = 'Infrastructure and Industrial', Region__c = 'South 1'),
            new Territory_Pincode_Mapping__c(Assigned_To__c = me, Pincode__c = '999001',
                Business_Unit__c = 'Retail and Institutional', Region__c = 'South 1')
        };

        // Monthly targets: division 02 = 5,00,000 ; division 05 = 2,00,000
        insert new List<Monthly_Target__c>{
            new Monthly_Target__c(Fiscal_Year__c = fy.Id, User__c = me, Division_Code__c = '02',
                                  Month__c = 'February', Target_Amount__c = 500000, CurrencyIsoCode = 'INR'),
            new Monthly_Target__c(Fiscal_Year__c = fy.Id, User__c = me, Division_Code__c = '05',
                                  Month__c = 'February', Target_Amount__c = 200000, CurrencyIsoCode = 'INR')
        };

        Id pbId = Test.getStandardPricebookId();
        Date invDate = Date.newInstance(2026, 2, 15);
        // Each division gets its own account (a validation blocks two Draft
        // orders on one account).
        buildDivision(me, pbId, '02', 'Infrastructure and Industrial', 300000, invDate);
        buildDivision(me, pbId, '05', 'Retail and Institutional', 100000, invDate);
    }

    private static void buildDivision(Id ownerId, Id pbId, String div, String bu,
                                      Decimal netSales, Date invDate) {
        Account acc = new Account(Name = 'SP Test ' + div, Division_Code__c = div,
                                  Business_Unit__c = bu, CurrencyIsoCode = 'INR');
        insert acc;
        Project__c proj = new Project__c(
            Account__c = acc.Id, Project_Purpose__c = 'New',
            Project_Location__Street__s = '1 Test Street',
            Project_Location__City__s = 'Los Angeles',
            Project_Location__PostalCode__s = '90001',
            Project_Location__StateCode__s = 'CA',
            Project_Location__CountryCode__s = 'US');
        insert proj;
        Opportunity opp = new Opportunity(Name = 'SP Opp ' + div, AccountId = acc.Id, OwnerId = ownerId,
                                          StageName = 'Prospecting', CloseDate = Date.today(),
                                          Project__c = proj.Id, Division_Code__c = div, CurrencyIsoCode = 'INR');
        insert opp;
        Order ord = new Order(AccountId = acc.Id, OpportunityId = opp.Id, EffectiveDate = invDate,
                              Status = 'Draft', Pricebook2Id = pbId, CurrencyIsoCode = 'INR');
        insert ord;
        Invoice__c inv = new Invoice__c(Order__c = ord.Id, Inv_Date__c = invDate, CurrencyIsoCode = 'INR');
        insert inv;
        insert new Invoice_Line_Item__c(Invoice__c = inv.Id, Amount__c = netSales, CurrencyIsoCode = 'INR');
    }

    @IsTest
    static void testPivot() {
        fyId = [SELECT Id FROM Fiscal_Year__c LIMIT 1].Id;

        Test.startTest();
        SalespersonSalesTargetController.SalesResponse res =
            SalespersonSalesTargetController.getSalesVsTarget(fyId, 'February', null, 25, 1);
        Test.stopTest();

        System.assertEquals(1, res.totalSalespersons, 'One salesperson');
        System.assert(res.divisionCodes.contains('02'), 'Division 02 present');
        System.assert(res.divisionCodes.contains('05'), 'Division 05 present');

        SalespersonSalesTargetController.SalesRow row = res.rows[0];
        System.assertEquals(7.00, row.targetLakhs, 'Overall target = (500000+200000)/1L');
        System.assertEquals('South 1', row.region, 'Region from territory mapping');

        SalespersonSalesTargetController.DivisionCell c02 = row.cells.get('02');
        System.assertNotEquals(null, c02, 'Division 02 cell present');
        System.assertEquals(500000.00, c02.target, 'Div 02 target');
        System.assertEquals(300000.00, c02.netSales, 'Div 02 net sales');
        System.assertEquals(60.00, c02.achievementPercent, 'Div 02 achievement %');
        System.assertNotEquals(null, c02.orderValue, 'Div 02 order value populated');

        SalespersonSalesTargetController.DivisionCell c05 = row.cells.get('05');
        System.assertEquals(200000.00, c05.target, 'Div 05 target');
        System.assertEquals(100000.00, c05.netSales, 'Div 05 net sales');

        // Row total across divisions
        System.assertEquals(700000.00, row.total.target, 'Total target');
        System.assertEquals(400000.00, row.total.netSales, 'Total net sales');

        // Summary
        System.assertEquals(7.00, res.summary.totalTargetLakhs);
        System.assertEquals(400000.00, res.summary.totalNetSales);
        System.assertEquals(57.14, res.summary.achievementPercent, 'Overall achievement %');
    }

    @IsTest
    static void testFiltersAndDefaults() {
        fyId = [SELECT Id FROM Fiscal_Year__c LIMIT 1].Id;

        Test.startTest();
        // name filter
        String myName = [SELECT Name FROM User WHERE Id = :UserInfo.getUserId()].Name;
        SalespersonSalesTargetController.SalesResponse byName =
            SalespersonSalesTargetController.getSalesVsTarget(fyId, 'February',
                myName.substring(0, 3), 25, 1);
        // a month with no targets/sales
        SalespersonSalesTargetController.SalesResponse empty =
            SalespersonSalesTargetController.getSalesVsTarget(fyId, 'August', null, 25, 1);
        // blank inputs -> defaults populate options and do not fail
        SalespersonSalesTargetController.SalesResponse def =
            SalespersonSalesTargetController.getSalesVsTarget(null, null, null, 500, 9);
        Test.stopTest();

        System.assertEquals(1, byName.totalSalespersons, 'Matched by name');
        System.assertEquals(0, empty.totalSalespersons, 'No data in August');
        System.assert(!def.fiscalYears.isEmpty(), 'Fiscal year options returned');
        System.assertEquals(12, def.months.size(), 'Twelve months returned');
        System.assertEquals(200, def.pageSize, 'Page size capped');
    }
}