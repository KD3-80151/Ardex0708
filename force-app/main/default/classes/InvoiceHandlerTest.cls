@isTest
public class InvoiceHandlerTest {

    @isTest
    static void testUpdateAchievedAmount() {

        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];

        User manager = new User(
            FirstName = 'Manager',
            LastName = 'User',
            Email = 'manager@test.com',
            Username = 'manager' + System.currentTimeMillis() + '@test.com',
            Alias = 'mgr',
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = p.Id,
            LanguageLocaleKey = 'en_US'
        );
        insert manager;

        User salesUser = new User(
            FirstName = 'Sales',
            LastName = 'User',
            Email = 'sales@test.com',
            Username = 'sales' + System.currentTimeMillis() + '@test.com',
            Alias = 'sales',
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = p.Id,
            LanguageLocaleKey = 'en_US',
            ManagerId = manager.Id
        );
        insert salesUser;
        Project__c project = new Project__c(
           Name= 'Proj'
        );
        insert project; 
        Opportunity opp = new Opportunity(
            Name = 'Test Opp',
            StageName = 'Prospecting',
            CloseDate = Date.today(),
            Division_Code__c = '02',
            OwnerId = salesUser.Id,
            Project__c='project'
        );
        insert opp;

        Order orderRec = new Order(
            Name = 'Test Order',
            OpportunityId = opp.Id
        );
        insert orderRec;

        Fiscal_Year__c fy = new Fiscal_Year__c(
            Name = 'FY Test',
            Start_Date__c = Date.today().addDays(-10),
            End_Date__c = Date.today().addDays(10)
        );
        insert fy;

        String monthName = Datetime.now().format('MMMM');

        Monthly_Target__c mt = new Monthly_Target__c(
            User__c = salesUser.Id,
            Fiscal_Year__c = fy.Id,
            Division_Code__c = 'DIV1',
            Month__c = monthName,
            Target_Amount__c = 10000,
            Achieved_Amount__c = 0
        );
        insert mt;

        Monthly_Target__c mtManager = new Monthly_Target__c(
            User__c = manager.Id,
            Fiscal_Year__c = fy.Id,
            Division_Code__c = 'DIV1',
            Month__c = monthName,
            Target_Amount__c = 20000,
            Achieved_Amount__c = 0
        );
        insert mtManager;

        Invoice__c inv = new Invoice__c(
            Order__c = orderRec.Id,
            Amount__c = 5000
        );
        insert inv;

        Map<Id, Invoice__c> invMap = new Map<Id, Invoice__c>{
            inv.Id => inv
        };

        Test.startTest();
        InvoiceHandler.updateAchievedAmount(invMap);
        Test.stopTest();

        Monthly_Target__c updatedMT = [
            SELECT Achieved_Amount__c 
            FROM Monthly_Target__c 
            WHERE Id = :mt.Id
        ];
        System.assert(updatedMT.Achieved_Amount__c > 0, 'Achieved amount should be updated');

        List<Achievement__c> achList = [
            SELECT Id FROM Achievement__c WHERE Invoice__c = :inv.Id
        ];
        System.assert(!achList.isEmpty(), 'Achievement should be created');
    }
}