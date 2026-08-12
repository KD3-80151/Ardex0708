@isTest
public class ProductInterestControllerTest {
    
    @testSetup
    static void setupTestData() {
        Lead lead = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test Company',
            Street = '123 Test Street',
            City = 'Test City', 
            State = 'Test State',
            PostalCode = '12345',
            Country = 'India'
        );
        insert lead;
        
        List<Product2> products = new List<Product2>();
        for (Integer i = 0; i < 5; i++) {
            products.add(new Product2(Name = 'Product ' + i, IsActive = true));
        }
        insert products;
    }
    
    @isTest
    static void testGetAvailableProducts() {
        Lead lead = [SELECT Id FROM Lead LIMIT 1];
        Product2 p = [SELECT Id FROM Product2 LIMIT 1];
        insert new Product_Interested_In__c(Lead__c = lead.Id, Product__c = p.Id);
        
        Test.startTest();
        Map<String, Object> response = ProductInterestController.getAvailableProducts(lead.Id);
        Test.stopTest();
    }
    
    @isTest
    static void testSaveProductInterests() {
        Lead lead = [SELECT Id FROM Lead LIMIT 1];
        List<Product2> products = [SELECT Id FROM Product2 LIMIT 3];
        List<Id> productIds = new List<Id>();
        for (Product2 p : products) productIds.add(p.Id);

        Test.startTest();
        
        try {
            ProductInterestController.saveProductInterests(null, productIds);
        } catch (AuraHandledException e) {}
        
        try {
            ProductInterestController.saveProductInterests(lead.Id, null);
        } catch (AuraHandledException e) {}
        
        try {
            ProductInterestController.saveProductInterests(lead.Id, new List<Id>());
        } catch (AuraHandledException e) {}
        
        ProductInterestController.saveProductInterests(lead.Id, productIds);
        Test.stopTest();
    }
}