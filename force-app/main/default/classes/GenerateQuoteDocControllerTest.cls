@isTest
public class GenerateQuoteDocControllerTest {

    @isTest
    static void testGenerateQuoteDocumentFlow() {
        // Create test Account
        Account acc = new Account(Name = 'Test Account');
        insert acc;
        
        //Create test Project
		Project__c proj = new Project__c();
        insert proj;

        // Create test Opportunity
        Opportunity opp = new Opportunity(
            Name = 'Test Opportunity',
            AccountId = acc.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(10),
            Project__c = proj.Id
        );
        insert opp;

       
        
        Id pricebookId = Test.getStandardPricebookId();
        Pricebook2 standardPricebook = new Pricebook2(
            Id = pricebookId,
            IsActive = true
        );
        update standardPricebook;
        
        

        Product2 prod = new Product2(
            Name = 'Test Product',
            IsActive = true
        );
        insert prod;

        PricebookEntry pbe = new PricebookEntry(
            Product2Id = prod.Id,
            Pricebook2Id = pricebookId,
            UnitPrice = 100,
            IsActive = true,
            UseStandardPrice = false
        );
        insert pbe;
        
         Quote quote = new Quote(
            Name = 'Test Quote',
            OpportunityId = opp.Id,
            Status = 'Draft',
            CurrencyIsoCode = 'USD',
            Pricebook2Id = pricebookId // FIXED: assigning pricebook to the quote
        );
        insert quote;

        // Create QuoteLineItem
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = quote.Id,
            Quantity = 2,
            UnitPrice = 100,
            PricebookEntryId = pbe.Id
        );
        insert qli;

        // Call getQuoteLineItems
        Test.startTest();
        List<QuoteLineItem> lineItems = GenerateQuoteDocController.getQuoteLineItems(quote.Id);
 


        List<GenerateQuoteDocController.DocumentLineItemInput> inputs = new List<GenerateQuoteDocController.DocumentLineItemInput>();
        GenerateQuoteDocController.DocumentLineItemInput item = new GenerateQuoteDocController.DocumentLineItemInput();
        item.productName = prod.Name;
        item.quantity = 2;
        item.amount = 200;
        inputs.add(item);

        GenerateQuoteDocController.generateEstimateDocument(quote.Id, 'USD', inputs);
        Test.stopTest();

    }
}