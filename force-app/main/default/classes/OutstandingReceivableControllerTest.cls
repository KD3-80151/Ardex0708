/**
 * Tests for OutstandingReceivableController.
 * Builds Account (SAP code, pincode, BU) + territory mapping + team member +
 * Opportunity/Order/Invoices with outstanding amounts spread across every
 * ageing bucket.
 */
@IsTest
private class OutstandingReceivableControllerTest {

    @TestSetup
    static void setup() {
        Account acc = new Account(
            Name = 'AR Test Customer',
            SAP_Customer_Code__c = 'SAP-AR-001',
            BillingPostalCode = '999001',
            Business_Unit__c = 'Infrastructure and Industrial');
        insert acc;

        // Territory mapping: pincode -> region for the I&I business unit.
        insert new Territory_Pincode_Mapping__c(
            Pincode__c = '999001',
            Business_Unit__c = 'Infrastructure and Industrial',
            Region__c = 'South 1');

        // Sales I&I team member = the running user.
        insert new AccountTeamMember(
            AccountId = acc.Id,
            UserId = UserInfo.getUserId(),
            TeamMemberRole = 'Sales I and I');

        Product2 prod = new Product2(Name = 'AR PROD', ProductCode = 'AR-1',
                                     IsActive = true, CurrencyIsoCode = 'INR');
        insert prod;
        Id pbId = Test.getStandardPricebookId();
        PricebookEntry pbe = new PricebookEntry(Pricebook2Id = pbId, Product2Id = prod.Id,
                                                UnitPrice = 100, IsActive = true);
        insert pbe;

        Project__c proj = new Project__c(
            Account__c = acc.Id, Project_Purpose__c = 'New',
            Project_Location__Street__s = '1 Test Street',
            Project_Location__City__s = 'Los Angeles',
            Project_Location__PostalCode__s = '90001',
            Project_Location__StateCode__s = 'CA',
            Project_Location__CountryCode__s = 'US');
        insert proj;

        Opportunity opp = new Opportunity(Name = 'AR Opp', AccountId = acc.Id,
                                          StageName = 'Prospecting', CloseDate = Date.today(),
                                          Project__c = proj.Id, Division_Code__c = '02');
        insert opp;

        Order ord = new Order(AccountId = acc.Id, OpportunityId = opp.Id,
                              EffectiveDate = Date.today(), Status = 'Draft', Pricebook2Id = pbId);
        insert ord;

        // Invoices spread across every ageing bucket. Amount shown =
        // Outstanding_Pending_Amount__c (Amount__c − Received). No receipts here,
        // so Pending = Amount__c = the bucket value.
        Date t = Date.today();
        List<Date> dates = new List<Date>{
            t.addDays(-10), t.addDays(-45), t.addDays(-75), t.addDays(-120),
            t.addDays(-250), t.addDays(-500), t.addDays(-900)
        };
        List<Decimal> amts = new List<Decimal>{ 1000, 2000, 500, 700, 800, 900, 1100 };

        List<Invoice__c> invs = new List<Invoice__c>();
        for (Integer i = 0; i < dates.size(); i++) {
            invs.add(new Invoice__c(Order__c = ord.Id, Inv_Date__c = dates[i],
                Amount__c = amts[i], CurrencyIsoCode = 'INR'));
        }
        insert invs;
    }

    @IsTest
    static void testAgeingBuckets() {
        Test.startTest();
        OutstandingReceivableController.ReceivableResponse res =
            OutstandingReceivableController.getReceivableAgeing(null, null, 25, 1);
        Test.stopTest();

        System.assertEquals(1, res.totalCustomers, 'One customer with outstanding');
        System.assertEquals(1, res.rows.size());

        OutstandingReceivableController.ReceivableRow row = res.rows[0];
        System.assertEquals('SAP-AR-001', row.customerCode);
        System.assertEquals('AR Test Customer', row.customerName);
        System.assertEquals('02', row.divisions, 'Division from the invoice opportunity');
        System.assertEquals('South 1', row.region, 'Region from pincode mapping');
        System.assertNotEquals(null, row.soName, 'SO name from team member');

        OutstandingReceivableController.Buckets b = row.amounts;
        System.assertEquals(7000.00, b.amount, 'Total outstanding');
        System.assertEquals(1000.00, b.d0_30);
        System.assertEquals(2000.00, b.d31_60);
        System.assertEquals(500.00, b.d61_90);
        System.assertEquals(700.00, b.d91_180);
        System.assertEquals(800.00, b.d181_365);
        System.assertEquals(900.00, b.d366_730);
        System.assertEquals(1100.00, b.dAbove730);

        // Grand-total summary mirrors the single customer.
        System.assertEquals(7000.00, res.summary.amount);
        System.assertEquals(1, res.summary.customerCount);
    }

    @IsTest
    static void testFilters() {
        Test.startTest();
        OutstandingReceivableController.ReceivableResponse byCode =
            OutstandingReceivableController.getReceivableAgeing('SAP-AR', null, 25, 1);
        OutstandingReceivableController.ReceivableResponse byName =
            OutstandingReceivableController.getReceivableAgeing(null, 'AR Test', 25, 1);
        OutstandingReceivableController.ReceivableResponse none =
            OutstandingReceivableController.getReceivableAgeing('NOPE', null, 500, 9);
        Test.stopTest();

        System.assertEquals(1, byCode.totalCustomers, 'Matched by SAP code');
        System.assertEquals(1, byName.totalCustomers, 'Matched by name');
        System.assertEquals(0, none.totalCustomers, 'No match');
        System.assertEquals(200, none.pageSize, 'Page size capped');
    }
}