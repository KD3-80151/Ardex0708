public class AccountTriggerHandler {
    /*Generates unique Customer and Shipping Reference IDs for Account records using the current date, time, random letters, and random numbers.*/
       public static void generateAddress(List<Account> records) {

        for (Account addr : records) {

            Datetime nowDT = System.now();

            String datePart =
                nowDT.year() + '-' +
                leftPad(String.valueOf(nowDT.month()), 2, '0') + '-' +
                leftPad(String.valueOf(nowDT.day()), 2, '0');

            String timePart =
                 leftPad(String.valueOf(nowDT.hour()), 2, '0') +
                 leftPad(String.valueOf(nowDT.minute()), 2, '0') +
                 leftPad(String.valueOf(nowDT.second()), 2, '0');

            String chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
            String randomLetters = '';

            for (Integer i = 0; i < 2; i++) {
                Integer idx = Math.mod(Math.abs(Crypto.getRandomInteger()), chars.length());
                randomLetters += chars.substring(idx, idx + 1);
            }

            Integer randomNum = Math.mod(Math.abs(Crypto.getRandomInteger()), 100);
            String randomDigits =  leftPad(String.valueOf(randomNum), 2, '0');

            // if (addr.Customer_SF_Reference_Id__c != null){
                addr.Customer_SF_Reference_Id__c =
                'BA-' + datePart + '-' + timePart + '-' + randomLetters + randomDigits;
            // }
            
                // if (addr.Shipping_Customer_SF_Reference_Id__c != null){
                    addr.Shipping_Customer_SF_Reference_Id__c = 'SA-' + datePart + '-' + timePart + '-' + randomLetters + randomDigits;
                // }
        }
    }
    private static String leftPad(String input, Integer length, String padChar) {
    while (input.length() < length) {
        input = padChar + input;
    }
    return input;
}
    public static void handleAfterUpdate(List<Account> newList, Map<Id, Account> oldMap) {
        
        System.debug('newList==>'+newList);
        System.debug('oldMap==>'+oldMap);
        
        Set<Id> rejectedAccIds = new Set<Id>();
        Set<Id> updatedAccountIds = new Set<Id>();
        Map<Id, Id> accountToSupervisorMap = new Map<Id, Id>();

        Set<Id> approvedAccountIds = new Set<Id>();
        Map<Id, Account> approvedAccountMap = new Map<Id, Account>();

        for (Account acc : newList) {
            Account oldAcc = oldMap.get(acc.Id);
            if (acc.Supervisor__c != oldAcc.Supervisor__c) {
                updatedAccountIds.add(acc.Id);
                accountToSupervisorMap.put(acc.Id, acc.Supervisor__c);
            }
            system.debug('acc ===> ' + acc.Division_Code_Approval_Status__c);
            Account oldAcco = oldMap.get(acc.Id);
            if (acc.Division_Code_Approval_Status__c == 'Rejected' && oldAcco.Division_Code_Approval_Status__c != 'Rejected') {
                rejectedAccIds.add(acc.Id);
            }

            if (acc.Division_Code_Approval_Status__c == 'Approved' && oldAcc.Division_Code_Approval_Status__c != 'Approved') {
                approvedAccountIds.add(acc.Id);
                approvedAccountMap.put(acc.Id, acc);
            }
        }
        
        if (!updatedAccountIds.isEmpty()) {
            List<Opportunity> oppsToUpdate = [
                SELECT Id, AccountId, StageName, Supervisor__c
                FROM Opportunity
                WHERE AccountId IN :updatedAccountIds
                AND StageName NOT IN ('Closed Won', 'Closed Lost')
            ];

            for (Opportunity opp : oppsToUpdate) {
                opp.Supervisor__c = accountToSupervisorMap.get(opp.AccountId);
            }

            if (!oppsToUpdate.isEmpty()) {
                update oppsToUpdate;
            }
        }
        List<ProcessInstance> instanceList = [SELECT Id, TargetObjectId,(SELECT Id, StepStatus, Comments, CreatedDate FROM Steps WHERE StepStatus = 'Rejected' ORDER BY CreatedDate DESC LIMIT 1) FROM ProcessInstance WHERE TargetObjectId IN :rejectedAccIds ORDER BY CreatedDate ASC];
        Map<Id, String> accToRejectReason = new Map<Id, String>();
        if(!instanceList.isEmpty()){
            for (ProcessInstance pi : instanceList) {
                if (!pi.Steps.isEmpty()) {
                    ProcessInstanceStep step = pi.Steps[0];
                    accToRejectReason.put((Id)pi.TargetObjectId, step.Comments);
                    System.debug('Captured Rejection Reason for Account: ' + pi.TargetObjectId + ' => ' + step.Comments);
                }
            }
            List<Account> accountsToUpdate = new List<Account>();
            for (Id accId : accToRejectReason.keySet()) {
                Account acc = new Account(Id = accId);
                acc.Division_Code_Approval_Reject_Reason__c = accToRejectReason.get(accId);
                accountsToUpdate.add(acc);
            }
            if (!accountsToUpdate.isEmpty()) {
                update accountsToUpdate;
            }
        }   
        
        if (!approvedAccountIds.isEmpty()) {
            List<Task> relatedTasks = [
                SELECT Id, WhatId, Status, Requested_Division_Code__c 
                FROM Task 
                WHERE WhatId IN :approvedAccountIds 
                AND Subject = 'Review Requested Division Codes' 
                AND Status != 'Completed'
            ];
            
            List<Task> tasksToComplete = new List<Task>();

            for (Task t : relatedTasks) {
                Account acc = approvedAccountMap.get(t.WhatId);
                
                String accCodesStr = acc.Division_Code__c;
                String taskCodesStr = t.Requested_Division_Code__c;

                if (String.isBlank(taskCodesStr)) {
                    t.Status = 'Completed';
                    tasksToComplete.add(t);
                    continue;
                }

                Set<String> accountCodes = new Set<String>();
                if (String.isNotBlank(accCodesStr)) {
                    for(String s : accCodesStr.split(';')) {
                        accountCodes.add(s.trim());
                    }
                }
                
                Set<String> requestedCodes = new Set<String>();
                for(String s : taskCodesStr.split(';')) {
                    requestedCodes.add(s.trim());
                }
                
                if (!accountCodes.containsAll(requestedCodes)) {
                    String errorMessage = 'Cannot approve. The Account\'s Division Codes do not include all the requested codes. ';
                    errorMessage += 'Account Codes: ' + (accCodesStr == null ? 'None' : accCodesStr) + '. ';
                    errorMessage += 'Requested Codes: ' + taskCodesStr;
                    
                    acc.addError(errorMessage);
                } else {
                    t.Status = 'Completed';
                    tasksToComplete.add(t);
                }
            }
            if (!tasksToComplete.isEmpty()) {
                update tasksToComplete;
            }
        }
    }
    
    public static void handleBeforeInsert(List<Account> newAccounts) {
        for (Account acc : newAccounts) {
            acc.Division_Code_Approval_Status__c = 'Pending';
        }
    }


    public static void handleAfterInsert(List<Account> newAccounts) {
        List<Id> accIds = new List<Id>();
        for(Account acc : newAccounts) {
            accIds.add(acc.Id);
        }
        System.enqueueJob(new CreateOneDriveFoldersQueueable(accIds));
        // System.debug('newAccounts==>'+newAccounts);
        // Set<Id> channelPartnerAccountIds = new Set<Id>();
        // Map<Id, Account> accountMap = new Map<Id, Account>();
        // Set<Id> accountIds = new Map<Id, Account>(newAccounts).keySet();
        // List<Account> createdAccounts = [select Id,RecordType.Name,RecordTypeId from Account Where Id In:accountIds];
        // List<String> recordTypes=new List<String>();
        // for(Document_Master__c master:[select Id,Record_Type__c From Document_Master__c where Name like '%Account%']){
        //     recordTypes.add(master.Record_Type__c);
        // }
        // for (Account acc : createdAccounts) {
        //     System.debug('acc.RecordTypeId==>'+acc.RecordTypeId);
        //     System.debug('acc.RecordType.Name==>'+acc.RecordType.Name);
        //     if (acc.RecordTypeId != null && recordTypes.contains(acc.RecordType.Name)) {
        //         channelPartnerAccountIds.add(acc.Id);
        //         accountMap.put(acc.Id, acc);
        //     }
        // }
        // System.debug('channelPartnerAccountIds==>'+channelPartnerAccountIds);
        // if (channelPartnerAccountIds.isEmpty()) {
        //     return; 
        // }
        // if (!channelPartnerAccountIds.isEmpty()) {
        //     System.enqueueJob(new CreateOneDriveFoldersQueueable(new List<Id>(channelPartnerAccountIds)));
        // }
    }
}