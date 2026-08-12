/**
 * Tests for CustomerMonthlySalesController.
 * One customer, one order, invoices in baseline (2023) + report (2024) years.
 */
@IsTest
private class CustomerMonthlySalesControllerTest {

    @TestSetup
    static void setup() {
        Id me = UserInfo.getUserId();

        insert new Territory_Pincode_Mapping__c(Pincode__c = '996001',
            Business_Unit__c = 'Retail and Institutional', Region__c = 'West',
            Territory_Zone_Name__c = 'MUM ZONE', Assigned_To__c = me);

        Account acc = new Account(Name = 'Monthly Cust', SAP_Customer_Code__c = 'MC-001',
            BillingPostalCode = '996001', Business_Unit__c = 'Retail and Institutional',
            Division_Code__c = '05', CurrencyIsoCode = 'INR');
        insert acc;

        Project__c proj = new Project__c(Account__c = acc.Id, Project_Purpose__c = 'New',
            Project_Location__Street__s = '1 St', Project_Location__City__s = 'LA',
            Project_Location__PostalCode__s = '90001', Project_Location__StateCode__s = 'CA',
            Project_Location__CountryCode__s = 'US');
        insert proj;

        Opportunity opp = new Opportunity(Name = 'MC Opp', AccountId = acc.Id, OwnerId = me,
            StageName = 'Prospecting', CloseDate = Date.today(), Project__c = proj.Id,
            Division_Code__c = '05', CurrencyIsoCode = 'INR');
        insert opp;

        Order ord = new Order(AccountId = acc.Id, OpportunityId = opp.Id,
            EffectiveDate = Date.newInstance(2024, 1, 1), Status = 'Draft', CurrencyIsoCode = 'INR');
        insert ord;

        // baseline 2023 = 12000 ; report 2024: Jan 5000, Mar 3000
        insert new List<Invoice__c>{
            new Invoice__c(Order__c = ord.Id, Inv_Date__c = Date.newInstance(2023, 6, 15), CurrencyIsoCode = 'INR'),
            new Invoice__c(Order__c = ord.Id, Inv_Date__c = Date.newInstance(2024, 1, 15), CurrencyIsoCode = 'INR'),
            new Invoice__c(Order__c = ord.Id, Inv_Date__c = Date.newInstance(2024, 3, 15), CurrencyIsoCode = 'INR')
        };
        List<Invoice__c> invs = [SELECT Id, Inv_Date__c FROM Invoice__c WHERE Order__c = :ord.Id ORDER BY Inv_Date__c];
        insert new List<Invoice_Line_Item__c>{
            new Invoice_Line_Item__c(Invoice__c = invs[0].Id, Amount__c = 12000, CurrencyIsoCode = 'INR'),
            new Invoice_Line_Item__c(Invoice__c = invs[1].Id, Amount__c = 5000, CurrencyIsoCode = 'INR'),
            new Invoice_Line_Item__c(Invoice__c = invs[2].Id, Amount__c = 3000, CurrencyIsoCode = 'INR')
        };
    }

    @IsTest
    static void testMonthlySales() {
        Test.startTest();
        CustomerMonthlySalesController.MonthlyResponse res =
            CustomerMonthlySalesController.getMonthlySales('2024', '2023', null, null, 25, 1);
        Test.stopTest();

        System.assertEquals(12, res.monthLabels.size());
        System.assertEquals('Jan-24', res.monthLabels[0]);
        System.assertEquals(1, res.totalCustomers, 'One customer');
        System.assertEquals(8000.00, res.grandTotal, 'Grand total (report year)');

        CustomerMonthlySalesController.SalesRow row = res.rows[0];
        System.assertEquals('MC-001', row.sapCode);
        System.assertEquals('Monthly Cust', row.tradeDescription);
        System.assertEquals('05', row.divisions);
        System.assertEquals('West', row.region);
        System.assertEquals('MUM ZONE', row.branch);
        System.assertEquals(5000.00, row.months[0], 'January');
        System.assertEquals(3000.00, row.months[2], 'March');
        System.assertEquals(8000.00, row.total, 'Year total');
        System.assertEquals(666.67, row.avg12m, '12M avg');
        System.assertEquals(1000.00, row.baseAvg, 'Baseline 12000/12');
        // growth = (666.67 - 1000)/1000 * 100 = -33.33
        System.assertEquals(-33.33, row.growthPct, 'Growth %');
    }

    @IsTest
    static void testDefaultsAndZeroBaseline() {
        Test.startTest();
        // report 2024 but baseline 2020 (no data) -> growth null
        CustomerMonthlySalesController.MonthlyResponse noBase =
            CustomerMonthlySalesController.getMonthlySales('2024', '2020', null, null, 25, 1);
        CustomerMonthlySalesController.MonthlyResponse def =
            CustomerMonthlySalesController.getMonthlySales(null, null, null, null, 25, 1);
        Test.stopTest();

        System.assertEquals(null, noBase.rows[0].growthPct, 'Growth null when baseline is 0');
        System.assert(!def.years.isEmpty(), 'Year options');
    }
}