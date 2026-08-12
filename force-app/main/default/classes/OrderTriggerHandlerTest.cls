@isTest
public class OrderTriggerHandlerTest {

    @testSetup
    static void setupTestData(){
        List<Account> accounts = new List<Account>();
        for(Integer i=1; i<=3; i++){
            accounts.add(new Account(Name = 'Test Account' + i));
        }
        insert accounts;
        
        Pricebook2 standardPricebook = new Pricebook2(
        Id=Test.getStandardPricebookId(),
        isActive = true);
        
        List<Product2> products = new List<Product2>();
        for(Integer i=1; i<=3; i++){
            products.add(new Product2(
            Name = 'Test Product' + i,
                ProductCode= 'TP' + i,
                isActive = true
            ));
        }
        insert products;
        
        List<PricebookEntry> pricebookEntries = new List<PricebookEntry>();
        for(Product2 product: products){
            pricebookEntries.add(new PricebookEntry(
            Pricebook2Id = standardPricebook.Id,
            Product2ID = product.Id,
            UnitPrice = 100.00,
            IsActive = true
           ));
        }
        insert pricebookEntries;
        
        Project__c project = new Project__c(
            Name = 'Project Name'
        );
        insert project;
        
        List<Opportunity> opportunities = new List<Opportunity>();
        for(Account acc: accounts){
            opportunities.add(new Opportunity(
            Name = 'Test Opportunity' + acc.Name,
            AccountId = acc.Id,
            StageName='Prospecting',
            Project__c = project.Id,
            CloseDate = Date.today().addDays(30),
            Pricebook2Id = standardPricebook.Id
            ));
        }
        insert opportunities;
    }
    
    @isTest
    static void testAfterInsertWithQuotes() {
        List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
        List<Opportunity> opportunities = [SELECT Id FROM Opportunity LIMIT 1];
        List<PricebookEntry> pricebookEntries = [SELECT Id, Product2Id FROM PricebookEntry];
        
        List<Quote> quotes = new List<Quote>();
        quotes.add(new Quote(
            Name = 'Test Quote',
            OpportunityId = opportunities[0].Id,
            Pricebook2Id = Test.getStandardPricebookId(),
            Status = 'Draft'
        ));
        insert quotes;
        
        List<QuoteLineItem> quoteLineItems = new List<QuoteLineItem>();
        for (Integer i = 0; i < 2; i++) {
            quoteLineItems.add(new QuoteLineItem(
                QuoteId = quotes[0].Id,
                PricebookEntryId = pricebookEntries[i].Id,
                Product2Id = pricebookEntries[i].Product2Id,
                Quantity = 5,
                UnitPrice = 100.00
            ));
        }
        insert quoteLineItems;
        
        List<Order> orders = new List<Order>();
        orders.add(new Order(
            AccountId = accounts[0].Id,
            QuoteId = quotes[0].Id,
            Status = 'Draft',
            EffectiveDate = Date.today(),
            Pricebook2Id = Test.getStandardPricebookId()
        ));
        
        Test.startTest();
        insert orders;
        Test.stopTest();
        
        List<OrderItem> orderItems = [SELECT Id, OrderId, Quantity, UnitPrice FROM OrderItem WHERE OrderId = :orders[0].Id];
        Order updatedOrder = [SELECT Id, Status FROM Order WHERE Id = :orders[0].Id];
    }
    
    
    @isTest
    static void testDraftOrderValidationError() {
        List<Account> accounts = [SELECT Id FROM Account LIMIT 1];
        
        Order existingOrder = new Order(
            AccountId = accounts[0].Id,
            Status = 'Draft',
            EffectiveDate = Date.today(),
            Pricebook2Id = Test.getStandardPricebookId()
        );
        insert existingOrder;
        
        Order newOrder = new Order(
            AccountId = accounts[0].Id,
            Status = 'Draft',
            EffectiveDate = Date.today(),
            Pricebook2Id = Test.getStandardPricebookId()
        );
        
        Test.startTest();
        Database.SaveResult result = Database.insert(newOrder, false);
        Test.stopTest();
    }


}