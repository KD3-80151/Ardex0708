trigger triggerOnVisit on Visit__c (after insert, after update, before insert, before update) {
    
    if(trigger.isBefore && trigger.isUpdate){
        visitTriggerHandler.beforeUpdate(trigger.new, trigger.oldMap);
        Set<Id> rejectedIds = new Set<Id>();
        for (Visit__c v : Trigger.new) {
            if(v.Approval_Status__c == 'Rejected' && trigger.oldMap.get(v.Id).Approval_Status__c != v.Approval_Status__c){
                rejectedIds.add(v.Id);
            }
        }
        if(!rejectedIds.isEmpty()){
            UtilityClass.approvalRejected(rejectedIds);
        }
    }
    
    if (Trigger.isAfter && (Trigger.isInsert || Trigger.isUpdate)) {
        Set<Id> visitIds = new Set<Id>();
        for (Visit__c v : Trigger.new) {
            Visit__c oldV = Trigger.isUpdate ? Trigger.oldMap.get(v.Id) : null;
            Boolean addressChangedOrPresent = oldV == null || (
                v.Visit_Address__Street__s != oldV.Visit_Address__Street__s ||
                v.Visit_Address__City__s != oldV.Visit_Address__City__s ||
                v.Visit_Address__StateCode__s != oldV.Visit_Address__StateCode__s ||
                v.Visit_Address__PostalCode__s != oldV.Visit_Address__PostalCode__s ||
                v.Visit_Address__CountryCode__s != oldV.Visit_Address__CountryCode__s
            );
            system.debug(' addressChangedOrPresent ===> ' + addressChangedOrPresent);
            if (addressChangedOrPresent && v.Bypass_Validation__c == false) {
                visitIds.add(v.Id);
                system.debug('visitIds ===> ' + visitIds);
            }
        }
        if (!visitIds.isEmpty()) {
            System.enqueueJob(new queueableToUpdateGeoLocation(new List<Id>(visitIds), 'Visit__c'));
        }
    }
    
    if (Trigger.isAfter && Trigger.isInsert){
        visitTriggerHandler.afterInsert(trigger.new);
    }
    
    if (Trigger.isAfter && Trigger.isUpdate){
        visitTriggerHandler.afterUpdate(trigger.new,trigger.oldMap);
    }
}