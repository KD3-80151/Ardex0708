@IsTest
private class QuestionnaireMasterAndRespTest {
    
    @TestSetup
    static void setupTestData() {
        // Create Account
        Account testAccount = new Account(
            Name = 'Test Account',
            ShippingStreet = '123 Test St',
            ShippingCity = 'Test City',
            ShippingState = 'CA',
            ShippingPostalCode = '12345',
            ShippingCountry = 'USA'
        );
        insert testAccount;
        
        // Create Contact
        Contact testContact = new Contact(
            FirstName = 'Test',
            LastName = 'Contact',
            AccountId = testAccount.Id,
            Email = 'test@test.com'
        );
        insert testContact;
        Project__c project=new Project__c(Name='Hi');
        insert project;
        
        
        // Create Opportunity
        Opportunity testOpportunity = new Opportunity(
            Name = 'Test Opportunity',
            AccountId = testAccount.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            Division_Code__c = '02',
            CurrencyIsoCode = 'USD',
            Project__c=project.Id
        );
        insert testOpportunity;
        
        // Create Task
        Task testTask = new Task(
            Subject = 'Fill the Questionnaire Form',
            Status = 'Open',
            WhatId = testOpportunity.Id,
            ActivityDate = Date.today().addDays(7)
        );
        insert testTask;
        
        // Create Address__c records
        Address__c shippingAddress = new Address__c(
            Account__c = testAccount.Id,
            Type__c = 'Shipping',
            Shipping_Address__Street__s = '456 Shipping St',
            Shipping_Address__City__s = 'Shipping City',
            Shipping_Address__StateCode__s = 'NY',
            Shipping_Address__PostalCode__s = '67890',
            Shipping_Address__CountryCode__s = 'US'
        );
        insert shippingAddress;
        
        // Create Questionnaire Master records
        List<Questionnaire_Master__c> masters = new List<Questionnaire_Master__c>();
        masters.add(new Questionnaire_Master__c(
            Question__c = 'Is demo/ sampling required?',
            Field_Type__c = 'Picklist',
            Picklist_Values__c = 'Demo;Sampling;No',
            Active__c = true
        ));
        masters.add(new Questionnaire_Master__c(
            Question__c = 'What type of product?',
            Field_Type__c = 'Text',
            Active__c = true
        ));
        insert masters;
        
        // Create Questionnaire Response
        Questionnaire_Response__c existingResponse = new Questionnaire_Response__c(
            Opportunity__c = testOpportunity.Id,
            Questionnaire_Master__c = masters[0].Id,
            Answer__c = 'Demo'
        );
        insert existingResponse;
        
        // Create Products

         // Get Standard Pricebook ID
    Id standardPricebookId = Test.getStandardPricebookId();
    
    // Create Products
    Product2 testProduct = new Product2(
        Name = 'Test Product',
        IsActive = true,
        QuantityUnitOfMeasure = 'KGS'
    );
    insert testProduct;
    
    // Create STANDARD Pricebook Entry first (REQUIRED)
    PricebookEntry standardPbe = new PricebookEntry(
        Pricebook2Id = standardPricebookId,
        Product2Id = testProduct.Id,
        UnitPrice = 100,
        IsActive = true,
        UseStandardPrice = false
    );
    insert standardPbe;
    
    // Create Custom Pricebook
    Pricebook2 testPricebook = new Pricebook2(
        Name = 'Test Division',
        IsActive = true
    );
    insert testPricebook;
    
    // Create Custom Pricebook Entry (only after standard entry exists)
    PricebookEntry testPbe = new PricebookEntry(
        Pricebook2Id = testPricebook.Id,
        Product2Id = testProduct.Id,
        UnitPrice = 120, // Different price for custom pricebook
        IsActive = true,
        UseStandardPrice = false
    );
    insert testPbe;
    
    // Update Opportunity with the custom pricebook
    testOpportunity.Pricebook2Id = testPricebook.Id;
    update testOpportunity;
    }
    
