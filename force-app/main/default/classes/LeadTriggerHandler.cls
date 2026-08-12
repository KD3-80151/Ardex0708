public class LeadTriggerHandler {
    public void beforeUpdate(List<Lead> newLeads, Map<Id, Lead> oldLeadMap) {
        Map<Id, Id> leadUserMap = new Map<Id, Id>();
        List<Lead> leadsForReassignment = new List<Lead>();
        Id mqlLeadRTId = Schema.SObjectType.Lead.getRecordTypeInfosByDeveloperName().get('MQL').getRecordTypeId();
        for (Lead ld : newLeads) {
            Lead oldLd = oldLeadMap.get(ld.Id);
            if (ld.RecordTypeId != oldLd.RecordTypeId && ld.RecordTypeId == mqlLeadRTId) {
                leadsForReassignment.add(ld);
            }
        }
        system.debug('leadsForReassignment ===> ' + leadsForReassignment);
        
        if (!leadsForReassignment.isEmpty()) {
            Map<Id, Id> newOwnerMapping = TerritoryAssignmentUtility.getLeadOwnerBasisPincode(leadsForReassignment);
            system.debug('newOwnerMapping ===> ' + newOwnerMapping);
            if (newOwnerMapping == null || newOwnerMapping.isEmpty()) {
                for (Lead ld : leadsForReassignment) {
                    ProcessExceptionHandler.logException('LeadTriggerHandler.beforeUpdate','No Sales User Present','No Sales user present for this Lead ' + ld.Id,ld.Id);
                }
            }
            if (newOwnerMapping != null) {
                for (Lead ld : leadsForReassignment) {
                    if (newOwnerMapping.containsKey(ld.Id)) {
                        ld.Previous_MQL_Owner__c = ld.OwnerId;
                        Id newOwnerId = newOwnerMapping.get(ld.Id);
                        system.debug('newOwnerId ===> ' + newOwnerId);
                        ld.OwnerId = newOwnerId;
                        leadUserMap.put(ld.Id, ld.Previous_MQL_Owner__c);
                    }
                }
            }
        }
        
        if (!leadUserMap.isEmpty()) {
            UtilityClass.shareLeadWithUser(leadUserMap, 'Read');
        }
    }
     
    public void BeforeInsert(List<Lead> leadList){
        try{
            System.debug('leadList==>'+leadList);
            List<Lead> mqlLeadList = new List<Lead>();
            List<Id> leadIds = new List<Id>();
            for(Lead ld: leadList){
                System.debug('ld.RecordType.DeveloperName==>'+ld.RecordType.DeveloperName);
                if(ld.RecordType.DeveloperName == 'FTC'){
                    leadIds.add(ld.Id);
                }
            }
            if(!leadIds.isEmpty()){
                RoundRobinAssignmentService.getNextAssignee(leadIds);
            }            
        }catch (Exception e) {
            System.debug('ERROR :: ' + e.getMessage() + ' AT LINE NUMBER :: ' + e.getLineNumber());
        }
    }
    
    public void AfterInsert(List<Lead> leadList){
        try{
            System.debug('leadList==>'+leadList);
            List<Lead> mqlLeadList = new List<Lead>();
            List<Lead> leadsForReassignment = new List<Lead>();
            Map<Id,Id>newOwnerMapping =  new Map<Id,Id>();
            Set<Id> leadIdSet = new Set<Id>();
            for(Lead ld :leadList){
                leadIdSet.add(ld.Id);
            }
            
            List<Id> leadIds = new List<Id>();
            for(Lead ld: [SELECT Id,RecordType.DeveloperName,Specification_Opportunity__c FROM Lead WHERE Id IN :leadIdSet]){
                if (ld.RecordType.DeveloperName == 'FTC') {
                if(ld.Specification_Opportunity__c != null){
                    leadsForReassignment.add(ld);
                   newOwnerMapping = TerritoryAssignmentUtility.getLeadOwnerBasisPincode(leadsForReassignment);
                    System.debug('newOwnerMapping-->'+newOwnerMapping);
                }else{
                    leadIds.add(ld.Id);
                }
                
            }
            
            } 
            if (!leadIds.isEmpty()) {
            RoundRobinAssignmentService.getNextAssignee(leadIds);
        }
            if(!leadsForReassignment.isEmpty()){
                 leadIds.add(leadsForReassignment[0].Id);
            }
            if(!newOwnerMapping.isEmpty()){
                 List<Lead> leadsToUpdate = new List<Lead>();
                for (Id leadId : newOwnerMapping.keySet()) {
                    Lead updateLead = new Lead();
                    updateLead.Id = leadId;
                    updateLead.OwnerId = newOwnerMapping.get(leadId);
                    leadsToUpdate.add(updateLead);
                }
            
                if (!leadsToUpdate.isEmpty()) {
                    update leadsToUpdate;
                }
                
            }
            List<Lead> allLeads = [select Id,ownerId from Lead Where Id In:leadIds];
            System.debug('allLeads--->' +allLeads);
            System.enqueueJob(new CreateOneDriveFoldersQueueable(leadIds));
        }catch (Exception e) {
            System.debug('ERROR :: ' + e.getMessage() + ' AT LINE NUMBER :: ' + e.getLineNumber());
        }
    }
    
}