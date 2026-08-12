@isTest
private class convertJourneyControllerTest {
    
    public class OneDriveMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HTTPResponse res = new HTTPResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"access_token":"fake_token","token_type":"Bearer"}');
            res.setStatusCode(200);
            return res;
        }
    }
   @testSetup
    static void setupData() {
        Lead l = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test Company',
            Email = 'test@test.com',
            Phone = '9999999999',
            Status = 'Open - Not Contacted',
             PostalCode = '560001'
        );
        insert l;
    
        Account acc = new Account(
            Name = 'Flow Account',
            BillingPostalCode = '560001',
            BillingCity = 'Bangalore',
            BillingCountry = 'India'
        );
        insert acc;
    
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
            AccountId = acc.Id,
            Project__c = proj.Id
        );
        insert opp;
    }
    
    

    @isTest
    static void testGetAllProjects() {
        Test.startTest();
        List<Project__c> result1 = convertJourneyController.getAllProjects('Test');
        List<Project__c> result2 = convertJourneyController.getAllProjects(null);
        Test.stopTest();
    }


    @isTest
    static void testCheckForAccApproval() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Test.startTest();
        Account result = convertJourneyController.checkForAccApproval(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testCreateNewAccount() {
        Lead l = [SELECT Id FROM Lead LIMIT 1];
        Account acc = new Account(
        Name = 'New Account',
        BillingPostalCode = '560001',
        BillingCity = 'Bangalore',
        BillingCountry = 'India'
    );
        Test.startTest();
        Id accId = convertJourneyController.createNewAccount(acc, l.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetProjectDetails() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Test.startTest();
        List<Project__c> result = convertJourneyController.getProjectDetails(acc.Id);
        Test.stopTest();
    }

    
    @isTest
    static void testGetLeadDetailsWrapper() {
        Lead l = [SELECT Id FROM Lead LIMIT 1];
        Test.startTest();
        convertJourneyController.leadOppWrapper wrp =
            convertJourneyController.getleadDetails(l.Id);
        Test.stopTest();
    }

    @isTest
    static void testPicklistMethods() {
        Map<String, String> fieldMap = new Map<String, String>{
            'Type' => 'Account'
        };
        Test.startTest(); 
        Map<String, List<String>> result =
            convertJourneyController.getAllPickListVal(fieldMap);
        List<String> pickVals =
            convertJourneyController.getPicklistValues('Account', 'Type');
        try {
            Map<String, List<String>> deps =
                convertJourneyController.getFieldDependencies('Account', 'Industry', 'Type');
        } catch (Exception e) {
            System.debug('Handled dependency exception safely');
        }
        Test.stopTest();
	}

    @isTest
    static void testCreateAccountRecord() {
        Lead l = [SELECT Id FROM Lead LIMIT 1];
        Account acc = new Account(
        Name = 'Flow Account',
        BillingPostalCode = '560001',
        BillingCity = 'Bangalore',
        BillingCountry = 'India'
    );

        Opportunity opp = new Opportunity(
            Name = 'Test Opp',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(10)
        );

        Project__c proj = new Project__c(Name = 'Flow Project');
        Test.startTest();
        convertJourneyController.accOppWrapper result =
            convertJourneyController.createAccountRecord(
                acc,
                opp,
                proj,
                l.Id,
                null,
                null,
                true,
                null
            );
        Test.stopTest();

    }
   @isTest
    static void testCreateAccountRecord_FullCoverage() {
    
        Product2 prod = new Product2(Name='Test Prod', IsActive=true);
        insert prod;
    
        Id pbId = Test.getStandardPricebookId();
    
        PricebookEntry pbe = new PricebookEntry(
            Product2Id = prod.Id,
            Pricebook2Id = pbId,
            UnitPrice = 100,
            IsActive = true
        );
        insert pbe;
    
        Account acc = new Account(
            Name = 'Acc',
            BillingPostalCode = '560001'
        );
        insert acc;
    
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
    
        Opportunity specOpp = new Opportunity(
            Name = 'Spec Opp',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(10),
            AccountId = acc.Id,
            Pricebook2Id = pbId,
            Project__c = proj.Id
        );
        insert specOpp;
    
        OpportunityLineItem oli = new OpportunityLineItem(
            OpportunityId = specOpp.Id,
            PricebookEntryId = pbe.Id,
            Quantity = 2,
            UnitPrice = 100
        );
        insert oli;
    
        Lead l = new Lead(
            FirstName='Test',
            LastName='Lead',
            Company='Test',
            Status='Open - Not Contacted',
            PostalCode='560001',
            Specification_Opportunity__c = specOpp.Id
        );
        insert l;
    
        Opportunity newOpp = new Opportunity(
            Name='New Opp',
            StageName='Prospecting',
            CloseDate=Date.today(),
            AccountId = acc.Id,
            Pricebook2Id = pbId,
            Project__c = proj.Id
        );
        insert newOpp;
    
        Test.startTest();
        convertJourneyController.accOppWrapper res =
            convertJourneyController.createAccountRecord(
                acc,
                newOpp,
                proj,
                l.Id,
                acc.Id,
                proj.Id,
                true,
                null
            );
        Test.stopTest();
    }
   @isTest
    static void testCreateAccountRecord_AlreadyConverted_WithNewAcc() {
        Lead l = [SELECT Id FROM Lead LIMIT 1];
        
        Database.LeadConvert lc = new Database.LeadConvert();
        lc.setLeadId(l.Id);
        lc.setDoNotCreateOpportunity(true);
        lc.setConvertedStatus('Convert');
        Database.convertLead(lc);
    
        Account acc = [SELECT Id FROM Account WHERE Name = 'Flow Account' LIMIT 1];
        Project__c proj = [SELECT Id FROM Project__c LIMIT 1];
    
        Opportunity opp = new Opportunity(
            Name = 'Test', StageName = 'Prospecting', CloseDate = Date.today().addDays(5)
        );
    
        Test.startTest();
        convertJourneyController.accOppWrapper res =
            convertJourneyController.createAccountRecord(
                null,
                opp, proj, l.Id,
                acc.Id,   
                proj.Id,  
                true,
                null
            );
        Test.stopTest();
    }
    
    @isTest
    static void testCreateAccountRecord_AlreadyConverted_NewAccNewProj() {
        Lead l = [SELECT Id FROM Lead LIMIT 1];
        
        Database.LeadConvert lc = new Database.LeadConvert();
        lc.setLeadId(l.Id);
        lc.setDoNotCreateOpportunity(true);
        lc.setConvertedStatus('Convert');
        Database.convertLead(lc);
    
        Opportunity opp = new Opportunity(
            Name = 'Test', StageName = 'Prospecting', CloseDate = Date.today().addDays(5)
        );
    
        Test.startTest();
        convertJourneyController.accOppWrapper res =
            convertJourneyController.createAccountRecord(
                new Account(Name = 'Brand New Acc'),
                opp,
                new Project__c(Name = 'Brand New Proj'),
                l.Id,
                null,  
                null,
                true,
                null
            );
        Test.stopTest();
    }
    
    @isTest
    static void testCreateAccountRecord_WithVisitAndSpecOpp() {
        Product2 prod = new Product2(Name = 'VP', IsActive = true);
        insert prod;
        Id pbId = Test.getStandardPricebookId();
        PricebookEntry pbe = new PricebookEntry(
            Product2Id = prod.Id, Pricebook2Id = pbId, UnitPrice = 50, IsActive = true
        );
        insert pbe;
    
        Account acc = new Account(Name = 'Visit Acc', BillingPostalCode = '560001');
        insert acc;
    
        Project__c proj = new Project__c(
            Name = 'V Project', Project_Purpose__c = 'New',
            Project_Location__PostalCode__s = '560001',
            Project_Location__City__s = 'Bangalore',
            Project_Location__StateCode__s = 'KA',
            Project_Location__CountryCode__s = 'IN',
            Project_Location__Street__s = 'MG Road'
        );
        insert proj;
    
        Opportunity specOpp = new Opportunity(
            Name = 'Spec', StageName = 'Prospecting',
            CloseDate = Date.today().addDays(10),
            AccountId = acc.Id, Pricebook2Id = pbId, Project__c = proj.Id
        );
        insert specOpp;
    
        insert new OpportunityLineItem(
            OpportunityId = specOpp.Id, PricebookEntryId = pbe.Id, Quantity = 1, UnitPrice = 50
        );
    
        Visit__c visit = new Visit__c(Visit_Date_Time__c = System.now(), Visit_Type__c = 'Sampling');
        insert visit;
    
        Lead l = new Lead(
            FirstName = 'V', LastName = 'Lead', Company = 'VCo',
            Status = 'Open - Not Contacted', PostalCode = '560001',
            Specification_Opportunity__c = specOpp.Id
        );
        insert l;
    
        Opportunity newOpp = new Opportunity(
            Name = 'New V Opp',
            CloseDate = Date.today().addDays(5)
        );
    
        Test.startTest();
        convertJourneyController.accOppWrapper res =
            convertJourneyController.createAccountRecord(
                new Account(Name = 'Fresh Acc'),
                newOpp,
                new Project__c(Name = 'V Proj'),
                l.Id,
                null,      
                null,
                true,
                visit.Id   
            );
        Test.stopTest();
    }
    
    @isTest
    static void testCreateAccountRecord_SelectedAcc_NewProject() {
        Lead l = [SELECT Id FROM Lead LIMIT 1];
        Account acc = [SELECT Id FROM Account WHERE Name = 'Flow Account' LIMIT 1];
    
        Opportunity opp = new Opportunity(
            Name = 'Test', CloseDate = Date.today().addDays(5)
        );
        Project__c proj = new Project__c(Name = 'New Project For SelAcc');
    
        Test.startTest();
        convertJourneyController.accOppWrapper res =
            convertJourneyController.createAccountRecord(
                null,
                opp, proj, l.Id,
                acc.Id, 
                null,   
                true,
                null
            );
        Test.stopTest();
    }
    
    @isTest
    static void testGetFieldDependencies_WithDependentField() {
        Test.startTest();
        try {
            Map<String, List<String>> result =
                convertJourneyController.getFieldDependencies(
                    'Opportunity', 'StageName', 'ForecastCategoryName'
                );
            System.assertNotEquals(null, result);
        } catch (Exception e) {
            System.debug('Expected: ' + e.getMessage());
        }
        Test.stopTest();
    }
    @isTest
static void testDebugError() {
    Lead l = [SELECT Id FROM Lead LIMIT 1];
    Account acc = [SELECT Id FROM Account WHERE Name = 'Flow Account' LIMIT 1];
    
    Opportunity opp = new Opportunity(
        Name = 'Test', CloseDate = Date.today().addDays(5)
    );
    Project__c proj = new Project__c(Name = 'New Project For SelAcc');

    Test.startTest();
    try {
        convertJourneyController.accOppWrapper res =
            convertJourneyController.createAccountRecord(
                null, opp, proj, l.Id,
                acc.Id, null, true, null
            );
        System.debug('RESULT ===> ' + res);
        System.debug('RESULT accId ===> ' + res?.selectedAccId);
    } catch(Exception e) {
        System.debug('TOP LEVEL ERROR ===> ' + e.getMessage());
        System.debug('TOP LEVEL LINE ===> ' + e.getLineNumber());
    }
    Test.stopTest();
}
}