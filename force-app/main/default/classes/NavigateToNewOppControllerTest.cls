@isTest
public class NavigateToNewOppControllerTest {
    
    @testSetup
    static void setupData() {
        Account accWithShip = new Account(
            Name = 'Account With Shipping',
            BillingStreet = '123 Billing St',
            BillingCity = 'Billing City',
            BillingState = 'California',
            BillingCountry = 'United States',
            BillingPostalCode = '12345',
            ShippingStreet = '456 Shipping Ave',
            ShippingCity = 'Shipping City',
            ShippingState = 'New York',
            ShippingCountry = 'United States',
            ShippingPostalCode = '678390'
        );
        
        Account accNoShip = new Account(
            Name = 'Account No Shipping',
            BillingStreet = '999 No Shipping St',
            BillingCity = 'No Shipping City',
            BillingState = 'Texas',
            BillingCountry = 'United States',
            BillingPostalCode = '000000'
        );
        
        insert new List<Account>{accWithShip, accNoShip};
        
        insert new List<Address__c>{
            new Address__c(
                Account__c = accWithShip.Id,
                Shipping_Address__Street__s = '789 Address St',
                Shipping_Address__City__s = 'Address City',
                Shipping_Address__StateCode__s = 'TX',
                Shipping_Address__CountryCode__s = 'US',
                Shipping_Address__PostalCode__s = '654321'
            ),
            new Address__c(
                Account__c = accWithShip.Id,
                Shipping_Address__Street__s = '321 Second St',
                Shipping_Address__City__s = 'Second City',
                Shipping_Address__StateCode__s = 'FL',
                Shipping_Address__CountryCode__s = 'US',
                Shipping_Address__PostalCode__s = '987654'
            )
        };
        
        insert new Project__c(
            Name = 'Test Project',
            Project_Location__Street__s = '100 Project Blvd',
            Project_Location__City__s = 'Project City',
            Project_Location__StateCode__s = 'CA',
            Project_Location__CountryCode__s = 'US',
            Project_Location__PostalCode__s = '111111'
        );
    }
    
    @isTest
    static void testGetAccountAddresses() {
        List<Account> accounts = [SELECT Id, Name FROM Account ORDER BY Name];
        
        Test.startTest();
        NavigateToNewOppController.AddressWrapper wrapper1 = NavigateToNewOppController.getAccountAddresses(accounts[0].Id);
        NavigateToNewOppController.AddressWrapper wrapper2 = NavigateToNewOppController.getAccountAddresses(accounts[1].Id);
        NavigateToNewOppController.AddressWrapper wrapper3 = NavigateToNewOppController.getAccountAddresses(null);
        try {
            NavigateToNewOppController.getAccountAddresses('');
        } catch (Exception e) {}
        Test.stopTest();
    }
    
    @isTest
    static void testGetProjectAddress() {
        Project__c proj = [SELECT Id FROM Project__c LIMIT 1];
        
        Test.startTest();
        NavigateToNewOppController.getProjectAddress(proj.Id);
        try {
            NavigateToNewOppController.getProjectAddress('a0X000000000000');
        } catch (AuraHandledException e) {}
        try {
            NavigateToNewOppController.getProjectAddress(null);
        } catch (AuraHandledException e) {}
        Test.stopTest();
    }
    
    @isTest
    static void testWrapperClasses() {
        new NavigateToNewOppController.ShipAddress().Id = 'test123';
        new NavigateToNewOppController.AddressWrapper().shipAddresses = new List<NavigateToNewOppController.ShipAddress>();
        new NavigateToNewOppController.ProjectAddressWrapper().street = 'Test Street';
    }
}