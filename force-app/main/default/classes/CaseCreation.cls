public with sharing class CaseCreation {

    public class AccountAddressWrapper {
        @AuraEnabled public String accountId { get; set; }
        @AuraEnabled public List<String> addressList { get; set; }
        @AuraEnabled public Map<String, String> stateCodeMap { get; set; }
        @AuraEnabled public Map<String, String> countryCodeMap { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static AccountAddressWrapper getAccountAddresses(String sampleId) {    
        AccountAddressWrapper result = new AccountAddressWrapper();
        result.addressList = new List<String>();

        try {
            List<Sample_Demo__c> sdList = [SELECT Id, Opportunity__c, Opportunity__r.AccountId FROM Sample_Demo__c WHERE Id = :sampleId];

            if (!sdList.isEmpty() && sdList[0].Opportunity__r.AccountId != null) {
                String accountId = sdList[0].Opportunity__r.AccountId;
                result.accountId = accountId;

                Set<String> setOfAddress = new Set<String>();

                List<Address__c> addressList = [SELECT Id, Name, Shipping_Address__c, 
                    Account__r.Name, Account__r.BillingAddress, Account__r.ShippingAddress
                    FROM Address__c 
                    WHERE Account__c = :accountId
                ];                                         

                for (Address__c address : addressList) {
                    if (address.Shipping_Address__c != null) {
                        setOfAddress.add(
                            (address.Shipping_Address__c.getStreet() != null ? address.Shipping_Address__c.getStreet() + ',' : ',') +
                            (address.Shipping_Address__c.getCity() != null ? address.Shipping_Address__c.getCity() + ',' : ',') +
                            (address.Shipping_Address__c.getState() != null ? address.Shipping_Address__c.getState() + ',' : ',') +
                            (address.Shipping_Address__c.getPostalCode() != null ? address.Shipping_Address__c.getPostalCode() + ',' : ',') +
                            (address.Shipping_Address__c.getCountry() != null ? address.Shipping_Address__c.getCountry() : ',')
                        );
                    }
                }

                if (!addressList.isEmpty()) {
                    Address__c firstAddress = addressList[0];

                    if (firstAddress.Account__r.ShippingAddress != null) {
                        setOfAddress.add(
                            (firstAddress.Account__r.ShippingAddress.getStreet() != null ? firstAddress.Account__r.ShippingAddress.getStreet() + ',' : ',') +
                            (firstAddress.Account__r.ShippingAddress.getCity() != null ? firstAddress.Account__r.ShippingAddress.getCity() + ',' : ',') +
                            (firstAddress.Account__r.ShippingAddress.getState() != null ? firstAddress.Account__r.ShippingAddress.getState() + ',' : ',') +
                            (firstAddress.Account__r.ShippingAddress.getPostalCode() != null ? firstAddress.Account__r.ShippingAddress.getPostalCode() + ',' : ',') +
                            (firstAddress.Account__r.ShippingAddress.getCountry() != null ? firstAddress.Account__r.ShippingAddress.getCountry() : ',')
                        );
                    }

                    if (firstAddress.Account__r.BillingAddress != null) {
                        setOfAddress.add(
                            (firstAddress.Account__r.BillingAddress.getStreet() != null ? firstAddress.Account__r.BillingAddress.getStreet() + ',' : ',') +
                            (firstAddress.Account__r.BillingAddress.getCity() != null ? firstAddress.Account__r.BillingAddress.getCity() + ',' : ',') +
                            (firstAddress.Account__r.BillingAddress.getState() != null ? firstAddress.Account__r.BillingAddress.getState() + ',' : ',') +
                            (firstAddress.Account__r.BillingAddress.getPostalCode() != null ? firstAddress.Account__r.BillingAddress.getPostalCode() + ',' : ',') +
                            (firstAddress.Account__r.BillingAddress.getCountry() != null ? firstAddress.Account__r.BillingAddress.getCountry() : ',')
                        );
                    }
                }

                result.addressList = new List<String>(setOfAddress);
            }

        } catch (Exception e) {
            System.debug('Error at Line ' + e.getLineNumber() + ': ' + e.getMessage());
        }

        return result;
    }
    
@AuraEnabled
public static Address__c createAddress(String sampleId, String street, String city, String state, String postalCode, String country) {
    List<Sample_Demo__c> sdList =  [SELECT Id,	Opportunity__c,Opportunity__r.AccountId FROM Sample_Demo__c WHERE Id =:sampleId] ;
    String accountId = sdList[0].Opportunity__r.AccountId;
    Address__c addr = new Address__c();
    addr.Account__c = accountId;
    addr.Shipping_Address__Street__s = street;
    addr.Shipping_Address__City__s = city;
    addr.Shipping_Address__StateCode__s = state;
    addr.Shipping_Address__PostalCode__s = postalCode;
    addr.Shipping_Address__CountryCode__s = country;
    insert addr;
    return addr;
}

@AuraEnabled(cacheable=true)
public static AccountAddressWrapper getCountryStateCodeMap() {
    AccountAddressWrapper result = new AccountAddressWrapper();
    result.stateCodeMap = new Map<String, String>();
    result.countryCodeMap = new Map<String, String>();

    try {
        // State picklist
        Schema.DescribeFieldResult stateField = Case.Address__StateCode__s.getDescribe();
        List<Schema.PicklistEntry> statePicklist = stateField.getPicklistValues();
        for (Schema.PicklistEntry p : statePicklist) {
            result.stateCodeMap.put(p.getLabel(), p.getValue());
        }

        // Country picklist
        Schema.DescribeFieldResult countryField = Case.Address__CountryCode__s.getDescribe();
        List<Schema.PicklistEntry> countryPicklist = countryField.getPicklistValues();
        for (Schema.PicklistEntry p : countryPicklist) {
            result.countryCodeMap.put(p.getLabel(), p.getValue());
        }

        System.debug('Wrapper Result ===> ' + result.countryCodeMap.get('India'));
        return result;

    } catch (Exception e) {
        System.debug('Error at Line ' + e.getLineNumber() + ': ' + e.getMessage());
        return null;
    }
}


}