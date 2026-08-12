public with sharing class VisitController {
    
    @AuraEnabled(cacheable=true)
    public static List<Visit__c> getVisits(){
        try {
            List<Visit__c> visitList = [SELECT Id,
                                        Name,
                                        Visit_Date_Time__c,Visit_Status__c,Visit_Address__c,Visit_Description__c,Night_Stay__c FROM Visit__c];
            return visitList;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
}