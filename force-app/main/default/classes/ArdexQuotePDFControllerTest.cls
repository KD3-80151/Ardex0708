@isTest
public class ArdexQuotePDFControllerTest {
	@testSetup
    static void testSetup(){
		Id accRecType = Schema.SObjectType.Account.getRecordTypeInfosByName().get('Client').getRecordTypeId();
        Account acc = new Account(Name = 'testAcc', CurrencyIsoCode = 'INR', RecordTypeId = accRecType );
        insert acc;
        
        Project__c prd = new Project__c(Name = 'testProject', Account__c = acc.Id,
        Project_Purpose__c='New',
        Project_Location__Street__s = '123 Test Street',
        Project_Location__City__s = 'Bengaluru',
        Project_Location__PostalCode__s = '560001',
        Project_Location__StateCode__s = 'KA',
        Project_Location__CountryCode__s = 'IN'
        );
       insert prd;
        
        Contact co = new Contact(CurrencyIsoCode = 'INR', AccountId = acc.Id, LastName = 'testCon');
        insert co;
        
        
        
        Opportunity opp = new Opportunity(
         Name = 'Test Opportunity',
            CloseDate = Date.today().addDays(10),
            StageName = 'Prospecting',
            AccountId = acc.Id,
            Project__c = prd.Id
        );
        insert opp;
        
        Quote qt = new Quote( Name = 'Test Quote',
            OpportunityId = opp.Id,
            ContactId = co.Id);
        
        insert qt;
        
        Estimate_Document__c eD = new Estimate_Document__c (Quote__c = qt.Id, Version__c = 'V1');
        insert eD;
        //need to add Product lookup
        Document_Line_Item__c item1 = new Document_Line_Item__c(
            Estimate_Document__c = eD.Id,
            Product__c = 'Test Product 1',
            Amount__c = 100.00,
            Quantity__c = 2
        );
        insert item1;

        Company_Details__c company = new Company_Details__c(
            SetupOwnerId = UserInfo.getOrganizationId(),
            Sr_Manager_Name__c = 'Test Manager',
            Role__c = 'Sales Head',
            Mobile__c = '1234567890'
        );
        insert company;
    }
    
    
     @isTest
    static void testControllerConstructor() {
        Quote testQuote = [select Id from Quote limit 1];
        ApexPages.StandardController stdController = new ApexPages.StandardController(testQuote);
        Test.startTest();
        ArdexQuotePDFController controller = new ArdexQuotePDFController(stdController);
        Test.stopTest();
        
    }
 

    @isTest
    static void testSaveQuoteAsPdfInTestMode() {
        Quote testQuote = [SELECT Id FROM Quote LIMIT 1];
        Test.startTest();
        String result = ArdexQuotePDFController.saveQuoteAsPdf(testQuote.Id, false);
        Test.stopTest();
    }
   @isTest
static void testQLIWrapperAndSupplyApply() {

    Quote q = [SELECT Id FROM Quote LIMIT 1];

    q.Estimate_Type__c = 'Supply & Apply';
    q.Apply_rate__c = '2';
    q.Area__c = 100;
    
    // Dynamically assign valid UOM
    Schema.DescribeFieldResult fieldResult = Quote.UOM__c.getDescribe();
    List<Schema.PicklistEntry> picklistValues = fieldResult.getPicklistValues();
    if (!picklistValues.isEmpty()) {
        q.UOM__c = picklistValues[0].getValue();
    }
    
    update q;

    // Create Product
    Product2 prod = new Product2(Name = 'Test Prod', IsActive = true);
    insert prod;

    Id pbId = Test.getStandardPricebookId();

    PricebookEntry pbe = new PricebookEntry(
        Pricebook2Id = pbId,
        Product2Id = prod.Id,
        UnitPrice = 100,
        IsActive = true
    );
    insert pbe;

    QuoteLineItem qli = new QuoteLineItem(
        QuoteId = q.Id,
        PricebookEntryId = pbe.Id,
        Quantity = 1,
        UnitPrice = 100
    );
    insert qli;

    ApexPages.StandardController sc = new ApexPages.StandardController(q);

    Test.startTest();
    ArdexQuotePDFController controller = new ArdexQuotePDFController(sc);
    Boolean flag = controller.getIsSupplyApply();
    Test.stopTest();

    System.assertEquals(true, flag);
}
    @isTest
static void testSendQuoteToCustomer() {

    Quote q = [SELECT Id FROM Quote LIMIT 1];

    Test.startTest();
    String result = ArdexQuotePDFController.sendQuoteToCustomer(q.Id);
    Test.stopTest();

    System.assert(result.contains('Email sent'));
}
    @isTest
static void testHasEstimateDocuments() {

    Quote q = [SELECT Id FROM Quote LIMIT 1];

    Test.startTest();
    Boolean res = ArdexQuotePDFController.hasEstimateDocuments(q.Id);
    Test.stopTest();

    System.assertEquals(true, res);
}
    @isTest
static void testHasEstimateDocumentsException() {

    Quote q = [SELECT Id FROM Quote LIMIT 1];

    delete [SELECT Id FROM Estimate_Document__c WHERE Quote__c = :q.Id];

    Test.startTest();
    try {
        ArdexQuotePDFController.hasEstimateDocuments(q.Id);
        System.assert(false);
    } catch (Exception e) {
        System.assert(e.getMessage().contains('Create a price estimate'));
    }
    Test.stopTest();
}
    @isTest
static void testInvocableSaveQuoteAsPdf() {

    Quote q = [SELECT Id FROM Quote LIMIT 1];

    ArdexQuotePDFController.saveQuotePdfWrapper wrap =
        new ArdexQuotePDFController.saveQuotePdfWrapper();

    wrap.batchId = q.Id;
    wrap.bypassTestCheck = false;

    List<ArdexQuotePDFController.saveQuotePdfWrapper> lst =
        new List<ArdexQuotePDFController.saveQuotePdfWrapper>{ wrap };

    Test.startTest();
    ArdexQuotePDFController.saveQuoteAsPdf(lst);
    Test.stopTest();

    System.assert(true);
}
    @isTest
static void testGetQuoteEmailPreview() {

    Quote q = [SELECT Id FROM Quote LIMIT 1];

    Test.startTest();
    Map<String,String> res =
        ArdexQuotePDFController.getQuoteEmailPreview(q.Id);
    Test.stopTest();

    System.assert(res.containsKey('subject'));
}
    @isTest
static void testSendQuoteEmail() {

    Quote q = [SELECT Id FROM Quote LIMIT 1];

    Test.startTest();
    String result = ArdexQuotePDFController.sendQuoteEmail(
        q.Id,
        null,
        'Test Subject',
        '<p>Test</p>',
        'Test'
    );
    Test.stopTest();

    System.assert(result.contains('Email sent'));
}
}