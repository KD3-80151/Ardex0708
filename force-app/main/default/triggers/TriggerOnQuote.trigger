trigger TriggerOnQuote on Quote (before insert, after update,after insert) {
    if(Trigger.isBefore && Trigger.isInsert) {
        QuoteTriggerHandler.updateQuoteId(Trigger.new);
    }
    if(Trigger.isAfter && Trigger.isUpdate) {
        QuoteTriggerHandler.syncOpp(Trigger.new, Trigger.oldMap);
    }
     if(Trigger.isAfter && Trigger.isInsert){	
        QuoteTriggerHandler.updateHideButtonsOnOpportunity(Trigger.new);
    }
    if(trigger.isBefore && trigger.isUpdate){
        Set<Id> rejectedIds = new Set<Id>();
        for (Quote q : Trigger.new) {
            if((q.DH_Approval_Status__c == 'Rejected' && trigger.oldMap.get(q.Id).DH_Approval_Status__c != q.DH_Approval_Status__c) || 
              (q.Estimate_Approval_Status__c == 'Rejected' && trigger.oldMap.get(q.Id).Estimate_Approval_Status__c != q.Estimate_Approval_Status__c) || 
              (q.Renewal_Approval_Status__c == 'Rejected' && trigger.oldMap.get(q.Id).Renewal_Approval_Status__c != q.Renewal_Approval_Status__c) || 
              (q.RH_Approval_Status__c == 'Rejected' && trigger.oldMap.get(q.Id).RH_Approval_Status__c != q.RH_Approval_Status__c) || 
              (q.SH_Approval_Status__c == 'Rejected' && trigger.oldMap.get(q.Id).SH_Approval_Status__c != q.SH_Approval_Status__c) ||
              (q.MD_Approval_Status__c == 'Rejected' && trigger.oldMap.get(q.Id).MD_Approval_Status__c != q.MD_Approval_Status__c)){
                rejectedIds.add(q.Id);
            }
        }
        if(!rejectedIds.isEmpty()){
            UtilityClass.approvalRejected(rejectedIds);
        }
    }
}