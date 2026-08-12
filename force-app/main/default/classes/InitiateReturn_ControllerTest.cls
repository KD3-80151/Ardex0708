@isTest
public class InitiateReturn_ControllerTest {
    
    @testSetup
    static void setupTestData() {
        Product2 prod1 = new Product2(Name='Test Product 1', IsActive=true, ProductCode='TP1', Family='TestFamily');
        Product2 prod2 = new Product2(Name='Test Product 2', IsActive=true, ProductCode='TP2', Family='TestFamily');
        insert new List<Product2>{prod1, prod2};
        
        ContentVersion cv = new ContentVersion(
            Title = 'TestImage.png',
            PathOnClient = 'TestImage.png',
            VersionData = Blob.valueOf('Test Data')
        );
        insert cv;
        
        ContentDocument cd = [SELECT Id FROM ContentDocument WHERE LatestPublishedVersionId = :cv.Id LIMIT 1];
        
        ContentDocumentLink cdl1 = new ContentDocumentLink(LinkedEntityId=prod1.Id, ContentDocumentId=cd.Id, ShareType='V');
        ContentDocumentLink cdl2 = new ContentDocumentLink(LinkedEntityId=prod2.Id, ContentDocumentId=cd.Id, ShareType='V');
        insert new List<ContentDocumentLink>{cdl1, cdl2};
        
        Pricebook2 standardPricebook = new Pricebook2(
            Id = Test.getStandardPricebookId(),
            IsActive = true
        );
        update standardPricebook;
        
        PricebookEntry pbe1 = new PricebookEntry(
            Pricebook2Id = standardPricebook.Id,
            Product2Id = prod1.Id,
            UnitPrice = 100,
            IsActive = true
        );
        PricebookEntry pbe2 = new PricebookEntry(
            Pricebook2Id = standardPricebook.Id,
            Product2Id = prod2.Id,
            UnitPrice = 200,
            IsActive = true
        );
        insert new List<PricebookEntry>{pbe1, pbe2};
        
        Account acc = new Account(Name = 'Test Account');
        insert acc;
        
        Project__c proj = new Project__c(Name = 'Test Project');
        insert proj;
        
        Opportunity opp = new Opportunity(
            Name = 'Test Opp', 
            CloseDate = Date.today().addDays(30), 
            StageName = 'Prospecting', 
            AccountId = acc.Id, 
            Project__c = proj.Id,
            Pricebook2Id = standardPricebook.Id
        );
        insert opp;
        
        Order ord = new Order(
            Name='Test Order', 
            AccountId=acc.Id, 
            Status='Draft',
            EffectiveDate=Date.today(), 
            OpportunityId=opp.Id,
            Pricebook2Id=standardPricebook.Id
        );
        insert ord;
        
        OrderItem oi = new OrderItem(
            OrderId=ord.Id, 
            PricebookEntryId=pbe1.Id,  
            Quantity=1, 
            UnitPrice=100
        );
        insert oi;
        
        ord.Status = 'Activated';
        update ord;
    }
    
    @isTest
    static void testGetReturnIssues() {
        Test.startTest();
        List<String> issues = InitiateReturn_Controller.getReturnIssues();
        Test.stopTest();
    }
    
    @isTest
    static void testGetSideBarOnLoadDataSuccess() {
        Test.startTest();
        InitiateReturn_Controller.SideBarDataWrapper wrap = InitiateReturn_Controller.getSideBarOnLoadData();
        Test.stopTest();
    }
    
    @isTest
    static void testGetOrdersOnLoadSuccess() {
        Test.startTest();
        InitiateReturn_Controller.OrderWrapper wrap = InitiateReturn_Controller.getOrdersOnLoad();
        Test.stopTest();
    }
    
    @isTest
    static void testWrapperClasses() {
        InitiateReturn_Controller.SideBarDataWrapper sideBarWrap = new InitiateReturn_Controller.SideBarDataWrapper();
        sideBarWrap.loggedInUser = new User();
        sideBarWrap.loggedInAccount = new Account();
        sideBarWrap.productXimageUrl = new Map<String, List<String>>();
        sideBarWrap.allPdts = new List<Product2>();
        
        InitiateReturn_Controller.OrderWrapper orderWrap = new InitiateReturn_Controller.OrderWrapper();
        orderWrap.orders = new List<Order>();
        orderWrap.trackStatus = new Map<String, String>();
        orderWrap.cancellationReason = new Map<String, String>();
    }
}