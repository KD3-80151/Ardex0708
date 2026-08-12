public with sharing class SubmitToSAP {
    @AuraEnabled
    public static void submitSAP(Id recordId) {
        List<Return__c> records = [
            SELECT Id, SAP_Submitted_Date_Time__c
            FROM Return__c
            WHERE Id = :recordId
            LIMIT 1
        ];

        if (!records.isEmpty()) {
            Return__c record = records[0];
            record.SAP_Submitted_Date_Time__c = System.now();
            update record;
        } else {
            throw new AuraHandledException('No Return record found for Id: ' + recordId);
        }
    }
}