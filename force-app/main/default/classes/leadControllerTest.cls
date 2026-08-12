@isTest
private class leadControllerTest {

    @testSetup
    static void setupData() {

        Lead l = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test Company',
            Email = 'test@test.com',
            Phone = '9999999999',
            Street = 'MG Road',
            City = 'Bangalore',
            State = 'Karnataka',
            PostalCode = '560001',
            Country = 'India'
        );
        insert l;
    }

    @isTest
    static void testQueryLead() {

        Lead l = [SELECT Id FROM Lead LIMIT 1];

        Test.startTest();
        List<Lead> result = leadController.queryLead(l.Id);
        Test.stopTest();

    }

    @isTest
    static void testGetLeadDetails() {

        Lead l = [SELECT Id FROM Lead LIMIT 1];

        Test.startTest();
        Lead result = leadController.getLeadDetails(l.Id);
        Test.stopTest();

        }

    @isTest
    static void testGetLeadDetails_Null() {

        Test.startTest();
        try {
            leadController.getLeadDetails(null);
            System.assert(false, 'Exception expected');
        } catch (Exception e) {
           
        }
        Test.stopTest();
    }

    @isTest
    static void testCreateVisitForJourney() {

        Lead l = [SELECT Id FROM Lead LIMIT 1];

        List<String> leadIds = new List<String>{ l.Id };

        Test.startTest();
        leadController.createVisitForJourney(leadIds);
        Test.stopTest();

        List<Visit__c> visits = [SELECT Id FROM Visit__c WHERE Lead__c = :l.Id];
        List<Task> tasks = [SELECT Id FROM Task WHERE WhoId = :l.Id];

      
    }
}