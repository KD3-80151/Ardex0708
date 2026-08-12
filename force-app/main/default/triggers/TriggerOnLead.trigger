trigger TriggerOnLead on Lead (before insert,After insert,before update,After Update) {
    
    LeadTriggerHandler handlerInstance = new LeadTriggerHandler();

    if (trigger.isInsert && trigger.isAfter){
        handlerInstance.AfterInsert(Trigger.new ); 
        System.debug('after Insert Done..');
    }
    
    if (trigger.isBefore && trigger.isUpdate){
        System.debug('before update');
        handlerInstance.beforeUpdate(trigger.new,Trigger.oldMap); 
    }
}