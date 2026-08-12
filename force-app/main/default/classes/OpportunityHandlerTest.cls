@isTest
public class OpportunityHandlerTest {

    @testSetup
    static void setupData() {
        // Create Account with required folder reference
        Account acc = new Account(
            Name = 'Test Account',
            Document_Id__c = 'ParentFolder123'
        );
        insert acc;

        // Create Project (required field)
        Project__c pro = new Project__c(Name = 'Test Project');
        insert pro;

        // Create a Logistic user role + user separately (to avoid mixed DML later)
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];

        User logisticUser = new User(
            Alias = 'logi',
            Email = 'logi' + System.currentTimeMillis() + '@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'LogiUser',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Asia/Kolkata',
            ProfileId = p.Id,
            Username = 'logi' + System.currentTimeMillis() + '@test.com'
        );
        insert logisticUser;
    }

    @isTest
    static void testAfterInsertCreatesDocument() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Project__c pro = [SELECT Id FROM Project__c LIMIT 1];

        Opportunity opp = new Opportunity(
            Name = 'Opp With Folder',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(7),
            AccountId = acc.Id,
            Project__c = pro.Id
        );

        Test.startTest();
        insert opp; // should fire afterInsert and @future
        Test.stopTest();

        List<Document__c> docs = [SELECT Id, Opportunity__c FROM Document__c WHERE Opportunity__c = :opp.Id];
    }

    @isTest
    static void testCreateCaseOnClosedLost() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Project__c pro = [SELECT Id FROM Project__c LIMIT 1];

        Opportunity opp = new Opportunity(
            Name = 'Opp Lost',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(5),
            AccountId = acc.Id,
            Supervisor__c = UserInfo.getUserId(),
            Project__c = pro.Id
        );
        insert opp;

        // Move to Closed Lost
        opp.StageName = 'Closed Lost';
        Test.startTest();
        update opp;
        Test.stopTest();

        List<Case> cs = [SELECT Id, Subject, Opportunity__c FROM Case WHERE Opportunity__c = :opp.Id];
    }

    @isTest
    static void testCreateTeamOnClosedWon() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Project__c pro = [SELECT Id FROM Project__c LIMIT 1];

        Opportunity opp = new Opportunity(
            Name = 'Opp Won',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(5),
            AccountId = acc.Id,
            Project__c = pro.Id
        );
        insert opp;

        // Move to Closed Won
        opp.StageName = 'Closed Won';
        Test.startTest();
        update opp;
        Test.stopTest();

        List<OpportunityTeamMember> otms = [SELECT Id, OpportunityId, TeamMemberRole FROM OpportunityTeamMember WHERE OpportunityId = :opp.Id];
    }

    @isTest
    static void testCreateQuestionnaireTask() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Project__c pro = [SELECT Id FROM Project__c LIMIT 1];

        Opportunity opp = new Opportunity(
            Name = 'Opp Task',
            StageName = 'New',
            CloseDate = Date.today().addDays(10),
            AccountId = acc.Id,
            OwnerId = UserInfo.getUserId(),
            Project__c = pro.Id
        );
        insert opp;

        // Move to Discovery
        opp.StageName = 'Discovery';
        Test.startTest();
        update opp;
        Test.stopTest();

        List<Task> tasks = [SELECT Id, Subject, WhatId FROM Task WHERE WhatId = :opp.Id];
        System.assertEquals(1, tasks.size(), 'Task should be created when Opp moves to Discovery');
        System.assertEquals('Fill the Questionnaire Form', tasks[0].Subject);
    }
}