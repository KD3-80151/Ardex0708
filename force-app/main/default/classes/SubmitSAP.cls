public with sharing class SubmitSAP {
    @AuraEnabled
    public static void SubmitSAp(Id recordId) {
       	Return__c record = [SELECT Id, Name,SAP_Submitted_Date_Time__c FROM Return__c WHERE Id = :recordId LIMIT 1];
        record.SAP_Submitted_Date_Time__c = System.now();
        update record;
    }
}