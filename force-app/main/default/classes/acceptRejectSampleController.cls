public with sharing class acceptRejectSampleController {
    @AuraEnabled
    public static void updateSampleAndOpportunity(String sampleId, String subStage, String rejectedReason) {
        List<Sample_Demo__c> sampleList = [
            SELECT Id, Opportunity__c 
            FROM Sample_Demo__c 
            WHERE Id = :sampleId 
            LIMIT 1
        ];

        if (!sampleList.isEmpty()) {
            Sample_Demo__c sample = sampleList[0];
            sample.Sub_Stage__c = subStage;
            sample.Rejected_Reason__c = rejectedReason;
            Task tsk = [SELECT Id, WhatId, Subject, Status, CreatedDate FROM Task WHERE WhatId =: sampleId AND Subject = 'Accept or Reject the Sample' AND Status = 'Open' ORDER BY CreatedDate LIMIT 1];
            // Update parent Opportunity if accepted
            if(subStage == 'Accept' && sample.Opportunity__c != null) {
                Opportunity opp = new Opportunity(
                    Id = sample.Opportunity__c,
                    StageName = 'Pricing'
                );
                update new List<SObject>{sample, opp};
                tsk.Status = 'Completed';
                update tsk;
            } else {
                tsk.Status = 'Completed';
                update tsk;
                update sample;
            }
        }
    }
}