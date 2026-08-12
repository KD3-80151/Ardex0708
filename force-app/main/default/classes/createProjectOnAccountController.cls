public without sharing class createProjectOnAccountController {

    public class shipAddress {
        @AuraEnabled public String Id { get; set; }
        @AuraEnabled public Address address { get; set; }
    }

    public class dataWrap {
        @AuraEnabled public Map<String, String> stateMap {get; set;}
        @AuraEnabled public Map<String, String> countryMap {get; set;}
        @AuraEnabled public List<shipAddress> shipAddresses { get; set; }
        @AuraEnabled public Account acc {get; set;}
    }

    @AuraEnabled(cacheable = true)
    public static dataWrap getAccDetails(String recordId) {
        System.debug('recordId ===> '+recordId);
        try {
            dataWrap wrap = new dataWrap();
            wrap.shipAddresses = new List<shipAddress>();
            if(recordId != null && recordId != '') {
                List<Account> accList = [SELECT Id, Name, ShippingAddress, Finance_Approval_Status__c, GST_Number__c FROM Account WHERE Id =: recordId];
                if(accList[0].ShippingAddress != null) {
                    shipAddress sipAdd = new shipAddress();
                    sipAdd.Id = accList[0].Id;
                    sipAdd.address = accList[0].ShippingAddress;
                    wrap.shipAddresses.add(sipAdd);
                }
                Map<String, String> stateCodeMap = new Map<String, String>();
                Map<String, String> countryCodeMap = new Map<String, String>();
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

                Schema.DescribeFieldResult F2 = Project__c.Project_Location__StateCode__s.getDescribe();
                List<Schema.PicklistEntry> P2 = F2.getPicklistValues();
                System.debug('P2 ---> ' + P2);
                for(Schema.PicklistEntry p: P2) {
                    if(!stateCodeMap.containsKey(p.getLabel())) {
                        stateCodeMap.put(p.getLabel(), p.getValue());
                    }
                }
                System.debug('stateCodeMap ---> ' + stateCodeMap);
                List<Address__c> addList = [SELECT Id, Name, Account__c, Shipping_Address__c, CreatedDate FROM Address__c WHERE Account__c =: recordId AND Type__c = 'Shipping' ORDER BY CreatedDate];
                System.debug('addList ---> ' + addList);
                for (Address__c add : addList) {
                    if (add?.Shipping_Address__c != null) {
                        shipAddress sipAdd = new shipAddress();
                        sipAdd.Id = add.Id;
                        sipAdd.address = add.Shipping_Address__c;
                        wrap.shipAddresses.add(sipAdd);
                        System.debug('Shipping Address ===> ' + add.Shipping_Address__c);
                    }
                }
                wrap.acc = accList[0];
                wrap.stateMap = stateCodeMap;
                wrap.countryMap = countryCodeMap;
                System.debug('wrap ===> ' + wrap);
                System.debug('Final Wrap JSON ===> ' + JSON.serialize(wrap));
                return wrap;
            } else {
                return null;
            }
        } catch(Exception e) {
            System.debug('Error at Line Number ====> '+e.getLineNumber() + 'Error Message ====> '+e.getMessage());
            return null;
        }
    }
}