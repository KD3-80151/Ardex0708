@isTest
private class FollowUpControllerTest {

    @testSetup
    static void setupTestData() {
        Lead lead = new Lead(
            FirstName = 'Test', 
            LastName = 'Lead', 
            Company = 'Test Co', 
            Status = 'Open - Not Contacted',
            PostalCode = '500001'
        );
        insert lead;
         Project__c proj = new Project__c(
            Name = 'Flow Project',
            Project_Purpose__c='New',
            Project_Location__PostalCode__s = '560001',
            Project_Location__City__s = 'Bangalore',
            Project_Location__StateCode__s = 'KA',
            Project_Location__CountryCode__s = 'IN',
            Project_Location__Street__s = 'MG Road'
        );
        insert proj;

        Opportunity opp = new Opportunity(
            Name = 'Test Opp',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(10),
            Project__c = proj.Id
        );
        insert opp;
    }

    @isTest
    static void testCreateFollowUpTask_Success() {
        Lead lead = [SELECT Id FROM Lead LIMIT 1];
        Test.startTest();
        FollowUpController.createFollowUpTask(lead.Id, Date.today().addDays(3), 'Follow Up', 'Test comment');
        Test.stopTest();
    }

    @isTest
    static void testCreateFollowUpTask_MissingFields() {
        Lead lead = [SELECT Id FROM Lead LIMIT 1];
        FollowUpController.createFollowUpTask(null, Date.today(), 'Label', 'c');
        FollowUpController.createFollowUpTask(lead.Id, null, 'Label', 'c');
        FollowUpController.createFollowUpTask(lead.Id, Date.today(), '', 'c');
    }

    @isTest
    static void testCreateFollowUpTaskOnOppAndQuote_Success() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        Test.startTest();
        FollowUpController.createFollowUpTaskOnOppAndQuote(opp.Id, Date.today().addDays(5), 'Opp Follow Up', 'comment');
        Test.stopTest();
    }

    @isTest
    static void testCreateFollowUpTaskOnOppAndQuote_MissingFields() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        FollowUpController.createFollowUpTaskOnOppAndQuote(null, Date.today(), 'Label', 'c');
        FollowUpController.createFollowUpTaskOnOppAndQuote(opp.Id, null, 'Label', 'c');
        FollowUpController.createFollowUpTaskOnOppAndQuote(opp.Id, Date.today(), '', 'c');
    }

    @isTest
    static void testCreateFollowUpTask_NullComment() {
        Lead lead = [SELECT Id FROM Lead LIMIT 1];
        Test.startTest();
        FollowUpController.createFollowUpTask(lead.Id, Date.today(), 'Label', null);
        Test.stopTest();
    }
}