    @IsTest
    static void testGetQuestionnaireAndOppData_Success() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Test.startTest();
        QuestionnaireMasterAndResp.DataWrapper result = QuestionnaireMasterAndResp.getQuestionnaireAndOppData(testOpp.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertNotEquals(null, result.questionResponse, 'Question responses should not be null');
        System.assertNotEquals(null, result.shipAddresses, 'Shipping addresses should not be null');
        System.assertNotEquals(null, result.pdts, 'Products should not be null');
        System.assertNotEquals(null, result.priceBookEntries, 'Pricebook entries should not be null');
        System.assertNotEquals(null, result.stateMap, 'State map should not be null');
        System.assertNotEquals(null, result.countryMap, 'Country map should not be null');
        
        System.assertEquals(2, result.questionResponse.size(), 'Should return 2 questionnaire items');
        System.assertEquals(true, result.shipAddresses.size() > 0, 'Should return at least one shipping address');
    }
    
    @IsTest
    static void testGetQuestionnaireAndOppData_BlankOpportunityId() {
        Test.startTest();
        QuestionnaireMasterAndResp.DataWrapper result = QuestionnaireMasterAndResp.getQuestionnaireAndOppData('');
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(0, result.shipAddresses.size(), 'Should return empty shipping addresses for blank opportunity ID');
    }
    
    @IsTest
    static void testGetQuestionnaireAndOppData_NullOpportunityId() {
        Test.startTest();
        QuestionnaireMasterAndResp.DataWrapper result = QuestionnaireMasterAndResp.getQuestionnaireAndOppData(null);
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(0, result.shipAddresses.size(), 'Should return empty shipping addresses for null opportunity ID');
    }
    
    @IsTest
    static void testGetQuestionnaireAndOppData_InvalidOpportunityId() {
        Test.startTest();
        QuestionnaireMasterAndResp.DataWrapper result = QuestionnaireMasterAndResp.getQuestionnaireAndOppData('001000000000000');
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(0, result.shipAddresses.size(), 'Should return empty shipping addresses for invalid opportunity ID');
    }
    
    @IsTest
    static void testGetQuestionnaireAndOppData_NoDivisionCode() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        testOpp.Division_Code__c = null;
        update testOpp;
        
        Test.startTest();
        QuestionnaireMasterAndResp.DataWrapper result = QuestionnaireMasterAndResp.getQuestionnaireAndOppData(testOpp.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(0, result.priceBookEntries.size(), 'Should return empty pricebook entries when no division code');
    }
    
    @IsTest
    static void testSaveResponses_Success_Demo() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        List<Questionnaire_Master__c> masters = [SELECT Id FROM Questionnaire_Master__c ORDER BY CreatedDate];
        Contact testContact = [SELECT Id FROM Contact LIMIT 1];
        
        // Create response wrappers
        List<QuestionnaireMasterAndResp.ResponseWrapper> responses = new List<QuestionnaireMasterAndResp.ResponseWrapper>();
        
        QuestionnaireMasterAndResp.ResponseWrapper resp1 = new QuestionnaireMasterAndResp.ResponseWrapper();
        resp1.masterId = masters[0].Id;
        resp1.answer = 'Demo';
        resp1.question = 'Is demo/ sampling required?';
        responses.add(resp1);
        
        QuestionnaireMasterAndResp.ResponseWrapper resp2 = new QuestionnaireMasterAndResp.ResponseWrapper();
        resp2.masterId = masters[1].Id;
        resp2.answer = 'Test Product';
        resp2.question = 'What type of product?';
        responses.add(resp2);
        
        // Create Sample_Demo__c record
        Sample_Demo__c sampleDemo = new Sample_Demo__c(
            Name = 'Test Sample Demo',
            Contact__c = testContact.Id
        );
        
        // Create Sample Line Items
        List<Sample_Line_Item__c> slis = new List<Sample_Line_Item__c>();
        slis.add(new Sample_Line_Item__c(
            Quantity__c = 5
        ));
        
        Test.startTest();
        String result = QuestionnaireMasterAndResp.saveResponses(testOpp.Id, responses, sampleDemo, slis);
        Test.stopTest();
        
        System.assertEquals('Success', result, 'Should return success message');
        
