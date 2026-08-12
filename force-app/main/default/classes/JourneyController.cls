/**
 * @File Name : JourneyController .cls
 * @Description :
 * @Author :
 * @Last Modified By :
 * @Last Modified On : May 15, 2025
 * @Modification Log :
 *==============================================================================
 * Ver | Date | Author | Modification
 *==============================================================================
 * 1.0 | May 15, 2025 |   | Initial Version
 **/

public class JourneyController  {
    // @AuraEnabled
    // public static Map<String, String> getJourneyAndLeadDetails(Id journeyId) {
        // 	try{
            // 		 Map<String, String> result = new Map<String, String>();
            
            //     Journey__c journey = [ SELECT Source__c, Sub_Source__c, Lead__r.FirstName, Lead__r.LastName, Lead__r.Company, Lead__r.Phone,
    //                            Customer_type__c,Business_Unit__c,Email__c,Description__c,Address__PostalCode__s
    //         FROM Journey__c WHERE Id = :journeyId LIMIT 1 ];
            // 	System.debug('journey======>'+journey);
            
            //     result.put('leadId', journey.Lead__c);
            //     result.put('firstName', journey.Lead__r.FirstName);
            //     result.put('lastName', journey.Lead__r.LastName);
            //     result.put('company', journey.Lead__r.Company);
            //     result.put('phone', journey.Lead__r.Phone);
            //     result.put('source', journey.Source__c);
            //     result.put('subsource', journey.Sub_Source__c);
            //     result.put('email', journey.Email__c);
            //     result.put('description', journey.Description__c);
            //     result.put('customerType', journey.Customer_type__c);
            //     result.put('businessUnit', journey.Business_Unit__c);
            //     result.put('postalCode', journey.Address__PostalCode__s);
            // 	System.debug('result======>'+result);
            //     return result;
        // 	}
        // 	catch (Exception e) {
            // 	System.debug('Error at LineNumber ====> ' + e.getLineNumber() + 'Error Message ====> ' + e.getMessage());
            // 	return new Map<String, String>();
        // }
        
    // }
    
    // @AuraEnabled(cacheable=true)
    // public static Map<String, List<String>> getPicklistValuesForJourney() {
    //     Map<String, String> fields = new Map<String, String>{
    //         'Source__c' => 'Journey__c',
    //         'Sub_Source__c' => 'Journey__c',
    //         'Customer_type__c' => 'Journey__c',
    //         'Business_Unit__c' => 'Journey__c'
                
    //     };
    //     System.debug('fields===>+fields');
    //     return getAllPickListVal(fields);
    // }
    
    @AuraEnabled(cacheable=true)
    public static Map<String, List<String>> getAllPickListVal(Map<String, String> ObjectByField) {
        Map<String, List<String>> picklistValByField = new Map<String, List<String>>();
        for (String field : ObjectByField.keySet()) {
            picklistValByField.put(field, getPicklistValues(ObjectByField.get(field), field));
        }
        System.debug('picklistValByField===>+picklistValByField');
        return picklistValByField;
    }
    
    private static List<String> getPicklistValues(String objectName, String fieldName) {
        List<String> values = new List<String>();
        Schema.SObjectType objType = Schema.getGlobalDescribe().get(objectName);
        if (objType != null) {
            Schema.DescribeSObjectResult objDescribe = objType.getDescribe();
            Schema.DescribeFieldResult fieldDescribe = objDescribe.fields.getMap().get(fieldName).getDescribe();
            List<Schema.PicklistEntry> picklistValues = fieldDescribe.getPicklistValues();
            
            for (Schema.PicklistEntry entry : picklistValues) {
                if (entry.isActive()) {
                    values.add(entry.getLabel());
                }
            }
        }
        return values;
    }
    
    //    @AuraEnabled
    // public static Id createJourney(Id leadId, String source, String subsource,  String customerType,  String businessUnit, String postalCode,List<Id> productIds) {
        // 	System.debug('leadId======>'+leadId);
        // 	System.debug('source======>'+source);
        // 	System.debug('customerType======>'+customerType);
        //     System.debug('businessUnit======>'+businessUnit);
        //     System.debug('postalCode======>'+postalCode);
        //      System.debug('productIds======>'+productIds);
        //     try {
            //        List<Lead> leads = [SELECT FirstName, LastName,Phone,Company,Description FROM Lead WHERE Id = :leadId LIMIT 1];
            //        System.debug('leads====>'+leads);
            //        System.debug('leads====>'+leads);
            //        Lead leadRecord = leads[0];
            
            //         Journey__c newJourney = new Journey__c(
            //             Lead__c = leadId,
            //             Source__c = source,
            //             Sub_Source__c = subsource,
            //             First_Name__c = leadRecord.FirstName,
            //             Last_Name__c = leadRecord.LastName,
            //             Mobile__c  = leadRecord.Phone,
            //             Company__c = leadRecord.Company,
            //             Description__c = leadRecord.Description,
            //             Customer_type__c = customerType,
            //             Business_Unit__c = businessUnit,
            //             Address__PostalCode__s = postalCode
            
            //         );
            //        if(newJourney.Last_Name__c  != null && newJourney.Mobile__c != null && newJourney.Company__c != null  && newJourney.Customer_type__c != null){
                //                 newJourney.Status__c = 'New';
                //                 newJourney.Classification__c = 'MQL';
            //             }else{
                //                 newJourney.Status__c = 'New';
                //                 newJourney.Classification__c = 'FTC';
            //             }
            
            //         insert newJourney;
            // 		System.debug('newJourney======>'+newJourney);
            //         //Insert Product_Interested_In__c records
            //         if (productIds != null && !productIds.isEmpty()) {
                //             List<Product_Interested_In__c> productRecords = new List<Product_Interested_In__c>();
                //             for (Id prodId : productIds) {
                    //                 productRecords.add(new Product_Interested_In__c(
                    //                     Journey__c = newJourney.Id,
                    //                     Product__c = prodId
                    //                 ));
                //             }
                //             insert productRecords;
                //             System.debug('productRecords=========>'+productRecords);
            //         }
            
            //         return newJourney.Id;
        //     } catch (Exception e) {
            //         System.debug('Error at LineNumber ====> ' + e.getLineNumber() + ' Error Message ====> ' + e.getMessage());
            //         throw new AuraHandledException('An error occurred while creating the Journey: ' + e.getMessage());
        //     }
    // }
    
    // @AuraEnabled
    // public static Map<String, Object> getSingleJourney(Id journeyId) {
    //     Map<String, Object> result = new Map<String, Object>();
    //     try {
    //         Journey__c journey = [
    //         SELECT Id, Name, Next_Contact_Date__c, Status__c, Source__c, Sub_Source__c,First_Name__c,Last_Name__c,Mobile__c
    //         FROM Journey__c WHERE Id = :journeyId LIMIT 1];
    //         System.debug('journey======>'+journey);
            
    //         result.put('journey', journey);
    //         return result;
            
    //     } catch (Exception e) {
    //         result.put('error', 'Error at Line ' + e.getLineNumber() + ': ' + e.getMessage());
    //         return result;
    //     }
    // }
    
    @AuraEnabled(cacheable=true)
    public static List<Product2> getAllProducts() {
        List<Product2> products = [SELECT Id, Name FROM Product2 LIMIT 1000];
        System.debug('Fetched Products ====> ' + products);
        return products;
    }
    
}