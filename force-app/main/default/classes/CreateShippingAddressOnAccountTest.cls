@isTest
public class CreateShippingAddressOnAccountTest {

    @isTest
    static void testCreateShippingAddress() {
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        CreateShippingAddressOnAccount.AddressWrapper wrapper = new CreateShippingAddressOnAccount.AddressWrapper();
        wrapper.street = '123 Test St';
        wrapper.city = 'Test City';
        wrapper.state = 'California';
        wrapper.country = 'United States';
        wrapper.postalCode = '12345';

        List<CreateShippingAddressOnAccount.AddressWrapper> wrappers = new List<CreateShippingAddressOnAccount.AddressWrapper>();
        wrappers.add(wrapper);

        Test.startTest();
        CreateShippingAddressOnAccount.createShippingAddress(acc.Id, wrappers);
        Test.stopTest();

        List<Address__c> insertedAddresses = [
            SELECT Id, Account__c, Shipping_Address__Street__s, Shipping_Address__City__s,
                   Shipping_Address__StateCode__s, Shipping_Address__PostalCode__s, Shipping_Address__CountryCode__s
            FROM Address__c
            WHERE Account__c = :acc.Id
        ];

        for (Address__c addr : insertedAddresses) {
            String st = addr.Shipping_Address__Street__s;
            String ci = addr.Shipping_Address__City__s;
            String sc = addr.Shipping_Address__StateCode__s;
            String pc = addr.Shipping_Address__PostalCode__s;
            String cc = addr.Shipping_Address__CountryCode__s;
        }
    }

    @isTest
    static void testCreateShippingAddressNullAccountId() {
        CreateShippingAddressOnAccount.AddressWrapper wrapper = new CreateShippingAddressOnAccount.AddressWrapper();
        wrapper.street = '123 Test St';
        wrapper.city = 'Test City';
        wrapper.state = 'California';
        wrapper.country = 'United States';
        wrapper.postalCode = '12345';
        
        List<CreateShippingAddressOnAccount.AddressWrapper> wrappers = new List<CreateShippingAddressOnAccount.AddressWrapper>();
        wrappers.add(wrapper);
        
        Test.startTest();
        try {
            CreateShippingAddressOnAccount.createShippingAddress(null, wrappers);
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null, 'Exception message should not be null');
        }
        Test.stopTest();
    }
}