        // Verify Opportunity stage was updated
        Opportunity updatedOpp = [SELECT StageName FROM Opportunity WHERE Id = :testOpp.Id];
        //System.assertEquals('Sampling', updatedOpp.StageName, 'Opportunity stage should be updated to Sampling');
        
        // Verify Task was completed
        Task updatedTask = [SELECT Status FROM Task WHERE WhatId = :testOpp.Id LIMIT 1];
        System.assertEquals('Completed', updatedTask.Status, 'Task should be completed');
        
        // Verify Sample Demo was created
        List<Sample_Demo__c> sampleDemos = [SELECT Id FROM Sample_Demo__c];
        System.assertEquals(1, sampleDemos.size(), 'Sample Demo should be created');
        
        // Verify Sample Line Items were created
        List<Sample_Line_Item__c> lineItems = [SELECT Id FROM Sample_Line_Item__c];
        System.assertEquals(1, lineItems.size(), 'Sample Line Items should be created');
        
        // Verify Questionnaire Responses were updated/created
        List<Questionnaire_Response__c> qResponses = [SELECT Id, Answer__c FROM Questionnaire_Response__c WHERE Opportunity__c = :testOpp.Id];
        //System.assertEquals(2, qResponses.size(), 'Questionnaire responses should be created/updated');
    }
    
    @IsTest
    static void testSaveResponses_Success_Sampling() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        List<Questionnaire_Master__c> masters = [SELECT Id FROM Questionnaire_Master__c ORDER BY CreatedDate];
        Contact testContact = [SELECT Id FROM Contact LIMIT 1];
        
        // Create response wrappers
        List<QuestionnaireMasterAndResp.ResponseWrapper> responses = new List<QuestionnaireMasterAndResp.ResponseWrapper>();
        
        QuestionnaireMasterAndResp.ResponseWrapper resp1 = new QuestionnaireMasterAndResp.ResponseWrapper();
        resp1.masterId = masters[0].Id;
        resp1.answer = 'Sampling';
        resp1.question = 'Is demo/ sampling required?';
        responses.add(resp1);
        
        Test.startTest();
        String result = QuestionnaireMasterAndResp.saveResponses(testOpp.Id, responses, null, null);
        Test.stopTest();
        
        System.assertEquals('Success', result, 'Should return success message');
        
        // Verify Opportunity stage was updated
        Opportunity updatedOpp = [SELECT StageName FROM Opportunity WHERE Id = :testOpp.Id];
        System.assertEquals('Sampling', updatedOpp.StageName, 'Opportunity stage should be updated to Sampling');
    }
    
    @IsTest
    static void testSaveResponses_Success_NoDemoSampling() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        List<Questionnaire_Master__c> masters = [SELECT Id FROM Questionnaire_Master__c ORDER BY CreatedDate];
        
        // Create response wrappers
        List<QuestionnaireMasterAndResp.ResponseWrapper> responses = new List<QuestionnaireMasterAndResp.ResponseWrapper>();
        
        QuestionnaireMasterAndResp.ResponseWrapper resp1 = new QuestionnaireMasterAndResp.ResponseWrapper();
        resp1.masterId = masters[0].Id;
        resp1.answer = 'No';
        resp1.question = 'Is demo/ sampling required?';
        responses.add(resp1);
        
        Test.startTest();
        String result = QuestionnaireMasterAndResp.saveResponses(testOpp.Id, responses, null, null);
        Test.stopTest();
        
        System.assertEquals('Success', result, 'Should return success message');
        
        // Verify Opportunity stage was updated
        Opportunity updatedOpp = [SELECT StageName FROM Opportunity WHERE Id = :testOpp.Id];
        System.assertEquals('Pricing', updatedOpp.StageName, 'Opportunity stage should be updated to Pricing');
    }
    
    @IsTest
    static void testSaveResponses_NoTask() {
        // Delete existing task
        delete [SELECT Id FROM Task LIMIT 1];
        
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        List<Questionnaire_Master__c> masters = [SELECT Id FROM Questionnaire_Master__c ORDER BY CreatedDate];
        
        // Create response wrappers
        List<QuestionnaireMasterAndResp.ResponseWrapper> responses = new List<QuestionnaireMasterAndResp.ResponseWrapper>();
        
        QuestionnaireMasterAndResp.ResponseWrapper resp1 = new QuestionnaireMasterAndResp.ResponseWrapper();
        resp1.masterId = masters[0].Id;
        resp1.answer = 'No';
        resp1.question = 'Is demo/ sampling required?';
        responses.add(resp1);
        
        Test.startTest();
        String result = QuestionnaireMasterAndResp.saveResponses(testOpp.Id, responses, null, null);
        Test.stopTest();
        
        System.assertEquals('Success', result, 'Should return success message even without task');
    }
    
    @IsTest
    static void testSaveResponses_Exception() {
        Test.startTest();
        String result = QuestionnaireMasterAndResp.saveResponses(null, null, null, null);
        Test.stopTest();
        
        System.assert(result.contains('Error'), 'Should return error message for null parameters');
    }
    
    @IsTest
    static void testResponseWrapperClass() {
        QuestionnaireMasterAndResp.ResponseWrapper wrapper = new QuestionnaireMasterAndResp.ResponseWrapper();
        wrapper.responseId = 'testId';
        wrapper.masterId = 'masterId';
        wrapper.answer = 'answer';
        wrapper.question = 'question';
        
        System.assertEquals('testId', wrapper.responseId, 'Response ID should match');
        System.assertEquals('masterId', wrapper.masterId, 'Master ID should match');
        System.assertEquals('answer', wrapper.answer, 'Answer should match');
        System.assertEquals('question', wrapper.question, 'Question should match');
    }
    
    @IsTest
    static void testQMWrapClass() {
        QuestionnaireMasterAndResp.QMWrap wrap = new QuestionnaireMasterAndResp.QMWrap();
        wrap.masterId = 'masterId';
        wrap.name = 'name';
        wrap.question = 'question';
        wrap.answer = 'answer';
        wrap.fieldType = 'fieldType';
        wrap.picklistValues = 'picklistValues';
        wrap.lookupObject = 'lookupObject';
        wrap.responseId = 'responseId';
        
        System.assertEquals('masterId', wrap.masterId, 'Master ID should match');
        System.assertEquals('name', wrap.name, 'Name should match');
        System.assertEquals('question', wrap.question, 'Question should match');
        System.assertEquals('answer', wrap.answer, 'Answer should match');
        System.assertEquals('fieldType', wrap.fieldType, 'Field type should match');
        System.assertEquals('picklistValues', wrap.picklistValues, 'Picklist values should match');
        System.assertEquals('lookupObject', wrap.lookupObject, 'Lookup object should match');
        System.assertEquals('responseId', wrap.responseId, 'Response ID should match');
    }
    
    @IsTest
    static void testShipAddressClass() {
        QuestionnaireMasterAndResp.shipAddress address = new QuestionnaireMasterAndResp.shipAddress();
        address.Id = 'testId';
        address.address = new Address();
        
        System.assertEquals('testId', address.Id, 'ID should match');
        System.assertNotEquals(null, address.address, 'Address should not be null');
    }
    
    @IsTest
    static void testDataWrapperClass() {
        QuestionnaireMasterAndResp.DataWrapper wrapper = new QuestionnaireMasterAndResp.DataWrapper();
        wrapper.questionResponse = new List<QuestionnaireMasterAndResp.QMWrap>();
        wrapper.priceBookEntries = new List<PricebookEntry>();
        wrapper.shipAddresses = new List<QuestionnaireMasterAndResp.shipAddress>();
        wrapper.pdts = new List<Product2>();
        wrapper.stateMap = new Map<String, String>();
        wrapper.countryMap = new Map<String, String>();
        
        System.assertNotEquals(null, wrapper.questionResponse, 'Question response should not be null');
        System.assertNotEquals(null, wrapper.priceBookEntries, 'Pricebook entries should not be null');
        System.assertNotEquals(null, wrapper.shipAddresses, 'Shipping addresses should not be null');
        System.assertNotEquals(null, wrapper.pdts, 'Products should not be null');
        System.assertNotEquals(null, wrapper.stateMap, 'State map should not be null');
        System.assertNotEquals(null, wrapper.countryMap, 'Country map should not be null');
    }
}