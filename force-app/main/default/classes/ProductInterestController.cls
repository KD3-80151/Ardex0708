public without sharing class ProductInterestController {
    
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getAvailableProducts(Id leadId) {
        Map<String, Object> response = new Map<String, Object>();

        Lead leadRec = [SELECT Id, Name,Product_Remarks__c FROM Lead WHERE Id = :leadId LIMIT 1];
        response.put('leadName', leadRec.Name);
        response.put('productRemarks', leadRec.Product_Remarks__c);
        System.debug('leadRec--->'+leadRec);
        Set<Id> linkedIds = new Set<Id>();
        for (Product_Interested_In__c pi : [
            SELECT Product__c FROM Product_Interested_In__c WHERE Lead__c = :leadId
        ]) {
            linkedIds.add(pi.Product__c);
        }

        List<Product2> products = [
            SELECT Id, Name FROM Product2 WHERE IsActive = true ORDER BY Name
        ];

        List<Map<String, String>> available = new List<Map<String, String>>();
        for (Product2 p : products) {
            if (!linkedIds.contains(p.Id)) {
                available.add(new Map<String, String>{ 'label' => p.Name, 'value' => p.Id });
            }
        }
        response.put('products', available);
        System.debug('response--->'+response);
        System.debug('response--->'+response.get('products'));
        System.debug('response--->'+response.get('leadName'));
        return response;
    }

    @AuraEnabled
    public static void saveProductInterests(Id leadId, List<Id> productIds, String productRemarks) {
        // if (leadId == null || productIds == null || productIds.isEmpty()) {
        //     throw new AuraHandledException('Lead Id and Products are required.');
        // }
        if(String.isNotBlank(productRemarks) && leadId != null){
            Lead leadToUpdate = new Lead(Id = leadId, Product_Remarks__c = productRemarks);
            update leadToUpdate;
        }
        if(productIds != null && !productIds.isEmpty()){
            List<Product_Interested_In__c> toInsert = new List<Product_Interested_In__c>();
            for (Id pid : productIds) {
                toInsert.add(new Product_Interested_In__c(
                    Lead__c = leadId,
                    Product__c = pid
                ));
            }
            System.debug('toInsert--->'+toInsert);
            
            insert toInsert;
        }
    }
}