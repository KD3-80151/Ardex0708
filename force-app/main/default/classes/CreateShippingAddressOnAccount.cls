public with sharing class CreateShippingAddressOnAccount {
    public class AddressWrapper {
        @AuraEnabled public String street {get; set;}
        @AuraEnabled public String city {get; set;}
        @AuraEnabled public String state {get; set;}
        @AuraEnabled public String country {get; set;}
        @AuraEnabled public String postalCode {get; set;}
    }
    @AuraEnabled    
    public static void createShippingAddress(String accountId,List<AddressWrapper> addresses){

        Map<String, String> stateCodeMap = new Map<String, String>();
        Map<String, String> countryCodeMap = new Map<String, String>();

           try{
                 Schema.DescribeFieldResult F2 = Case.Address__StateCode__s.getDescribe();
                List<Schema.PicklistEntry> P2 = F2.getPicklistValues();
                System.debug('P2 ---> ' + P2);
                for(Schema.PicklistEntry p: P2) {
                    if(!stateCodeMap.containsKey(p.getLabel())) {
                        stateCodeMap.put(p.getLabel(), p.getValue());
                    }
                }
                 Schema.DescribeFieldResult F = Case.Address__CountryCode__s.getDescribe();
                List<Schema.PicklistEntry> P1 = F.getPicklistValues();
                System.debug('P2 ---> ' + P1);
                for(Schema.PicklistEntry p: P1) {
                    if(!countryCodeMap.containsKey(p.getLabel())) {
                        countryCodeMap.put(p.getLabel(), p.getValue());
                    }
                }
                
        List<Address__c> addToInsert=new List<Address__c>();
         for(AddressWrapper address:addresses){
            Address__c addr = new Address__c();
            addr.Account__c = accountId;
            addr.Shipping_Address__Street__s = address.street;
            addr.Shipping_Address__City__s = address.city;
            addr.Shipping_Address__StateCode__s = stateCodeMap.get(address.state);
            addr.Shipping_Address__PostalCode__s = address.postalCode;
            addr.Shipping_Address__CountryCode__s = countryCodeMap.get(address.country);
            addToInsert.add(addr);
        }
        insert addToInsert;
                System.debug('stateMapp===>'+stateCodeMap);
           }catch(Exception e){

            System.debug('Error at Line ' + e.getLineNumber() + ': ' + e.getMessage());
            throw new AuraHandledException(e.getMessage());
           }

    }
    
    
}