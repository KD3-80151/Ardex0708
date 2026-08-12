/**
 * @File Name          : leadController.cls
 * @Description        :
 * @Author             :
 * @Last Modified By   :
 * @Last Modified On   : May 13, 2025
 * @Modification Log   :
 *==============================================================================
 * Ver | Date          | Author | Modification
 *==============================================================================
 * 1.0 | May 12, 2025  |        | Initial Version
 * 1.1 | May 13, 2025  |        | Added createManagerTask for Channel Partner Not Interested flow
 * 1.2 | May 13, 2025  |        | Added handleManagerNotInterested — Follow Up saves date, others go to Lost
 **/

public without sharing class leadController {

    // ─────────────────────────────────────────────────────────────────────────
    // Existing Methods
    // ─────────────────────────────────────────────────────────────────────────

    @AuraEnabled(cacheable=true)
    public static List<Lead> queryLead(Id recordId) {
        List<Lead> leadRec = [
            SELECT Id, Company, Customer_type__c, Business_Unit__c, Proposed_division_code__c
            FROM Lead
            WHERE Id = :recordId
            LIMIT 1
        ];
        return leadRec;
    }

    public class LeadContactWrapper {
        @AuraEnabled public List<Lead>    leads    { get; set; }
        @AuraEnabled public List<Contact> contacts { get; set; }
    }

    // @AuraEnabled
    // public static String markAsInterested(Id leadId) { ... }  // kept commented as in original

     // @AuraEnabled
    // public static String markAsInterested(Id leadId) {
    //     System.debug('leadId==>'+leadId);
    //     List<Lead> lead = [SELECT Id,Name,Status,OwnerId,Business_Unit__c,LastName,Address,PostalCode FROM Lead WHERE Id = :leadId LIMIT 1];
    //     Id mqlLeadRTId = Schema.SObjectType.Lead.getRecordTypeInfosByDeveloperName().get('MQL').getRecordTypeId();
    //     EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'SQL_Assignment_Email' LIMIT 1];
    //     OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
    //     System.debug('oweaList==>'+oweaList);
    //     List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
    //     CustomNotificationType notifType = [SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'Lead_Sales_Assignment' LIMIT 1];
    //     if(!lead.isEmpty()){
	// 		// Map<Id, Id> newOwnerMapping = TerritoryAssignmentUtility.getLeadOwnerBasisPincode(lead);
    //         // if (newOwnerMapping == null || newOwnerMapping.isEmpty()) {
    //         //     ProcessExceptionHandler.logException('leadController.markAsInterested','No Sales User Present','No Sales user present for this Lead' + lead[0].Id,lead[0].Id);
    //         //     return 'No Sales Person Found for the given pincode';
    //         // }
    //         // lead[0].Status = 'Interested';
    //         // lead[0].Previous_MQL_Owner__c = lead[0].OwnerId;
    //         // lead[0].OwnerId = newOwnerMapping.get(lead[0].Id);
    //         // update lead[0];
    //         // UtilityClass.shareLeadWithUser(lead[0].Id, lead[0].Previous_MQL_Owner__c, 'Read');




    //         // List<User> newOwners = [SELECT Id, Email FROM User WHERE Id IN :newOwnerMapping.values()];
    //         // Map<String, User> usrIdXusrMap = new Map<String, User> ();
    //         // for(User nu : newOwners){
    //         //     usrIdXusrMap.put(nu.Id, nu);
    //         // }
    //         // System.debug('usrIdXusrMap==>'+usrIdXusrMap);
    //         // System.debug('newOwnerMapping==>'+newOwnerMapping);
    //         // for(Lead ld : lead) {
    //         //     Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
    //         //     mail.setTemplateId(template.Id);
    //         //     mail.setTargetObjectId(newOwnerMapping.get(ld.Id));
    //         //     mail.setWhatId(ld.Id);
    //         //     mail.setSaveAsActivity(false);
    //         //     mail.setOrgWideEmailAddressId(oweaList[0].Id);
    //         //     emails.add(mail);
                
    //         //     System.debug('emails==>'+emails);
    //         //     Set<String> recepientIds = new Set<String>();
    //         //     recepientIds.add(newOwnerMapping.get(ld.Id));
    //         //     Messaging.CustomNotification notification = new Messaging.CustomNotification();
    //         //     notification.setTitle('Approval required for Lead: ' + ld.Name);
    //         //     notification.setBody('Review the details of the lead record and approve or reject it.');
    //         //     notification.setNotificationTypeId(notifType.Id);
    //         //     notification.setTargetId(ld.Id);
    //         //     notification.send(recepientIds);
    //         // }
    //         // if (!emails.isEmpty()) {
    //         //     System.debug('Sending ' + emails.size() + ' emails.');
    //         //     Messaging.sendEmail(emails);
    //         // } else {
    //         //     System.debug('No emails to send.');
    //         // }
    //         return 'success';
    //     }
    //     return 'No Lead Record Found..';
    // }

    public static void createVisitForJourney(List<String> leadIds) {
        try {
            System.debug('leadIds ---> ' + leadIds);
            List<Lead> leadList = [
                SELECT Id, Name, OwnerId, Street, City, State, PostalCode, Country
                FROM Lead
                WHERE Id IN :leadIds
            ];
            List<Visit__c> visitListToInsert = new List<Visit__c>();
            List<Task>     taskListToInsert  = new List<Task>();

            if (!leadList.isEmpty()) {
                Map<String, String> stateCodeMap   = new Map<String, String>();
                Map<String, String> countryCodeMap = new Map<String, String>();
                List<String>        stateCodeList  = new List<String>();
                List<String>        countryCodeList = new List<String>();

                Schema.DescribeFieldResult F1 = Visit__c.Visit_Address__CountryCode__s.getDescribe();
                List<Schema.PicklistEntry> P1 = F1.getPicklistValues();
                for (Schema.PicklistEntry p : P1) {
                    countryCodeList.add(p.getValue());
                    if (!countryCodeMap.containsKey(p.getLabel())) {
                        countryCodeMap.put(p.getLabel(), p.getValue());
                    }
                }

                Schema.DescribeFieldResult F2 = Visit__c.Visit_Address__StateCode__s.getDescribe();
                List<Schema.PicklistEntry> P2 = F2.getPicklistValues();
                for (Schema.PicklistEntry p : P2) {
                    stateCodeList.add(p.getValue());
                    if (!stateCodeMap.containsKey(p.getLabel())) {
                        stateCodeMap.put(p.getLabel(), p.getValue());
                    }
                }

                for (Lead lead : leadList) {
                    Visit__c visit = new Visit__c();
                    visit.Lead__c               = lead.Id;
                    visit.Visit_Created_From__c = 'Automation';
                    visit.Visit_Date_Time__c    = System.now().addDays(1);
                    visit.Visit_Type__c         = 'Others';
                    visit.OwnerId               = lead.OwnerId;
                    visit.Visit_Address__Street__s      = lead.Street     != null ? lead.Street : '';
                    visit.Visit_Address__City__s        = lead.City       != null ? lead.City   : '';
                    visit.Visit_Address__StateCode__s   = lead.State      != null
                        ? (stateCodeMap.containsKey(lead.State)   ? stateCodeMap.get(lead.State)   : (stateCodeList.contains(lead.State)   ? lead.State   : ''))
                        : '';
                    visit.Visit_Address__PostalCode__s  = lead.PostalCode != null ? lead.PostalCode : '';
                    visit.Visit_Address__CountryCode__s = lead.Country    != null
                        ? (countryCodeMap.containsKey(lead.Country) ? countryCodeMap.get(lead.Country) : (countryCodeList.contains(lead.Country) ? lead.Country : ''))
                        : '';
                    visitListToInsert.add(visit);

                    Task task         = new Task();
                    task.Subject      = 'Visit Created';
                    task.WhoId        = lead.Id;
                    task.OwnerId      = lead.OwnerId;
                    task.ActivityDate = System.today().addDays(1);
                    taskListToInsert.add(task);
                }

                if (!visitListToInsert.isEmpty()) { insert visitListToInsert; }
                if (!taskListToInsert.isEmpty())  { insert taskListToInsert;  }
            }
        } catch (Exception e) {
            System.debug('ERROR :: ' + e.getMessage() + ' AT LINE NUMBER :: ' + e.getLineNumber());
        }
    }

    @AuraEnabled(cacheable=true)
    public static Lead getLeadDetails(Id recordId) {
        if (recordId == null) {
            throw new AuraHandledException('Record Id cannot be null');
        }
        return [
            SELECT Id, Not_Interested_Reason__c, Rejection_Reason__c, RecordTypeId, RecordType.Name
            FROM Lead
            WHERE Id = :recordId
            LIMIT 1
        ];
    }

    // ─────────────────────────────────────────────────────────────────────────
    // createManagerTask
    // Called when: Channel Partner lead, Owner = logged-in sales person
    // Action: Creates Task + Bell Notification for the Manager
    // ─────────────────────────────────────────────────────────────────────────

    @AuraEnabled
    public static void createManagerTask(Id leadId, String ownerName) {
        // Step 1: Query Lead
        List<Lead> leads = [
            SELECT Id, Name, OwnerId
            FROM Lead
            WHERE Id = :leadId
            LIMIT 1
        ];

        if (leads.isEmpty()) {
            throw new AuraHandledException('Lead record not found for Id: ' + leadId);
        }

        Lead lead = leads[0];

        // Step 2: Query Owner's User record to get ManagerId
        // (Owner.ManagerId cannot be traversed via Lead's polymorphic Name relationship)
        List<User> owners = [
            SELECT Id, Name, ManagerId, Manager.Name
            FROM User
            WHERE Id = :lead.OwnerId
            LIMIT 1
        ];

        if (owners.isEmpty()) {
            throw new AuraHandledException('Owner User record not found for Lead.');
        }

        User owner = owners[0];

        if (owner.ManagerId == null) {
            throw new AuraHandledException(
                'No manager is configured for the Lead Owner "' + owner.Name +
                '". Please contact your Salesforce Administrator.'
            );
        }

        // Step 3: Create Task for Manager
        Task managerTask         = new Task();
        managerTask.Subject      = 'Not Interested Request – Action Required';
        managerTask.Description  =
            'Sales Person (' + owner.Name + ') has requested to mark "Not Interested" ' +
            'for the Lead: ' + lead.Name + 
            'Please review and take appropriate action.';
        managerTask.OwnerId      = owner.ManagerId;
        managerTask.WhoId        = lead.Id;
        managerTask.Status       = 'Not Started';
        managerTask.Priority     = 'High';
        managerTask.ActivityDate = Date.today();

        try {
            insert managerTask;
            System.debug('Manager Task created. TaskId: ' + managerTask.Id);
        } catch (DmlException dmlEx) {
            throw new AuraHandledException('Failed to create manager task: ' + dmlEx.getMessage());
        }

        // Step 4: Send Bell Notification (non-blocking)
        sendBellNotificationToManager(owner.ManagerId, owner.Name, lead.Id, lead.Name);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // handleManagerNotInterested  ← NEW
    // Called when: Manager clicks "Not Interested" on a Channel Partner lead
    //
    // reason = 'Follow Up'  → save Not_interested_follow_up_date__c, no Lost
    // reason = anything else → update Lead Status = 'Lost' + save reason
    // ─────────────────────────────────────────────────────────────────────────

    @AuraEnabled
    public static void handleManagerNotInterested(
        Id     leadId,
        String reason,
        String followUpDate,
        String comments
    ) {
        if (leadId == null) {
            throw new AuraHandledException('Lead Id cannot be null.');
        }
        if (String.isBlank(reason)) {
            throw new AuraHandledException('Reason cannot be blank.');
        }

        // Query the Lead
        List<Lead> leads = [
            SELECT Id, Status, Not_Interested_Reason__c, Not_interested_follow_up_date__c
            FROM Lead
            WHERE Id = :leadId
            LIMIT 1
        ];

        if (leads.isEmpty()) {
            throw new AuraHandledException('Lead not found for Id: ' + leadId);
        }

        Lead lead = leads[0];

        System.debug('Reason-----> '+reason);

        if (reason == 'Follow Up') {
            // ── Follow Up path ─────────────────────────────────────────────
            // Save the follow up date on the Lead — do NOT change status to Lost
            if (String.isBlank(followUpDate)) {
                throw new AuraHandledException('Follow Up date is required when reason is Follow Up.');
            }

            lead.Not_interested_follow_up_date__c = Date.valueOf(followUpDate);
            lead.Not_Interested_Reason__c          = reason;
        } else {
            System.debug('Inside else of follow up ');
            // ── All other reasons → move Lead to Lost ─────────────────────
            lead.Status                   = 'Lost';
            lead.Not_Interested_Reason__c = reason;
        }

        try {
            update lead;
            System.debug('Lead status after update ===> '+ lead.Status);
            System.debug('Lead updated successfully. LeadId: ' + lead.Id + ' | Reason: ' + reason);
        } catch (DmlException dmlEx) {
            throw new AuraHandledException('Failed to update Lead: ' + dmlEx.getMessage());
        }

        // Create a Task to log the manager's decision (for both paths)
        if (String.isNotBlank(comments)) {
            Task logTask         = new Task();
            logTask.Subject      = 'Manager Decision: ' + reason;
            logTask.Description  = comments;
            logTask.WhoId        = leadId;
            logTask.OwnerId      = UserInfo.getUserId();
            logTask.Status       = 'Open';
            logTask.Priority     = 'Normal';
            logTask.ActivityDate = Date.valueOf(followUpDate);

            try {
                insert logTask;
            } catch (DmlException dmlEx) {
                // Non-blocking — don't fail the whole operation for a comment task
                System.debug('WARNING: Could not insert comment task: ' + dmlEx.getMessage());
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // sendBellNotificationToManager  (private helper)
    // Non-blocking — failure won't roll back the Task insert
    // ─────────────────────────────────────────────────────────────────────────

   private static void sendBellNotificationToManager(
    Id    managerId,
    String ownerName,
    Id    leadId,
    String leadName
) {
    try {
        // Updated to use 'General_Notification'
        List<CustomNotificationType> notifTypes = [
            SELECT Id
            FROM CustomNotificationType
            WHERE DeveloperName = 'General_Notification'
            LIMIT 1
        ];

        if (notifTypes.isEmpty()) {
            System.debug('ERROR: CustomNotificationType "General_Notification" not found. Please verify the API Name in Setup.');
            return;
        }

        Messaging.CustomNotification notification = new Messaging.CustomNotification();
        notification.setTitle('Not Interested Request – Review Required');
        notification.setBody(
            'Sales Person (' + ownerName + ') has requested to mark Lead "' +
            leadName + '" as Not Interested. Please review and take action.'
        );
        notification.setNotificationTypeId(notifTypes[0].Id);
        notification.setTargetId(leadId);

        Set<String> recipientIds = new Set<String>{ (String) managerId };
        notification.send(recipientIds);

        System.debug('Bell notification sent to Manager Id: ' + managerId);

    } catch (Exception e) {
        System.debug('ERROR: Bell notification failed. Error: ' + e.getMessage());
    }
}
}