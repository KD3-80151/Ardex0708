trigger TriggerOnSubDocument on Sub_Document__c (after insert) {
    SubDocumentTriggerHandler instance = SubDocumentTriggerHandler.getInstance();
    if(Trigger.isAfter && Trigger.isInsert){
        instance.updateParentAccount(Trigger.new);
        instance.tenderDocumentUpload(Trigger.new);
    }
}