/**
 * Tests for CustomerSalesSummaryController.
 */
@IsTest
private class CustomerSalesSummaryControllerTest {

    @TestSetup
    static void setup() {
        Id me = UserInfo.getUserId();

        Fiscal_Year__c fy = new Fiscal_Year__c(Name = 'FY CS 25-26',
            Start_Date__c = Date.newInstance(2026, 2, 1), End_Date__c = Date.newInstance(2026, 3, 31));
        insert fy;

        insert new Territory_Pincode_Mapping__c(Pincode__c = '993001',
            Business_Unit__c = 'Infrastructure and Industrial', Region__c = 'West',
            Territory_Zone_Name__c = 'MUMBAI TEST', Assigned_To__c = me);

        Account acc = new Account(Name = 'Arihants Marbles', SAP_Customer_Code__c = '101785',
            BillingPostalCode = '993001', Business_Unit__c = 'Infrastructure and Industrial',
            Division_Code__c = '02', CurrencyIsoCode = 'INR');
        insert acc;

        insert new AccountTeamMember(AccountId = acc.Id, UserId = me, TeamMemberRole = 'Sales I and I');

        Project__c proj = new Project__c(Account__c = acc.Id, Project_Purpose__c = 'New',
            Project_Location__Street__s = '1 St', Project_Location__City__s = 'LA',
            Project_Location__PostalCode__s = '90001', Project_Location__StateCode__s = 'CA',
            Project_Location__CountryCode__s = 'US');
        insert proj;

        Opportunity opp = new Opportunity(Name = 'CS Opp', AccountId = acc.Id, OwnerId = me,
            StageName = 'Prospecting', CloseDate = Date.today(), Project__c = proj.Id,
            Division_Code__c = '02', CurrencyIsoCode = 'INR');
        insert opp;

        Date d = Date.newInstance(2026, 2, 15);
        Order ord = new Order(AccountId = acc.Id, OpportunityId = opp.Id, EffectiveDate = d,
            Status = 'Draft', CurrencyIsoCode = 'INR');
        insert ord;

        Invoice__c inv = new Invoice__c(Order__c = ord.Id, Inv_Date__c = d, CurrencyIsoCode = 'INR');
        insert inv;
        insert new Invoice_Line_Item__c(Invoice__c = inv.Id, Amount__c = 348618, CurrencyIsoCode = 'INR');
    }

    @IsTest
    static void testSummary() {
        Id fyId = [SELECT Id FROM Fiscal_Year__c LIMIT 1].Id;
        Test.startTest();
        CustomerSalesSummaryController.SalesSummaryResponse res =
            CustomerSalesSummaryController.getCustomerSales(fyId, 'February', null, null, null, 25, 1);
        Test.stopTest();

        System.assertEquals(1, res.totalCustomers, 'One customer');
        System.assertEquals(348618.00, res.totalNetSales, 'Grand net sales');

        CustomerSalesSummaryController.SalesRow row = res.rows[0];
        System.assertEquals('Arihants Marbles', row.soldToParty);
        System.assertEquals('101785', row.custCode);
        System.assertEquals('I&I', row.businessUnit, 'Division 02 -> I&I');
        System.assertEquals('West', row.regionName);
        System.assertEquals('MUMBAI TEST', row.branchName);
        System.assertNotEquals(null, row.salesPerson, 'Salesperson from team');
        System.assertEquals(348618.00, row.netSales, 'Net sales');
        System.assertEquals(null, row.pendingOrder, 'Pending order blank');
    }

    @IsTest
    static void testBusinessUnitFilter() {
        Id fyId = [SELECT Id FROM Fiscal_Year__c LIMIT 1].Id;
        Test.startTest();
        // Division 02 = I&I -> visible under I&I, hidden under R&I
        CustomerSalesSummaryController.SalesSummaryResponse ii =
            CustomerSalesSummaryController.getCustomerSales(fyId, 'February', null, null, 'I&I', 25, 1);
        CustomerSalesSummaryController.SalesSummaryResponse ri =
            CustomerSalesSummaryController.getCustomerSales(fyId, 'February', null, null, 'R&I', 25, 1);
        Test.stopTest();

        System.assertEquals(1, ii.totalCustomers, 'I&I shows the division-02 customer');
        System.assertEquals(348618.00, ii.totalNetSales, 'I&I net sales');
        System.assertEquals(0, ri.totalCustomers, 'R&I excludes the division-02 customer');
    }

    @IsTest
    static void testFiltersAndDefaults() {
        Id fyId = [SELECT Id FROM Fiscal_Year__c LIMIT 1].Id;
        Test.startTest();
        CustomerSalesSummaryController.SalesSummaryResponse byCode =
            CustomerSalesSummaryController.getCustomerSales(fyId, 'February', '10178', null, null, 25, 1);
        CustomerSalesSummaryController.SalesSummaryResponse none =
            CustomerSalesSummaryController.getCustomerSales(fyId, 'August', null, null, null, 500, 9);
        CustomerSalesSummaryController.SalesSummaryResponse def =
            CustomerSalesSummaryController.getCustomerSales(null, null, null, null, null, 25, 1);
        Test.stopTest();

        System.assertEquals(1, byCode.totalCustomers, 'Matched by code');
        System.assertEquals(0, none.totalCustomers, 'No sales in August');
        System.assert(!def.fiscalYears.isEmpty(), 'Fiscal year options');
        System.assertEquals(12, def.months.size(), 'Twelve months');
    }
}