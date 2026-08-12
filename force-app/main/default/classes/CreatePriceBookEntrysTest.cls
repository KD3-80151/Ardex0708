@isTest
public class CreatePriceBookEntrysTest {

   @testSetup
    static void setupTestData() {
    
        // Create Product
        Product2 prod = new Product2(
            Name = 'Test Product',
            ProductCode = 'TP001',
            IsActive = true
        );
        insert prod;
    
        // Get Standard Pricebook Id
        Id stdPricebookId = Test.getStandardPricebookId();
    
        // ✅ Activate Standard Pricebook WITHOUT QUERY
        Pricebook2 pb = new Pricebook2(
            Id = stdPricebookId,
            IsActive = true
        );
        update pb;
    
        // ✅ Create PricebookEntry (this is what your logic depends on)
        insert new PricebookEntry(
            Product2Id = prod.Id,
            Pricebook2Id = stdPricebookId,
            UnitPrice = 100,
            IsActive = true,
            UseStandardPrice = false,
            MD_Approval_Threshold__c = 10,
            Sales_Head_Approval_Threshold__c = 20,
            Division_Head_Approval_Thr__c = 30,
            Regional_Head_Approval_Threshold__c = 40
        );
    }

    @isTest
    static void testSubmitRateCardWithValidProduct() {
        Product2 prod = [SELECT Id FROM Product2 LIMIT 1];
        Id stdPricebookId = Test.getStandardPricebookId();

        // ✅ updated to also pass PriceBookId
        List<CreatePriceBookEntrys.InputWrapper> inputs = new List<CreatePriceBookEntrys.InputWrapper>();
        CreatePriceBookEntrys.InputWrapper input = new CreatePriceBookEntrys.InputWrapper();
        input.productId = prod.Id;
        input.PriceBookId = stdPricebookId;
        inputs.add(input);

        Test.startTest();
        List<CreatePriceBookEntrys.OutputWrapper> results = CreatePriceBookEntrys.submitRateCard(inputs);
        Test.stopTest();

        System.assertNotEquals(true, results.isEmpty(), 'Results should not be empty');
    }

    @isTest
    static void testCreatePriceBookEntriesWithValidIds() {
        Product2 prod = [SELECT Id FROM Product2 LIMIT 1];
        Id stdPricebookId = Test.getStandardPricebookId();

        Test.startTest();
        CreatePriceBookEntrys.OutputWrapper result = CreatePriceBookEntrys.createPriceBookEntries(prod.Id, stdPricebookId);
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        System.assert(result.message.contains('Price Book Entries'), 'Message should confirm creation');
    }

    @isTest
    static void testCreatePriceBookEntriesInvalidProduct() {
        Id stdPricebookId = Test.getStandardPricebookId();

        Test.startTest();
        CreatePriceBookEntrys.OutputWrapper result = CreatePriceBookEntrys.createPriceBookEntries(null, stdPricebookId);  // ✅ updated to pass PriceBookId
        Test.stopTest();

        System.assertEquals('Invalid Product Id', result.message, 'Should return invalid product message');
    }

    @isTest
    static void testCreatePriceBookEntriesNoExistingPricebookEntry() {
        // Create new product with no pricebook entries
        Product2 newProd = new Product2(
            Name = 'No Pricebook Product',
            IsActive = true
        );
        insert newProd;

        Id stdPricebookId = Test.getStandardPricebookId();

        Test.startTest();
        CreatePriceBookEntrys.OutputWrapper result = CreatePriceBookEntrys.createPriceBookEntries(newProd.Id, stdPricebookId);
        Test.stopTest();

         System.assert(
        result.message.contains('Error'),'Should return error when no pricebook entry exists');
    }

    @isTest
    static void testGetDataWithValidProduct() {
        Product2 prod = [SELECT Id FROM Product2 LIMIT 1];

        Test.startTest();
        List<PricebookEntry> entries = CreatePriceBookEntrys.getData(prod.Id);
        Test.stopTest();

        System.assertNotEquals(true, entries.isEmpty(), 'Should return at least one entry');
    }

    @isTest
    static void testGetDataWithNullProduct() {
        Test.startTest();
        try {
            List<PricebookEntry> entries = CreatePriceBookEntrys.getData(null);
            System.assertEquals(null, entries, 'Should return null for null product');
        } catch (Exception e) {
            System.assert(e.getMessage().contains('Error'), 'Exception should be thrown');
        }
        Test.stopTest();
    }
}