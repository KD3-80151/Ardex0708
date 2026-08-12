public with sharing class CreateCaseFromAccountController {
    public class InitDataWrapper {
        @AuraEnabled public List<Contact> contacts;
        @AuraEnabled public String salesChannel;
        @AuraEnabled public String department;
        @AuraEnabled public String region;
        @AuraEnabled public String loggedInUserName;
        @AuraEnabled public String accountAddress;
        @AuraEnabled public List<ShippingAddressWrapper> shippingAddresses; 
    }

    public class ShippingAddressWrapper {
    @AuraEnabled public String id;
    @AuraEnabled public String address;
    @AuraEnabled public String street;
    @AuraEnabled public String city;
    @AuraEnabled public String state;
    @AuraEnabled public String postalCode;
    @AuraEnabled public String country;
    @AuraEnabled public String source;
}


    @AuraEnabled(cacheable=true)
public static InitDataWrapper getCaseInitData(Id accountId) {
    InitDataWrapper wrapper = new InitDataWrapper();

    Account acc = [
        SELECT Id, Proposed_division_code__c, Business_Unit__c, 
               ShippingStreet, ShippingCity, ShippingState, 
               ShippingPostalCode, ShippingCountry
        FROM Account WHERE Id = :accountId LIMIT 1
    ];

    wrapper.contacts = [SELECT Id, Name, Phone FROM Contact WHERE AccountId = :accountId];
    wrapper.salesChannel = acc.Proposed_division_code__c;
    wrapper.department = acc.Business_Unit__c;
    wrapper.region = acc.ShippingState;
    wrapper.loggedInUserName = [SELECT Name FROM User WHERE Id = :UserInfo.getUserId()].Name;

    wrapper.shippingAddresses = new List<ShippingAddressWrapper>();

    ShippingAddressWrapper accAddr = new ShippingAddressWrapper();
    accAddr.id = acc.Id; 
    accAddr.street = acc.ShippingStreet;
    accAddr.city = acc.ShippingCity;
    accAddr.state = acc.ShippingState;
    accAddr.postalCode = acc.ShippingPostalCode;
    accAddr.country = acc.ShippingCountry;

    List<String> accParts = new List<String>();
    if (acc.ShippingStreet != null) accParts.add(acc.ShippingStreet);
    if (acc.ShippingCity != null) accParts.add(acc.ShippingCity);
    if (acc.ShippingState != null) accParts.add(acc.ShippingState);
    if (acc.ShippingPostalCode != null) accParts.add(acc.ShippingPostalCode);
    if (acc.ShippingCountry != null) accParts.add(acc.ShippingCountry);
    accAddr.address = String.join(accParts, ', ');
    accAddr.source = 'Account';
    wrapper.shippingAddresses.add(accAddr);

    for (Address__c shipAddr : [
        SELECT Id, Shipping_Address__c FROM Address__c WHERE Account__c = :accountId
    ]) {
        ShippingAddressWrapper sa = new ShippingAddressWrapper();
        sa.id = String.valueOf(shipAddr.Id);
        if (shipAddr.Shipping_Address__c != null) {
            Address addr = shipAddr.Shipping_Address__c;
            sa.street = addr.street;
            sa.city = addr.city;
            sa.state = addr.state;
            sa.postalCode = addr.postalCode;
            sa.country = addr.country;

            List<String> parts = new List<String>();
            if (addr.street != null) parts.add(addr.street);
            if (addr.city != null) parts.add(addr.city);
            if (addr.state != null) parts.add(addr.state);
            if (addr.postalCode != null) parts.add(addr.postalCode);
            if (addr.country != null) parts.add(addr.country);
            sa.address = String.join(parts, ', ');
        } else {
            sa.address = '';
        }
        sa.source = 'Custom Address';
        wrapper.shippingAddresses.add(sa);
    }

    return wrapper;
}



    @AuraEnabled
    public static Id saveCaseRecord(Id accountId, Map<String, Object> caseData, String caseType) {
        Case c = new Case();
        c.AccountId = accountId;
        c.RecordTypeId = [SELECT Id FROM RecordType WHERE SObjectType = 'Case' AND DeveloperName = 'Project_Supervision' LIMIT 1].Id;
        c.Subject = caseType + ' Request';
        for (String fieldName : caseData.keySet()) {
            c.put(fieldName, caseData.get(fieldName));
        }
        insert c;
        return c.Id;
    }

    @AuraEnabled
    public static Product2 getProductDetails(Id productId) {
        System.System.debug('productId :: ' + productId);
        List<Product2> product = [SELECT Id, Name, ProductCode, Family FROM Product2 WHERE Id = :productId LIMIT 1];
        System.debug('product :: ' + product);
        return product.isEmpty() ? null : product[0];
    }

    @AuraEnabled
public static Id saveCaseAndProducts(Id accountId,Map<String, Object> caseData,List<Map<String, Object>> productRows,String caseType) {
    Case c = new Case();
    c.AccountId = accountId;
    c.RecordTypeId = [
        SELECT Id FROM RecordType WHERE SObjectType = 'Case' AND DeveloperName = 'Project_Supervision' LIMIT 1
    ].Id;
    for (String fieldName : caseData.keySet()) {
        Object val = caseData.get(fieldName);
        System.debug('fieldName :: ' + fieldName + ' val :: ' + val);
        if (fieldName == 'Visit_Date_Time__c' && val != null && val instanceof String) {
            String dateTimeStr = (String)val;
            try {
                Datetime dt = (Datetime)JSON.deserializeStrict('"' + dateTimeStr + '"', Datetime.class);
                c.put(fieldName, dt);
            } catch (Exception e) {
                dateTimeStr = dateTimeStr.endsWith('Z') ? dateTimeStr.removeEnd('Z') : dateTimeStr;
                c.put(fieldName, Datetime.valueOfGmt(dateTimeStr));
            }
        }else if (fieldName == 'Size_of_Sample_in_Sqm__c' && val != null && val instanceof String) {
            c.put(fieldName, Decimal.valueOf((String)val));
        }else if (fieldName == 'Address__c' && val != null) {
        // Map<String, Object> addrMap;
        // if (val instanceof String) {
        //     addrMap = (Map<String, Object>) JSON.deserializeUntyped((String)val);
        // } else if (val instanceof Map<String, Object>) {
        //     addrMap = (Map<String, Object>) val;
        // }

        // if (addrMap != null) {
        //     System.debug('addrMap :: ' + addrMap);
        //     c.put('Address__c', new Map<String, Object>{
        //         'street' => (String)addrMap.get('street'),
        //         'city' => (String)addrMap.get('city'),
        //         'state' => (String)addrMap.get('state'),
        //         'postalCode' => (String)addrMap.get('postalCode'),
        //         'country' => (String)addrMap.get('country')
        //     });
        // }
        } else {
        c.put(fieldName, val);
    }

    }
    if (caseData != null && caseData.containsKey('Address__c')) {
        Object addressObj = caseData.get('Address__c');
        if (addressObj != null) {    
            Map<Object, Object> addrMap = (Map<Object, Object>) addressObj;
            Map<String, String> stateCodeMap = new Map<String, String>();
            Schema.DescribeFieldResult F2 = Case.Address__StateCode__s.getDescribe();
            List<Schema.PicklistEntry> P2 = F2.getPicklistValues();
            for(Schema.PicklistEntry p: P2) {
                if(!stateCodeMap.containsKey(p.getLabel())) {
                    stateCodeMap.put(p.getLabel(), p.getValue());
                }
            }

            Map<String, String> countryCodeMap = new Map<String, String>();
            Schema.DescribeFieldResult F1 = Case.Address__CountryCode__s.getDescribe();
            List<Schema.PicklistEntry> P1 = F1.getPicklistValues();
            for(Schema.PicklistEntry p: P1) {
                if(!countryCodeMap.containsKey(p.getLabel())) {
                    countryCodeMap.put(p.getLabel(), p.getValue());
                }
            }
            c.Address__Street__s = (String) addrMap.get('street');
            c.Address__City__s = (String) addrMap.get('city');
            c.Address__PostalCode__s = (String) addrMap.get('postalCode');
            c.Address__StateCode__s = stateCodeMap.get((String) addrMap.get('state'));
            c.Address__CountryCode__s = countryCodeMap.get((String) addrMap.get('country'));

           
        }
    }
    insert c;

    List<Product_Details__c> prodDetailList = new List<Product_Details__c>();
    for (Map<String, Object> row : productRows) {
        if (row.containsKey('productId') && String.valueOf(row.get('productId')) != null) {
            Product_Details__c pd = new Product_Details__c();
            pd.Case__c = c.Id;
            pd.Product__c = String.valueOf(row.get('productId')); 
            prodDetailList.add(pd);
        }
    }
    if (!prodDetailList.isEmpty()) insert prodDetailList;

    return c.Id;
}


}