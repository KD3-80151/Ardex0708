public with sharing class SchedulerInsightsController  {
    
    @AuraEnabled(cacheable=true)
    public static beatData getTableData(String selectedMonth) {
        System.debug('selectedMonth ===> ' + selectedMonth);
        beatData wrp = new beatData();
        try {
            if(String.isNotBlank(selectedMonth)){
                String[] parts = selectedMonth.split('-');
                String beatYear = parts[0].trim();
                String beatMonth = String.valueOf(Integer.valueOf(parts[1].trim())); 
                System.debug('month ===> ' + beatMonth + ' year ===> ' + beatYear);

                String currUser = UserInfo.getName();
                System.debug('currUser --> ' + currUser);
                List<Visit__c> visitList = [SELECT Id,Name,Visit_Status__c,Visit_Type__c,Travelled_Distance__c,Visit_Date_Time__c,Sales_User__r.Name, Sample_Demo__r.Name, Project__r.Name, Account__r.Name, Opportunity__r.Name, Lead__r.Name, Case__r.Contact.Name, Case__r.Project__r.Name, Case__r.Account.Name, Case__r.SuppliedName from Visit__c WHERE Weekly_Beat_Plan__r.Monthly_Beat_Plan__r.Year__c =: beatYear AND Weekly_Beat_Plan__r.Monthly_Beat_Plan__r.Month__c =: beatMonth AND OwnerId = :UserInfo.getUserId() ];
                System.debug('visitList ===> ' + visitList);
                List<Opportunity> oppList = [ SELECT Id, Name, StageName, CloseDate, OwnerId, Type, Account.Name,Amount FROM Opportunity WHERE OwnerId = :UserInfo.getUserId() ORDER BY CloseDate ASC];
                List<Task> taskList=[select Id,Status,Subject,ActivityDate,What.Name,Who.Name from Task  where WhatId IN:new Map<Id,Visit__c>(visitList).keySet() AND WhatId!=null];

                System.debug('oppList ===> ' + oppList);
                wrp.currUser = currUser;
                wrp.oppList = oppList.isEmpty() ? null : oppList;
                wrp.visitList = visitList.isEmpty() ? null : visitList;
                wrp.taskList=taskList.isEmpty()?null:taskList;
            }
        } catch (Exception e) {
            System.debug('e.getMessage() => ' + e.getMessage() + 'line number => ' + e.getLineNumber());
        }
        return wrp;
    }

    public class beatData{
        @AuraEnabled public List<Visit__c> visitList{get;set;}
        @AuraEnabled public Monthly_Beat_Plan__c currentMonthlyBeatPlan{get;set;}
        @AuraEnabled public List<Opportunity> oppList{get;set;}
        @AuraEnabled public List<Task> taskList{get;set;}
        @AuraEnabled public String currUser;
    }
    
}