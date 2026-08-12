/**
 * Tests for ProductGroupSalesTargetController.
 * Running user gets targets in divisions 02 & 05 plus matching net-sales actuals.
 */
@IsTest
private class ProductGroupSalesTargetControllerTest {

    @TestSetup
    static void setup() {
        Id me = UserInfo.getUserId();

        Fiscal_Year__c fy = new Fiscal_Year__c(Name = 'FY PG 25-26',
            Start_Date__c = Date.newInstance(2026, 2, 1), End_Date__c = Date.newInstance(2026, 3, 31));
        insert fy;

        insert new List<Territory_Pincode_Mapping__c>{
            new Territory_Pincode_Mapping__c(Assigned_To__c = me, Pincode__c = '995001',
                Business_Unit__c = 'Infrastructure and Industrial', Region__c = 'South 1',
                Territory_Zone_Name__c = 'SOUTH ZONE'),
            new Territory_Pincode_Mapping__c(Assigned_To__c = me, Pincode__c = '995001',
                Business_Unit__c = 'Retail and Institutional', Region__c = 'South 1',
                Territory_Zone_Name__c = 'SOUTH ZONE')
        };

        insert new List<Monthly_Target__c>{
            new Monthly_Target__c(Fiscal_Year__c = fy.Id, User__c = me, Division_Code__c = '02',
                Month__c = 'February', Target_Amount__c = 500000, CurrencyIsoCode = 'INR'),
            new Monthly_Target__c(Fiscal_Year__c = fy.Id, User__c = me, Division_Code__c = '05',
                Month__c = 'February', Target_Amount__c = 200000, CurrencyIsoCode = 'INR')
        };

        Date d = Date.newInstance(2026, 2, 15);
        buildActuals(me, '02', 'Infrastructure and Industrial', 300000, d);
        buildActuals(me, '05', 'Retail and Institutional', 100000, d);
    }

    private static void buildActuals(Id ownerId, String div, String bu, Decimal netSales, Date d) {
        Account acc = new Account(Name = 'PG ' + div, Division_Code__c = div,
            Business_Unit__c = bu, CurrencyIsoCode = 'INR');
        insert acc;
        Project__c proj = new Project__c(Account__c = acc.Id, Project_Purpose__c = 'New',
            Project_Location__Street__s = '1 St', Project_Location__City__s = 'LA',
            Project_Location__PostalCode__s = '90001', Project_Location__StateCode__s = 'CA',
            Project_Location__CountryCode__s = 'US');
        insert proj;
        Opportunity opp = new Opportunity(Name = 'PG Opp ' + div, AccountId = acc.Id, OwnerId = ownerId,
            StageName = 'Prospecting', CloseDate = Date.today(), Project__c = proj.Id,
            Division_Code__c = div, CurrencyIsoCode = 'INR');
        insert opp;
        Order ord = new Order(AccountId = acc.Id, OpportunityId = opp.Id, EffectiveDate = d,
            Status = 'Draft', CurrencyIsoCode = 'INR');
        insert ord;
        Invoice__c inv = new Invoice__c(Order__c = ord.Id, Inv_Date__c = d, CurrencyIsoCode = 'INR');
        insert inv;
        insert new Invoice_Line_Item__c(Invoice__c = inv.Id, Amount__c = netSales, CurrencyIsoCode = 'INR');
    }

    @IsTest
    static void testTargetVsActuals() {
        Id fyId = [SELECT Id FROM Fiscal_Year__c LIMIT 1].Id;
        Test.startTest();
        ProductGroupSalesTargetController.TargetResponse res =
            ProductGroupSalesTargetController.getTargetVsActuals(fyId, 'February', null, 25, 1);
        Test.stopTest();

        System.assertEquals(2, res.totalRows, 'Two salesperson-division rows');
        System.assertEquals(700000.00, res.totalTarget, 'Total target');
        System.assertEquals(400000.00, res.totalActuals, 'Total actuals');
        System.assertEquals(57.14, res.overallAchievement, 'Overall achievement %');

        for (ProductGroupSalesTargetController.TargetRow row : res.rows) {
            System.assertEquals('South 1', row.region, 'Region resolved');
            System.assertEquals('SOUTH ZONE', row.branch, 'Branch resolved');
            if (row.divisionCode == '02') {
                System.assertEquals(500000.00, row.salesTarget);
                System.assertEquals(300000.00, row.actuals);
                System.assertEquals(60.00, row.achievementPercent, 'Div 02 achievement');
            }
            if (row.divisionCode == '05') {
                System.assertEquals(200000.00, row.salesTarget);
                System.assertEquals(100000.00, row.actuals);
                System.assertEquals(50.00, row.achievementPercent, 'Div 05 achievement');
            }
        }
    }

    @IsTest
    static void testDefaultsAndEmpty() {
        Id fyId = [SELECT Id FROM Fiscal_Year__c LIMIT 1].Id;
        Test.startTest();
        ProductGroupSalesTargetController.TargetResponse def =
            ProductGroupSalesTargetController.getTargetVsActuals(null, null, null, 25, 1);
        ProductGroupSalesTargetController.TargetResponse empty =
            ProductGroupSalesTargetController.getTargetVsActuals(fyId, 'August', null, 500, 9);
        Test.stopTest();

        System.assert(!def.fiscalYears.isEmpty(), 'Fiscal year options');
        System.assertEquals(12, def.months.size(), 'Twelve months');
        System.assertEquals(0, empty.totalRows, 'No data in August');
    }
}