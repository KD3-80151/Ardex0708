/**
 * Tests for DealerBillingController.
 */
@IsTest
private class DealerBillingControllerTest {

    @TestSetup
    static void setup() {
        Id me = UserInfo.getUserId();
        Id dealerRt = [SELECT Id FROM RecordType
                       WHERE SObjectType = 'Account' AND DeveloperName = 'Channel_partner' LIMIT 1].Id;

        insert new Territory_Pincode_Mapping__c(Pincode__c = '994001',
            Business_Unit__c = 'Retail and Institutional', Region__c = 'West',
            Territory_Zone_Name__c = 'MUMBAI ZONE', Assigned_To__c = me);

        Account dealer = new Account(Name = 'Arihants Marbles', SAP_Customer_Code__c = '101785',
            RecordTypeId = dealerRt, BillingCity = 'GUWAHATI', BillingPostalCode = '994001',
            Business_Unit__c = 'Retail and Institutional', Division_Code__c = '05', CurrencyIsoCode = 'INR');
        insert dealer;

        Project__c proj = new Project__c(Account__c = dealer.Id, Project_Purpose__c = 'New',
            Project_Location__Street__s = '1 St', Project_Location__City__s = 'LA',
            Project_Location__PostalCode__s = '90001', Project_Location__StateCode__s = 'CA',
            Project_Location__CountryCode__s = 'US');
        insert proj;

        Opportunity opp = new Opportunity(Name = 'Dlr Opp', AccountId = dealer.Id, OwnerId = me,
            StageName = 'Prospecting', CloseDate = Date.today(), Project__c = proj.Id,
            Division_Code__c = '05', CurrencyIsoCode = 'INR');
        insert opp;

        Order ord = new Order(AccountId = dealer.Id, OpportunityId = opp.Id, EffectiveDate = Date.newInstance(2024, 1, 1),
            Status = 'Draft', CurrencyIsoCode = 'INR');
        insert ord;

        // Jan 2024 = 5000, Mar 2024 = 3000
        insert new List<Invoice__c>{
            new Invoice__c(Order__c = ord.Id, Inv_Date__c = Date.newInstance(2024, 1, 15), CurrencyIsoCode = 'INR'),
            new Invoice__c(Order__c = ord.Id, Inv_Date__c = Date.newInstance(2024, 3, 15), CurrencyIsoCode = 'INR')
        };
        List<Invoice__c> invs = [SELECT Id, Inv_Date__c FROM Invoice__c WHERE Order__c = :ord.Id ORDER BY Inv_Date__c];
        insert new List<Invoice_Line_Item__c>{
            new Invoice_Line_Item__c(Invoice__c = invs[0].Id, Amount__c = 5000, CurrencyIsoCode = 'INR'),
            new Invoice_Line_Item__c(Invoice__c = invs[1].Id, Amount__c = 3000, CurrencyIsoCode = 'INR')
        };
    }

    @IsTest
    static void testBilling() {
        Test.startTest();
        DealerBillingController.DealerResponse res =
            DealerBillingController.getDealerBilling('2024', null, null, 25, 1);
        Test.stopTest();

        System.assertEquals(12, res.monthLabels.size(), 'Twelve months');
        System.assertEquals('Jan-24', res.monthLabels[0], 'First month label');
        System.assertEquals(1, res.totalDealers, 'One dealer');
        System.assertEquals(8000.00, res.grandTotal, 'Grand total');

        DealerBillingController.DealerRow row = res.rows[0];
        System.assertEquals('101785', row.custCode);
        System.assertEquals('Arihants Marbles', row.dealerName);
        System.assertEquals('GUWAHATI', row.city);
        System.assertEquals('West', row.region);
        System.assertEquals('MUMBAI ZONE', row.branch);
        System.assertEquals(5000.00, row.months[0], 'January billing');
        System.assertEquals(3000.00, row.months[2], 'March billing');
        System.assertEquals(0, row.months[1], 'February empty');
        System.assertEquals(8000.00, row.total, 'Row total');
    }

    @IsTest
    static void testFiltersAndDefaults() {
        Test.startTest();
        DealerBillingController.DealerResponse byCode =
            DealerBillingController.getDealerBilling('2024', '10178', null, 25, 1);
        DealerBillingController.DealerResponse def =
            DealerBillingController.getDealerBilling(null, null, null, 25, 1);
        DealerBillingController.DealerResponse otherYear =
            DealerBillingController.getDealerBilling('2020', null, null, 25, 1);
        Test.stopTest();

        System.assertEquals(1, byCode.totalDealers, 'Matched by code');
        System.assert(!def.years.isEmpty(), 'Year options returned');
        System.assertEquals(String.valueOf(Date.today().year()), def.selectedYear, 'Defaults to current year');
        System.assertEquals(0, otherYear.totalDealers, 'No billing in 2020');
    }
}