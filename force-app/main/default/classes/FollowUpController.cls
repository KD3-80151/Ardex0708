/**
* @File Name : createFollowUpTask.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : May 14, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | May 14, 2025 |   | Initial Version
**/
public with sharing class FollowUpController {
    @AuraEnabled
    public static String createFollowUpTask(Id leadId, Date dueDate, String followUpLabel,String comments) {
        System.debug('leadId ====> ' + leadId);
        System.debug('dueDate ====> ' + dueDate);
        System.debug('followUpLabel ====> ' + followUpLabel);

        try {
            if (dueDate == null || String.isBlank(followUpLabel) || leadId == null) {
                System.debug('Missing required fields');
                return 'Missing required fields';
            }

           // Date parsedDate = Date.valueOf(dueDate);

            Task t = new Task();
            t.Subject = followUpLabel;
            //t.ActivityDate = parsedDate;
            t.WhoId = leadId;
            t.ActivityDate = dueDate;
            t.description = comments != null ? comments : '';

            insert t;
            System.debug('Task====>'+t);
             
            Lead lead = [SELECT Id, Next_Contact_Date__c FROM Lead WHERE Id = :leadId LIMIT 1];
            lead.Next_Contact_Date__c = dueDate;
            update lead;
            System.debug('lead====>'+lead);

            
            return 'Success';
        } catch (Exception e) {
            System.debug('Error at LineNumber ====> ' + e.getLineNumber() + ' Error Message ====> ' + e.getMessage());
            return 'Error: ' + e.getMessage();
        }
    }
     @AuraEnabled
    public static String createFollowUpTaskOnOppAndQuote(Id recId, Date dueDate, String followUpLabel,String comments) {
        System.debug('record ====> ' + recId);
        System.debug('dueDate ====> ' + dueDate);
        System.debug('followUpLabel ====> ' + followUpLabel);

        try {
            if (dueDate == null || String.isBlank(followUpLabel) || recId == null) {
                System.debug('Missing required fields');
                return 'Missing required fields';
            }

           // Date parsedDate = Date.valueOf(dueDate);

            Task t = new Task();
            t.Subject = followUpLabel;
            //t.ActivityDate = parsedDate;
            t.WhatId = recId;
            t.ActivityDate = dueDate;
            t.description = comments != null ? comments : '';

            insert t;
            System.debug('Task====>'+t);

            String objType=recId.getSObjectType().getDescribe().getName();
            System.debug('objType====>'+objType);             
            String query  = 'SELECT Id, Next_Contact_Date__c FROM' +objType+ 'WHERE Id = :'+recId+'LIMIT 1';
            Sobject obj = Database.query(query);

            obj.put('Next_Contact_Date__c', dueDate);
            update obj;
            System.debug('obj====>'+obj);
            

            
            return 'Success';
        } catch (Exception e) {
            System.debug('Error at LineNumber ====> ' + e.getLineNumber() + ' Error Message ====> ' + e.getMessage());
            return 'Error: ' + e.getMessage();
        }
    }
}