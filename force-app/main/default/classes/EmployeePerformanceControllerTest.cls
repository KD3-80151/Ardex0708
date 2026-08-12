/**
 * Tests for EmployeePerformanceController.
 * Running user is the employee: targets (05+08) + 2026 actuals + 2025 baseline.
 */
@IsTest
private class EmployeePerformanceControllerTest {

    @TestSetup
    static void setup() {
        Id me = UserInfo.getUserId();

        insert new Territory_Pincode_Mapping__c(Assigned_To__c = me, Pincode__c = '997001',
            Business_Unit__c = 'Retail and Institutional', Region__c = 'West',
            Territory_Zone_Name__c = 'MUM ZONE');

        // Fiscal year that maps Jan–Dec months to calendar 2026.
        Fiscal_Year__c fy = new Fiscal_Year__c(Name = 'FY EP 2026',
            Start_Date__c = Date.newInstance(2026, 1, 1), End_Date__c = Date.newInstance(2026, 12, 31));
        insert fy;

        insert new List<Monthly_Target__c>{
            new Monthly_Target__c(Fiscal_Year__c = fy.Id, User__c = me, Division_Code__c = '05',
                Month__c = 'June', Target_Amount__c = 600000, CurrencyIsoCode = 'INR'),
            new Monthly_Target__c(Fiscal_Year__c = fy.Id, User__c = me, Division_Code__c = '08',
                Month__c = 'June', Target_Amount__c = 480000, CurrencyIsoCode = 'INR')
        };

        // div 05 account: baseline 2025 = 120000 ; 2026 Jan 100000, Mar 50000
        buildDiv('05', 120000, new Map<Date, Decimal>{
            Date.newInstance(2025, 6, 15) => 120000,
            Date.newInstance(2026, 1, 15) => 100000,
            Date.newInstance(2026, 3, 15) => 50000 });
        // div 08 account: baseline 2025 = 60000 ; 2026 Feb 80000
        buildDiv('08', 60000, new Map<Date, Decimal>{
            Date.newInstance(2025, 6, 15) => 60000,
            Date.newInstance(2026, 2, 15) => 80000 });
    }

    private static void buildDiv(String div, Decimal ignored, Map<Date, Decimal> invByDate) {
        Id me = UserInfo.getUserId();
        Account acc = new Account(Name = 'EP ' + div, Division_Code__c = div,
            Business_Unit__c = 'Retail and Institutional', BillingPostalCode = '997001', CurrencyIsoCode = 'INR');
        insert acc;
        Project__c proj = new Project__c(Account__c = acc.Id, Project_Purpose__c = 'New',
            Project_Location__Street__s = '1 St', Project_Location__City__s = 'LA',
            Project_Location__PostalCode__s = '90001', Project_Location__StateCode__s = 'CA',
            Project_Location__CountryCode__s = 'US');
        insert proj;
        Opportunity opp = new Opportunity(Name = 'EP Opp ' + div, AccountId = acc.Id, OwnerId = me,
            StageName = 'Prospecting', CloseDate = Date.today(), Project__c = proj.Id,
            Division_Code__c = div, CurrencyIsoCode = 'INR');
        insert opp;
        Order ord = new Order(AccountId = acc.Id, OpportunityId = opp.Id,
            EffectiveDate = Date.newInstance(2026, 1, 1), Status = 'Draft', CurrencyIsoCode = 'INR');
        insert ord;
        List<Invoice__c> invs = new List<Invoice__c>();
        for (Date d : invByDate.keySet()) {
            invs.add(new Invoice__c(Order__c = ord.Id, Inv_Date__c = d, CurrencyIsoCode = 'INR'));
        }
        insert invs;
        List<Invoice_Line_Item__c> ilis = new List<Invoice_Line_Item__c>();
        for (Invoice__c inv : [SELECT Id, Inv_Date__c FROM Invoice__c WHERE Order__c = :ord.Id]) {
            ilis.add(new Invoice_Line_Item__c(Invoice__c = inv.Id,
                Amount__c = invByDate.get(inv.Inv_Date__c), CurrencyIsoCode = 'INR'));
        }
        insert ilis;
    }

    @IsTest
    static void testPerformance() {
        Test.startTest();
        EmployeePerformanceController.PerfResponse res =
            EmployeePerformanceController.getPerformance('2026', '2025', null, 25, 1);
        Test.stopTest();

        System.assertEquals(12, res.monthLabels.size());
        System.assertEquals('Jan-26', res.monthLabels[0]);
        System.assertEquals(1, res.totalEmployees, 'One employee');
        System.assertEquals(1080000.00, res.totalBudget, 'Budget 600000+480000');
        System.assertEquals(230000.00, res.totalActuals, 'Actuals 150000+80000');

        EmployeePerformanceController.PerfRow row = res.rows[0];
        System.assertEquals('West', row.region);
        System.assertEquals('MUM ZONE', row.branch);
        System.assertEquals(90000.00, row.budgetAvg, 'Budget ÷ 12');
        System.assertEquals(10000.00, row.base05Avg, '05 baseline 120000/12');
        System.assertEquals(5000.00, row.base08Avg, '08 baseline 60000/12');
        System.assertEquals(100000.00, row.months05[0], '05 Jan');
        System.assertEquals(50000.00, row.months05[2], '05 Mar');
        System.assertEquals(80000.00, row.months08[1], '08 Feb');
        System.assertEquals(150000.00, row.total05, '05 total');
        System.assertEquals(80000.00, row.total08, '08 total');
        System.assertEquals(230000.00, row.total0508, '05+08 total');
        System.assertEquals(19166.67, row.avgSalesPM, 'Avg sales / month');
        System.assertEquals(21.30, row.achievedPct, 'Achieved %');
    }

    @IsTest
    static void testDynamicDefaults() {
        Test.startTest();
        EmployeePerformanceController.PerfResponse def =
            EmployeePerformanceController.getPerformance(null, null, null, 25, 1);
        Test.stopTest();

        System.assertEquals(String.valueOf(Date.today().year()), def.selectedReportYear, 'Report year = current year');
        System.assertEquals(String.valueOf(Date.today().year() - 1), def.selectedBaselineYear, 'Baseline = last year');
        System.assert(!def.years.isEmpty(), 'Year options');
    }
}