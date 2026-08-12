trigger TriggerOnAccount on Account (before update,before insert,after update,after insert) {
    
    if (Trigger.isAfter && Trigger.isUpdate) {
        AccountTriggerHandler.handleAfterUpdate(Trigger.new, Trigger.oldMap);
    }
    
    if (Trigger.isBefore && Trigger.isInsert) {
        AccountTriggerHandler.handleBeforeInsert(Trigger.new);
        AccountTriggerHandler.generateAddress(Trigger.new);
    }
    
    if (Trigger.isAfter && Trigger.isInsert) {
        AccountTriggerHandler.handleAfterInsert(Trigger.new);
    }
    
    if(trigger.isBefore && trigger.isUpdate){
        Set<Id> rejectedIds = new Set<Id>();
        for (Account acc : Trigger.new) {
            if((acc.Regional_Head_Approval_Status__c == 'Rejected' && trigger.oldMap.get(acc.Id).Regional_Head_Approval_Status__c != acc.Regional_Head_Approval_Status__c) || 
              (acc.Divisional_Head_Approval_Status__c == 'Rejected' && trigger.oldMap.get(acc.Id).Divisional_Head_Approval_Status__c != acc.Divisional_Head_Approval_Status__c) || 
              (acc.Finance_Approval_Status__c == 'Rejected' && trigger.oldMap.get(acc.Id).Finance_Approval_Status__c != acc.Finance_Approval_Status__c) || 
              (acc.Division_Code_Approval_Status__c == 'Rejected' && trigger.oldMap.get(acc.Id).Division_Code_Approval_Status__c != acc.Division_Code_Approval_Status__c) || 
              (acc.SCM_Approval_Status__c == 'Rejected' && trigger.oldMap.get(acc.Id).SCM_Approval_Status__c != acc.SCM_Approval_Status__c) ||
              (acc.CH_Approval_Status__c == 'Rejected' && trigger.oldMap.get(acc.Id).CH_Approval_Status__c != acc.CH_Approval_Status__c) ||
              (acc.Key_Account_Approval_Status__c == 'Rejected' && trigger.oldMap.get(acc.Id).Key_Account_Approval_Status__c != acc.Key_Account_Approval_Status__c)){
                rejectedIds.add(acc.Id);
            }
        }
        if(!rejectedIds.isEmpty()){
            UtilityClass.approvalRejected(rejectedIds);
        }
    }
}