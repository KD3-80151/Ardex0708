trigger TriggerOnUser on User (after insert) {
    if(trigger.isAfter && trigger.isInsert){
       // UserTriggerHandler.afterInsert(trigger.new);
    }
}