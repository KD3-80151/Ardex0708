/**
 * Tests for InvoiceDebtorsController.
 * Builds one customer + territory + team member + Opportunity/Order and three
 * open invoices whose due dates land in different month buckets.
 */
@IsTest
private class InvoiceDebtorsControllerTest {

    @TestSetup
    static void setup() {
        Id me = UserInfo.getUserId();

        Account acc = new Account(Name = 'Debtor Test Co', SAP_Customer_Code__c = 'DBT-001',
                                  BillingPostalCode = '999001', Business_Unit__c = 'Infrastructure and Industrial',
                                  Division_Code__c = '02', Credit_Days__c = 30, CurrencyIsoCode = 'INR');
        insert acc;

        insert new Territory_Pincode_Mapping__c(Pincode__c = '999001',
            Business_Unit__c = 'Infrastructure and Industrial', Territory_Code__c = 'IN99',
            Territory_Zone_Name__c = 'MUMBAI TEST', Region__c = 'West', Branch__c = 'Mumbai',
            Assigned_To__c = me);

        // Branch + Territory Code now come from the Account Team Member.
        insert new AccountTeamMember(AccountId = acc.Id, UserId = me, TeamMemberRole = 'Sales I and I',
            Branch__c = 'BR-TEST', Territory_Code__c = 'TC-TEST');

        Project__c proj = new Project__c(Account__c = acc.Id, Project_Purpose__c = 'New',
            Project_Location__Street__s = '1 St', Project_Location__City__s = 'LA',
            Project_Location__PostalCode__s = '90001', Project_Location__StateCode__s = 'CA',
            Project_Location__CountryCode__s = 'US');
        insert proj;

        Opportunity opp = new Opportunity(Name = 'DBT Opp', AccountId = acc.Id, OwnerId = me,
            StageName = 'Prospecting', CloseDate = Date.today(), Project__c = proj.Id,
            Division_Code__c = '02', CurrencyIsoCode = 'INR');
        insert opp;

        Order ord = new Order(AccountId = acc.Id, OpportunityId = opp.Id, EffectiveDate = Date.today(),
            Status = 'Draft', CurrencyIsoCode = 'INR');
        insert ord;

        // Amount shown = Pending_Amount__c. Due date = Inv_Date + Account.Credit_Days (30).
        // Relative dates so the test is stable over time:
        //   A -> invoiced today       -> due in 30 days -> NOT overdue
        //   B -> invoiced 60 days ago -> due 30 days ago -> overdue
        //   C -> invoiced last May    -> due last year   -> "December and prior", overdue
        Date today = Date.today();
        insert new List<Invoice__c>{
            inv(ord.Id, today, 10000, 'DOC-A'),
            inv(ord.Id, today.addDays(-60), 5000, 'DOC-B'),
            inv(ord.Id, Date.newInstance(today.year() - 1, 5, 1), 3000, 'DOC-C')
        };
    }

    private static Invoice__c inv(Id orderId, Date invDate, Decimal amt, String docNo) {
        return new Invoice__c(Order__c = orderId, Inv_Date__c = invDate,
            Amount__c = amt, Pending_Amount__c = amt, SAP_Invoice_Number__c = docNo, CurrencyIsoCode = 'INR');
    }

    @IsTest
    static void testDebtors() {
        Test.startTest();
        InvoiceDebtorsController.DebtorsResponse res =
            InvoiceDebtorsController.getDebtors(null, null, null, null, 25, 1);
        Test.stopTest();

        System.assertEquals(3, res.totalInvoices, 'Three open invoices');
        System.assertEquals(18000.00, res.totalAmount, 'Total outstanding');
        // B (Jan 2026) + C (Jun 2025) are past due as of today; A (Jul 2026) is not.
        System.assertEquals(8000.00, res.overdueAmount, 'Overdue = 5000 + 3000');
        System.assert(res.bucketLabels.contains('December and prior'), 'Prior bucket present');
        System.assert(res.bucketLabels.contains('January'), 'January bucket present');

        // Attribution columns come through on every row.
        InvoiceDebtorsController.DebtorRow firstRow = res.rows[0];
        System.assertEquals('DBT-001', firstRow.cCode);
        System.assertEquals('Debtor Test Co', firstRow.customerName);
        System.assertEquals('02', firstRow.division);
        System.assertEquals('BR-TEST', firstRow.salesOffice, 'Branch from Account Team Member');
        System.assertEquals('TC-TEST', firstRow.sgCode, 'SG Code = Territory Code from ATM');
        System.assertEquals('MUMBAI TEST', firstRow.soName);
        System.assertEquals('West', firstRow.region);
        System.assertNotEquals(null, firstRow.salesPerson, 'Salesperson from account team');

        // Bucket placement by due date.
        for (InvoiceDebtorsController.DebtorRow r : res.rows) {
            if (r.documentNumber == 'DOC-B') {
                System.assert(r.osDueDays > 0, 'DOC-B is overdue');
            }
            if (r.documentNumber == 'DOC-C') {
                System.assertEquals(3000.00, r.buckets.get('December and prior'), 'Old invoice bucketed');
            }
        }
    }

    @IsTest
    static void testFilters() {
        Test.startTest();
        InvoiceDebtorsController.DebtorsResponse byCode =
            InvoiceDebtorsController.getDebtors('DBT', null, null, null, 25, 1);
        InvoiceDebtorsController.DebtorsResponse byName =
            InvoiceDebtorsController.getDebtors(null, 'Debtor Test', null, null, 25, 1);
        InvoiceDebtorsController.DebtorsResponse none =
            InvoiceDebtorsController.getDebtors('ZZZ', null, null, null, 500, 9);
        Test.stopTest();

        System.assertEquals(3, byCode.totalInvoices, 'Matched by code');
        System.assertEquals(3, byName.totalInvoices, 'Matched by name');
        System.assertEquals(0, none.totalInvoices, 'No match');
        System.assertEquals(200, none.pageSize, 'Page size capped');
    }

    @IsTest
    static void testRegionBranchFilter() {
        Test.startTest();
        // Branch = 'Mumbai' (TPM for pincode 999001) matches our one account.
        InvoiceDebtorsController.DebtorsResponse byBranch =
            InvoiceDebtorsController.getDebtors(null, null, null, 'Mumbai', 25, 1);
        // Region 'West' (TPM for pincode 999001) matches.
        InvoiceDebtorsController.DebtorsResponse byRegion =
            InvoiceDebtorsController.getDebtors(null, null, 'West', null, 25, 1);
        // A region with no matching account -> empty.
        InvoiceDebtorsController.DebtorsResponse noneRegion =
            InvoiceDebtorsController.getDebtors(null, null, 'North', null, 25, 1);
        InvoiceDebtorsController.FilterOptions opts =
            InvoiceDebtorsController.getFilterOptions();
        Test.stopTest();

        System.assertEquals(3, byBranch.totalInvoices, 'Branch filter matched account');
        System.assertEquals(3, byRegion.totalInvoices, 'Region filter matched account');
        System.assertEquals(0, noneRegion.totalInvoices, 'Non-matching region -> empty');
        System.assert(opts.regions.contains('West'), 'Region option present');
        System.assert(opts.branches.contains('Mumbai'), 'Branch option present');
    }
}