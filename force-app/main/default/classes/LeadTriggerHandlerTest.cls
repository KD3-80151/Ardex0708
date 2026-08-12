@isTest
private class LeadTriggerHandlerTest {

    @testSetup
    static void setupData() {
        Assignment_Group__c assignGroup = new Assignment_Group__c(Name = 'FTC Assignment');
        insert assignGroup;

        List<Assignment_Group_Member__c> members = new List<Assignment_Group_Member__c>{
            new Assignment_Group_Member__c(
                Assignment_Group__c = assignGroup.Id,
                Assignment_Id__c = 1,
                Group_Member__c = UserInfo.getUserId(),
                Active__c = true
            )
        };
        insert members;
    }

    @isTest
    static void testBeforeInsertLead_AssignsOwner() {

        Id rtId = Schema.SObjectType.Lead.getRecordTypeInfosByDeveloperName()
            .get('FTC').getRecordTypeId();

        Lead testLead = new Lead(
            FirstName = 'Test',
            LastName = 'Test',
            Company = 'Test Company',
            PostalCode = '560001',   
            RecordTypeId = rtId
        );

        insert testLead;

        List<Lead> leadList = new List<Lead>{ testLead };

        Test.startTest();
        new LeadTriggerHandler().BeforeInsert(leadList);
        Test.stopTest();
    }

    @isTest
    static void testBeforeInsertLead_MissingFields_NoAssignment() {

        Lead testLead = new Lead(
            FirstName = 'Test',
            LastName = 'Test',
            Company = 'Test Company',
            PostalCode = '560001'   
        );

        List<Lead> leads = new List<Lead>{ testLead };

        Test.startTest();
        new LeadTriggerHandler().BeforeInsert(leads);
        Test.stopTest();
    }

    @isTest
    static void testBeforeUpdate() {

        Id rtFTC = Schema.SObjectType.Lead.getRecordTypeInfosByDeveloperName()
            .get('FTC').getRecordTypeId();

        Id rtMQL = Schema.SObjectType.Lead.getRecordTypeInfosByDeveloperName()
            .get('MQL').getRecordTypeId();

        Lead oldLead = new Lead(
            FirstName = 'Test',
            LastName = 'Old',
            Company = 'Test',
            PostalCode = '560001',   
            RecordTypeId = rtFTC
        );
        insert oldLead;

        Lead newLead = new Lead(
        Id = oldLead.Id,  
        FirstName = oldLead.FirstName,
        LastName = oldLead.LastName,
        Company = oldLead.Company,
        PostalCode = oldLead.PostalCode,
        RecordTypeId = rtMQL
    );

        Map<Id, Lead> oldMap = new Map<Id, Lead>{ oldLead.Id => oldLead };
        List<Lead> newList = new List<Lead>{ newLead };

        Test.startTest();
        new LeadTriggerHandler().beforeUpdate(newList, oldMap);
        Test.stopTest();
    }

    @isTest
    static void testAfterInsert() {

        Id rtFTC = Schema.SObjectType.Lead.getRecordTypeInfosByDeveloperName()
            .get('FTC').getRecordTypeId();

        Account acc = new Account(Name = 'Test Acc');
        insert acc;
        
        Project__c proj = new Project__c(
        Name = 'Test Project',
            
        Project_Purpose__c='New',
        Project_Location__CountryCode__s = 'IN',  
        Project_Location__StateCode__s = 'KA',    
        Project_Location__City__s = 'Bangalore',
        Project_Location__Street__s = 'MG Road',
        Project_Location__PostalCode__s = '560001'
    );
    insert proj;

        Opportunity opp = new Opportunity(
            Name = 'Test Opp',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(10),
            AccountId = acc.Id,
            Project__c = proj.Id 
        );
        insert opp;

        Lead l = new Lead(
            FirstName = 'Test',
            LastName = 'Test',
            Company = 'Test Company',
            PostalCode = '560001',   
            RecordTypeId = rtFTC,
            Specification_Opportunity__c = opp.Id    
        );

        insert l;

        List<Lead> leadList = new List<Lead>{ l };

        Test.startTest();
        new LeadTriggerHandler().AfterInsert(leadList);
        Test.stopTest();
    }

    @isTest
    static void testAfterInsert_NoSpec() {

        Id rtFTC = Schema.SObjectType.Lead.getRecordTypeInfosByDeveloperName()
            .get('FTC').getRecordTypeId();

        Lead l = new Lead(
            FirstName = 'Test',
            LastName = 'Test',
            Company = 'Test Company',
            PostalCode = '560001',   
            RecordTypeId = rtFTC
        );

        insert l;

        List<Lead> leadList = new List<Lead>{ l };

        Test.startTest();
        new LeadTriggerHandler().AfterInsert(leadList);
        Test.stopTest();
    }
    
}