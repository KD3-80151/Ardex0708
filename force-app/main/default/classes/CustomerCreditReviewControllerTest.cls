/**
 * Tests for CustomerCreditReviewController.
 */
@IsTest
private class CustomerCreditReviewControllerTest {

    @TestSetup
    static void setup() {
        Id me = UserInfo.getUserId();

        Account acc = new Account(Name = 'Credit Review Co', SAP_Customer_Code__c = 'CR-001',
            BillingPostalCode = '999001', Business_Unit__c = 'Infrastructure and Industrial',
            Division_Code__c = '02', Credit_Limit__c = 445000, Engagement_Status__c = 'Active',
            CurrencyIsoCode = 'INR');
        insert acc;

        insert new Territory_Pincode_Mapping__c(Pincode__c = '999001',
            Business_Unit__c = 'Infrastructure and Industrial', Territory_Code__c = 'IN99',
            Territory_Zone_Name__c = 'MUMBAI TEST', Region__c = 'West', Branch__c = 'Mumbai',
            Assigned_To__c = me);

        insert new AccountTeamMember(AccountId = acc.Id, UserId = me, TeamMemberRole = 'Sales I and I');

        Project__c proj = new Project__c(Account__c = acc.Id, Project_Purpose__c = 'New',
            Project_Location__Street__s = '1 St', Project_Location__City__s = 'LA',
            Project_Location__PostalCode__s = '90001', Project_Location__StateCode__s = 'CA',
            Project_Location__CountryCode__s = 'US');
        insert proj;

        Opportunity opp = new Opportunity(Name = 'CR Opp', AccountId = acc.Id, OwnerId = me,
            StageName = 'Prospecting', CloseDate = Date.today(), Project__c = proj.Id,
            Division_Code__c = '02', CurrencyIsoCode = 'INR');
        insert opp;

        Order ord = new Order(AccountId = acc.Id, OpportunityId = opp.Id, EffectiveDate = Date.today(),
            Status = 'Draft', CurrencyIsoCode = 'INR');
        insert ord;

        // Pending = Amount__c − Outstanding_Received_Amount__c (rollup of Collections).
        // Inv 1: billed 8000, received 3000 -> pending 5000 ; Inv 2: billed 3000, no receipt -> pending 3000
        List<Invoice__c> invs = new List<Invoice__c>{
            new Invoice__c(Order__c = ord.Id, Inv_Date__c = Date.newInstance(2026, 1, 1),
                Amount__c = 8000, CurrencyIsoCode = 'INR'),
            new Invoice__c(Order__c = ord.Id, Inv_Date__c = Date.newInstance(2025, 5, 1),
                Amount__c = 3000, CurrencyIsoCode = 'INR')
        };
        insert invs;
        insert new Collection__c(Invoice__c = invs[0].Id, Collected_Amount__c = 3000,
            SAP_Collection_Numer__c = 'COL-CR-1', CurrencyIsoCode = 'INR');
    }

    @IsTest
    static void testReview() {
        Test.startTest();
        CustomerCreditReviewController.CreditResponse res =
            CustomerCreditReviewController.getCreditReview(null, null, null, null, null, 25, 1);
        Test.stopTest();

        System.assertEquals(1, res.totalCustomers, 'One customer');
        System.assertEquals(8000.00, res.totalAmount, 'Total outstanding');
        System.assertEquals(8000.00, res.overdueAmount, 'Both invoices overdue');

        CustomerCreditReviewController.CreditRow row = res.rows[0];
        System.assertEquals('CR-001', row.customerCode);
        System.assertEquals('Credit Review Co', row.customerName);
        System.assertEquals('Infrastructure and Industrial', row.salesSegment, 'Sales Segment = Business Unit');
        System.assertEquals('West', row.region);
        System.assertEquals('Mumbai', row.soName, 'Branch column now shows TPM Branch');
        System.assertNotEquals(null, row.salesPerson, 'Salesperson from team');
        System.assertEquals(8000.00, row.amount, 'Row amount');
        System.assertEquals(4.45, row.dclLimitLakhs, 'DCL = 445000/1L');
        System.assertEquals('Active', row.status, 'Engagement status');
        System.assertEquals(5000.00, row.buckets.get('January'), 'Jan bucket');
        System.assertEquals(3000.00, row.buckets.get('December and prior'), 'Old bucket');
        // Blank credit columns.
        System.assertEquals(null, row.legalStatus);
        System.assertEquals(null, row.gstSlab);
    }

    @IsTest
    static void testFilters() {
        Test.startTest();
        CustomerCreditReviewController.CreditResponse byCode =
            CustomerCreditReviewController.getCreditReview('CR-0', null, null, null, null, 25, 1);
        CustomerCreditReviewController.CreditResponse none =
            CustomerCreditReviewController.getCreditReview('ZZZ', null, null, null, null, 500, 9);
        Test.stopTest();

        System.assertEquals(1, byCode.totalCustomers, 'Matched by code');
        System.assertEquals(0, none.totalCustomers, 'No match');
        System.assertEquals(200, none.pageSize, 'Page size capped');
    }

    @IsTest
    static void testRegionBranchSalespersonFilters() {
        String meName = [SELECT Name FROM User WHERE Id = :UserInfo.getUserId()].Name;

        Test.startTest();
        CustomerCreditReviewController.CreditResponse byRegion =
            CustomerCreditReviewController.getCreditReview(null, null, 'West', null, null, 25, 1);
        CustomerCreditReviewController.CreditResponse byBranch =
            CustomerCreditReviewController.getCreditReview(null, null, null, 'Mumbai', null, 25, 1);
        CustomerCreditReviewController.CreditResponse bySalesperson =
            CustomerCreditReviewController.getCreditReview(null, null, null, null, meName, 25, 1);
        CustomerCreditReviewController.CreditResponse noneRegion =
            CustomerCreditReviewController.getCreditReview(null, null, 'North', null, null, 25, 1);
        CustomerCreditReviewController.FilterOptions opts =
            CustomerCreditReviewController.getFilterOptions();
        Test.stopTest();

        System.assertEquals(1, byRegion.totalCustomers, 'Region West matched');
        System.assertEquals(1, byBranch.totalCustomers, 'Branch Mumbai matched');
        System.assertEquals(1, bySalesperson.totalCustomers, 'Salesperson matched');
        System.assertEquals(0, noneRegion.totalCustomers, 'Region North -> none');
        System.assert(opts.regions.contains('West'), 'Region option present');
        System.assert(opts.branches.contains('Mumbai'), 'Branch option present');
        System.assert(opts.salespersons.contains(meName), 'Salesperson option present');
    }
}