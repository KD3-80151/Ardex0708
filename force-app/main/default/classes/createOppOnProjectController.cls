public without sharing class createOppOnProjectController {

    public class shipAddress {
        @AuraEnabled public String Id { get; set; }
        @AuraEnabled public Address address { get; set; }
    }

    public class AddressWrapper {
        @AuraEnabled public Address billAddress { get; set; }
        @AuraEnabled public Project__c proj { get; set; }
        @AuraEnabled public List<shipAddress> shipAddresses { get; set; }
        @AuraEnabled public Map<String, String> stateMap {get; set;}
        @AuraEnabled public Map<String, String> countryMap {get; set;}
    }

    @AuraEnabled(cacheable = true)
    public static AddressWrapper getAddDetails(String recordId) {
        System.debug('recordId ===> ' + recordId);
        AddressWrapper wrap = new AddressWrapper();
        Map<String, String> stateCodeMap = new Map<String, String>();
        Map<String, String> countryCodeMap = new Map<String, String>();
        wrap.shipAddresses = new List<shipAddress>();
        if (String.isBlank(recordId)) return null;
        try {
            List<Project__c> projList = [SELECT Id, Account__c, Account__r.BillingAddress, Account__r.ShippingAddress,
                    (SELECT Id, Account__r.ShippingAddress FROM Associated_Accounts__r)
                FROM Project__c WHERE Id = :recordId LIMIT 1
            ];
            if(projList[0].Account__c != null && projList[0].Account__r.ShippingAddress != null){
                shipAddress sipAdd1 = new shipAddress();
                sipAdd1.Id = projList[0].Account__c;
                sipAdd1.address = projList[0].Account__r.ShippingAddress;
                wrap.shipAddresses.add(sipAdd1);
                List<Address__c> shipAddList = [SELECT Id, Shipping_Address__c, Account__c, CreatedDate FROM Address__c WHERE Account__c =: projList[0].Account__c ORDER BY CreatedDate];
                for(Address__c add : shipAddList) {
                    shipAddress sipAdd2 = new shipAddress();
                    sipAdd2.Id = add.Id;
                    sipAdd2.address = add.Shipping_Address__c;
                    wrap.shipAddresses.add(sipAdd2);
                }
            }
            // Populate unique shipping addresses only
            Map<Id, Associated_Account__c> uniqueAccountsMap = new Map<Id, Associated_Account__c>();
            for (Associated_Account__c assAcc : projList[0].Associated_Accounts__r) {
                if (assAcc.Account__c != null && !uniqueAccountsMap.containsKey(assAcc.Account__c)) {
                    uniqueAccountsMap.put(assAcc.Account__c, assAcc);
                }
            }
            for (Associated_Account__c uniqueAcc : uniqueAccountsMap.values()) {
                System.debug('Unique Account ID ===> ' + uniqueAcc.Account__c);
                if (uniqueAcc.Account__r?.ShippingAddress != null) {
                    shipAddress sipAdd = new shipAddress();
                    sipAdd.Id = uniqueAcc.Id;
                    sipAdd.address = uniqueAcc.Account__r.ShippingAddress;
                    wrap.shipAddresses.add(sipAdd);
                    System.debug('Shipping Address ===> ' + uniqueAcc.Account__r.ShippingAddress);
                }
            }
            System.debug('Billing Address ===> ' + projList[0].Account__r.BillingAddress);
            // Populate billing address
            wrap.billAddress = projList[0].Account__r?.BillingAddress != null 
                ? projList[0].Account__r.BillingAddress 
                : null;
            // Populate Country Map
            Schema.DescribeFieldResult F1 = Project__c.Project_Location__CountryCode__s.getDescribe();
            List<Schema.PicklistEntry> P1 = F1.getPicklistValues();
            System.debug('P1 ---> ' + P1);
            for(Schema.PicklistEntry p: P1) {
                // System.debug('p ---> ' + p);
                // System.debug('p.getLabel() ---> ' + p.getLabel());
                // System.debug('p.getValue() ---> ' + p.getValue());
                if(!countryCodeMap.containskey(p.getLabel())){
                    countryCodeMap.put(p.getLabel(), p.getValue());
                }
            }
            System.debug('countryCodeMap ---> ' + countryCodeMap);
            // Populate State Map
            Schema.DescribeFieldResult F2 = Project__c.Project_Location__StateCode__s.getDescribe();
            List<Schema.PicklistEntry> P2 = F2.getPicklistValues();
            System.debug('P2 ---> ' + P2);
            for(Schema.PicklistEntry p: P2) {
                if(!stateCodeMap.containsKey(p.getLabel())) {
                    stateCodeMap.put(p.getLabel(), p.getValue());
                }
            }
            System.debug('stateCodeMap ---> ' + stateCodeMap);
            wrap.proj = projList[0];
            wrap.stateMap = stateCodeMap;
            wrap.countryMap = countryCodeMap;
            return wrap;
        } catch (Exception e) {
            System.debug('Error at Line ' + e.getLineNumber() + ': ' + e.getMessage());
            return null;
        }
    }

     @AuraEnabled(cacheable=true)
    public static List<Associated_Account__c> getAssociatedAccounts(Id recordId) {
        return [
            SELECT Id, Associated_Account__c, Account__c,
                   Associated_Account__r.Name,
                   Associated_Account__r.RecordType.Name
            FROM Associated_Account__c
            WHERE Project__c = :recordId
        ];
    }


}