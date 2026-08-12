trigger TriggerOnOpportunity on Opportunity (before insert,After insert,before Update,After Update) {
    
    if (Trigger.isAfter && Trigger.isInsert) {
        OpportunityHandler.afterInsert(Trigger.new);
        OpportunityHandler.createQuestionnaireTask(Trigger.new);
        OpportunityHandler.syncAccountProductCategories(Trigger.new, null);
    }

    // if (Trigger.isBefore && Trigger.isInsert) {
    //     OpportunityHandler.populateSpecProducts(Trigger.new, Trigger.oldMap);
    // }
     if (Trigger.isBefore && Trigger.isUpdate) {
        OpportunityHandler.UpdateStage(Trigger.new, Trigger.oldMap);
        
    }
    
    if (Trigger.isAfter && Trigger.isUpdate) {
        OpportunityHandler.createCase(Trigger.new, Trigger.oldMap);
        //OpportunityHandler.populateSpecProducts(Trigger.new, Trigger.oldMap);
        OpportunityHandler.populateSpecProductsAfter(Trigger.new, Trigger.oldMap);
        OpportunityHandler.validateStageChange(Trigger.new, Trigger.oldMap);
        OpportunityHandler.syncAccountProductCategories(Trigger.new, Trigger.oldMap);

        // OpportunityHandler.createQuestionnaireTask(Trigger.new, Trigger.oldMap);
    }
    if(trigger.isBefore && trigger.isUpdate){
        Set<Id> rejectedIds = new Set<Id>();
        for (Opportunity opp : Trigger.new) {
            if((opp.Approval_Status__c == 'Rejected' && trigger.oldMap.get(opp.Id).Approval_Status__c != opp.Approval_Status__c) || 
              (opp.RH_Approval_Status__c == 'Rejected' && trigger.oldMap.get(opp.Id).RH_Approval_Status__c != opp.RH_Approval_Status__c) || 
              (opp.SH_Approval_Status__c == 'Rejected' && trigger.oldMap.get(opp.Id).SH_Approval_Status__c != opp.SH_Approval_Status__c) || 
              (opp.MD_Approval_Status__c == 'Rejected' && trigger.oldMap.get(opp.Id).MD_Approval_Status__c != opp.MD_Approval_Status__c) || 
              (opp.DH_Approval_Status__c == 'Rejected' && trigger.oldMap.get(opp.Id).DH_Approval_Status__c != opp.DH_Approval_Status__c) ){
                rejectedIds.add(opp.Id);
            }
        }
        if(!rejectedIds.isEmpty()){
            UtilityClass.approvalRejected(rejectedIds);
        }
    }
}