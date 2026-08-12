trigger TriggerOnSample on Sample_Demo__c (before insert,after insert, after update, before update) {
    
    if (Trigger.isAfter && Trigger.isInsert) {
        sampleHandler.afterInsert(Trigger.new);
    }

    if (Trigger.isAfter && Trigger.isUpdate) {
        sampleHandler.sendLogisticEmail(Trigger.new, Trigger.oldMap);
        // sampleHandler.CTSassignment(Trigger.new, Trigger.oldMap);
    }
    if(Trigger.isBefore && Trigger.isUpdate) {
        sampleHandler.checkCTSassigneeBandWidth(Trigger.new, Trigger.oldMap);
        sampleHandler.checkCommentsOnRejection(Trigger.newMap,Trigger.oldMap);
    }
     
}