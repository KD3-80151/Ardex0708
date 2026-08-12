public class AccountHandler {
    
    public static void handleAfterUpdate(List<Account> newList, Map<Id, Account> oldMap) {
        List<Id> rejectedAccountIds = new List<Id>();
        
        for (Account acc : newList) {
            Account oldAcc = oldMap.get(acc.Id);
            if (acc.Division_Code_Approval_Status__c == 'Rejected' && oldAcc.Division_Code_Approval_Status__c != 'Rejected') {
                rejectedAccountIds.add(acc.Id);
            }
        }
        Map<Id, String> rejectionReasons = new Map<Id, String>();
        List<ProcessInstance> approvalInstances = [SELECT Id, TargetObjectId,(SELECT Id, StepStatus, Comments, CreatedDate FROM Steps WHERE StepStatus = 'Rejected' ORDER BY CreatedDate DESC LIMIT 1)
                                                   FROM ProcessInstance WHERE TargetObjectId IN :rejectedAccountIds AND ProcessDefinition.DeveloperName = 'Division_Code_Approval' ORDER BY CreatedDate DESC];
        system.debug('approvalInstances ===> ' + approvalInstances);
        if(!approvalInstances.isEmpty()){
            for (ProcessInstance instance : approvalInstances) {
                if (!instance.Steps.isEmpty()) {
                    ProcessInstanceStep step = instance.Steps[0];
                    rejectionReasons.put((Id) instance.TargetObjectId,step.Comments);
                }
            } 
            List<Account> accountsToUpdate = new List<Account>();
            for (Id accId : rejectionReasons.keySet()) {
                accountsToUpdate.add(new Account(Id = accId,Division_Code_Approval_Reject_Reason__c = rejectionReasons.get(accId)));
            }
            if (!accountsToUpdate.isEmpty()) {
                update accountsToUpdate;
            }
        }
    }
}