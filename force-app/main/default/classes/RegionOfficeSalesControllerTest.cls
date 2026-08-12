/**
 * Tests for RegionOfficeSalesController.
 * Two accounts (2 offices in region West) with invoices in the target month.
 */
@IsTest
private class RegionOfficeSalesControllerTest {

    @TestSetup
    static void setup() {
        Fiscal_Year__c fy = new Fiscal_Year__c(Name = 'FY RO 25-26',
            Start_Date__c = Date.newInstance(2026, 2, 1), End_Date__c = Date.newInstance(2026, 3, 31));
        insert fy;

        Date d = Date.newInstance(2026, 2, 15);
        buildOffice('991001', 'Infrastructure and Industrial', '02', 'West', 'MUMBAI TEST', 300000, d);
        buildOffice('991002', 'Retail and Institutional', '05', 'West', 'PUNE TEST', 100000, d);
    }

    private static void buildOffice(String pincode, String bu, String div, String region,
                                    String zone, Decimal netSales, Date d) {
        Id me = UserInfo.getUserId();
        insert new Territory_Pincode_Mapping__c(Pincode__c = pincode, Business_Unit__c = bu,
            Region__c = region, Territory_Zone_Name__c = zone, Assigned_To__c = me);

        Account acc = new Account(Name = 'RO ' + zone, BillingPostalCode = pincode,
            Business_Unit__c = bu, Division_Code__c = div, CurrencyIsoCode = 'INR');
        insert acc;

        Project__c proj = new Project__c(Account__c = acc.Id, Project_Purpose__c = 'New',
            Project_Location__Street__s = '1 St', Project_Location__City__s = 'LA',
            Project_Location__PostalCode__s = '90001', Project_Location__StateCode__s = 'CA',
            Project_Location__CountryCode__s = 'US');
        insert proj;

        Opportunity opp = new Opportunity(Name = 'RO Opp ' + div, AccountId = acc.Id, OwnerId = me,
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
    static void testPivot() {
        Id fyId = [SELECT Id FROM Fiscal_Year__c LIMIT 1].Id;

        Test.startTest();
        RegionOfficeSalesController.RegionSalesResponse res =
            RegionOfficeSalesController.getRegionSales(fyId, 'February');
        Test.stopTest();

        System.assert(res.divisionCodes.contains('02'), 'Div 02 present');
        System.assert(res.divisionCodes.contains('05'), 'Div 05 present');
        System.assertEquals(400000.00, res.grandNetSales, 'Grand net sales');
        System.assertEquals(1, res.regionCount, 'One region (West)');
        System.assertEquals(2, res.officeCount, 'Two offices');

        Boolean sawMumbai = false, sawSubtotal = false, sawGrand = false;
        for (RegionOfficeSalesController.SalesRow row : res.rows) {
            if (row.rowType == 'office' && row.salesOffice == 'MUMBAI TEST') {
                sawMumbai = true;
                System.assertEquals('West', row.region);
                System.assertEquals(300000.00, row.cells.get('02').netSales, 'Mumbai div 02 net sales');
                System.assertEquals(300000.00, row.totalNetSales, 'Mumbai row total');
            }
            if (row.rowType == 'subtotal') {
                sawSubtotal = true;
                System.assertEquals('West Total', row.region);
                System.assertEquals(400000.00, row.totalNetSales, 'Region subtotal net sales');
            }
            if (row.rowType == 'grand') {
                sawGrand = true;
                System.assertEquals(400000.00, row.totalNetSales, 'Grand total net sales');
            }
        }
        System.assert(sawMumbai, 'Mumbai office row present');
        System.assert(sawSubtotal, 'Region subtotal row present');
        System.assert(sawGrand, 'Grand total row present');
    }

    @IsTest
    static void testDefaultsAndEmpty() {
        Id fyId = [SELECT Id FROM Fiscal_Year__c LIMIT 1].Id;
        Test.startTest();
        RegionOfficeSalesController.RegionSalesResponse def =
            RegionOfficeSalesController.getRegionSales(null, null);
        RegionOfficeSalesController.RegionSalesResponse empty =
            RegionOfficeSalesController.getRegionSales(fyId, 'August');
        Test.stopTest();

        System.assert(!def.fiscalYears.isEmpty(), 'Fiscal year options returned');
        System.assertEquals(12, def.months.size(), 'Twelve months');
        System.assertEquals(0, empty.grandNetSales, 'No sales in August');
    }
}