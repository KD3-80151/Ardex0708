@isTest
private class RoundRobinAssignmentServiceTest {

    @testSetup
    static void setupData() {
        Assignment_Group__c groups = new Assignment_Group__c(Name = 'FTC Assignment');
        insert groups;

        List<Assignment_Group_Member__c> members = new List<Assignment_Group_Member__c>{
            new Assignment_Group_Member__c(Assignment_Group__c = groups.Id, Assignment_Id__c = 1, Group_Member__c = UserInfo.getUserId(), Active__c = true),
            new Assignment_Group_Member__c(Assignment_Group__c = groups.Id, Assignment_Id__c = 2, Group_Member__c = UserInfo.getUserId(), Active__c = true),
            new Assignment_Group_Member__c(Assignment_Group__c = groups.Id, Assignment_Id__c = 3, Group_Member__c = UserInfo.getUserId(), Active__c = true)
        };
        insert members;

        Lead testLead = new Lead(
        LastName = 'Test Lead',
        FirstName = 'Teat',    
        Company = 'Test Company',
        Status = 'Open - Not Contacted',
        Street = '123 Test Street',
        city ='Mumbai', country ='India', countryCode='IN',postalCode='560016',state='Maharashtra',stateCode='MH'
    );
    insert testLead;

    }

    @isTest
    static void testGetNextAssignee_FirstRun() {
        Lead ld = [SELECT Id FROM Lead LIMIT 1];
        Test.startTest();
        RoundRobinAssignmentService.getNextAssignee(new List<Id>{ld.Id});
        Test.stopTest();
    }

    @isTest
    static void testGetNextAssignee_RoundRobin() {
        Assignment_Group__c groups = [SELECT Id FROM Assignment_Group__c WHERE Name = 'FTC Assignment' LIMIT 1];
        groups.Last_Allocated_RRID__c = 1;
        update groups;

        Lead ld = [SELECT Id FROM Lead LIMIT 1];
        Test.startTest();
        RoundRobinAssignmentService.getNextAssignee(new List<Id>{ld.Id});
        Test.stopTest();
    }

    @isTest
    static void testGetNextAssignee_Rollover() {
        Assignment_Group__c groups = [SELECT Id FROM Assignment_Group__c WHERE Name = 'FTC Assignment' LIMIT 1];
        groups.Last_Allocated_RRID__c = 3;
        update groups;

        Lead ld = [SELECT Id FROM Lead LIMIT 1];
        Test.startTest();
        RoundRobinAssignmentService.getNextAssignee(new List<Id>{ld.Id});
        Test.stopTest();
    }

    @isTest
    static void testGetNextAssignee_NoMembers() {
        delete [SELECT Id FROM Assignment_Group_Member__c];

        Lead ld = [SELECT Id FROM Lead LIMIT 1];
        Test.startTest();
        RoundRobinAssignmentService.getNextAssignee(new List<Id>{ld.Id});
        Test.stopTest();
    }
}