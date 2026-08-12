@isTest
public class createQuoteLineItemTest {

    @testSetup
    static void setupData() {
        Id accRecType = Schema.SObjectType.Account.getRecordTypeInfosByName().get('Client').getRecordTypeId();
        Account acc = new Account(Name = 'testAcc', CurrencyIsoCode = 'INR', RecordTypeId = accRecType );
        insert acc;

        Id standardPBId = Test.getStandardPricebookId();

        Product2 prod = new Product2(Name = 'Test Product', isActive = true, CurrencyIsoCode = 'INR');
        insert prod;

        PricebookEntry pbe = new PricebookEntry(
            Pricebook2Id = standardPBId,
            Product2Id = prod.Id,
            UnitPrice = 100,
            IsActive = true,
            UseStandardPrice = false
        );
        insert pbe;

        Project__c prd = new Project__c(Name = 'testProject', Account__c = acc.Id);
        insert prd;
        
        Opportunity opp = new Opportunity(
            Name = 'Test Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(10),
            AccountId = acc.Id,
            Pricebook2Id = standardPBId,
            Project__c = prd.Id
        );
        insert opp;

        OpportunityLineItem oli = new OpportunityLineItem(
            OpportunityId = opp.Id,
            Product2Id = prod.Id,
            Quantity = 2,
            UnitPrice = 100,
            PricebookEntryId = pbe.Id
        );
        insert oli;

        Quote quote = new Quote(
            Name = 'Qt',
            OpportunityId = opp.Id,
            Pricebook2Id = standardPBId
        );
        insert quote;
    }

    @isTest
    static void testGetOpportunityProducts() {
        Opportunity opp = [select Id from Opportunity limit 1];
        
        Test.startTest();
        List<OpportunityLineItem> oliList = createQuoteLineItem.getOpportunityProducts(opp.Id);
        Test.stopTest();

    }

    @isTest
    static void testCreateQuoteWithQLIs() {
        Quote quote = [select Id from Quote limit 1];
        OpportunityLineItem oli = [select Id from OpportunityLineItem limit 1];

        Test.startTest();
        createQuoteLineItem.createQuoteWithQLIs(quote.Id, new List<Id>{oli.Id});
        Test.stopTest();
    }
}