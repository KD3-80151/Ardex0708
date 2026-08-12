public without sharing class ChangeJourneyStatusController {
    @AuraEnabled
    public static Lead getLeadData(String leadId){
        try{
            List<Lead> ldList = [SELECT Id,Status from Lead WHERE Id =: leadId LIMIT 1];
            return ldList.isEmpty() ? null : ldList[0];
        }catch(Exception e){
            System.debug('Error ===> '+e.getMessage()+' at line number ===> '+e.getLineNumber());
            return null;
        }
    }

    @AuraEnabled
    public static String saveChanges(Lead record) {
        System.debug('record===>'+record);
        try{
            update record;
            if(record.Status == 'Connected'){
                List<Task> task = [SELECT Id,Subject, Status, WhatId FROM Task WHERE WhoId = : record.Id AND Subject= 'Take Follow Up' AND Status = 'Open' LIMIT 1];
                System.debug('task==>'+task);
                if(!task.isEmpty()) {
                    for(Task t : task) {
                        t.Status = 'Completed';
                    }
                    update task;
                }
            }
            return 'Success';
        } catch(Exception e) {
            System.debug('Error ===> '+e.getMessage()+' at line number ===> '+e.getLineNumber());
            return 'Error ===> '+e.getMessage()+' at line number ===> '+e.getLineNumber();
        }
    }
}