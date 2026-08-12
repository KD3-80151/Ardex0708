trigger triggerOnDocument on Document__c (before insert, after insert, before update, after update) {
    if(trigger.isInsert && trigger.isAfter){
        documentTriggerHandler.afterInsert(trigger.new);
    }
}