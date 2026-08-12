public class RoundRobinAssignmentService {
    
    public static Void getNextAssignee(List<Id> leadId) {
        try {
            Assignment_Group__c assignGroup = [SELECT Id, Name, Last_Allocated_RRID__c FROM Assignment_Group__c WHERE Name = : 'FTC Assignment' LIMIT 1];
            List<Assignment_Group_Member__c> members = [SELECT Id, Assignment_Id__c, Active__c, Group_Member__c FROM Assignment_Group_Member__c WHERE Assignment_Group__c = :assignGroup.Id AND Active__c = TRUE ORDER BY Assignment_Id__c];
            Lead lead = [Select Id, OwnerId, name From Lead Where Id IN :leadId Limit 1];
            if (members.isEmpty()) {
                return ; 
            }
            Decimal lastAssignedId = assignGroup.Last_Allocated_RRID__c;
            Assignment_Group_Member__c nextAssignee;
            if (lastAssignedId == null) {  
                nextAssignee = members[0];
            } else {
                Integer nextIndex = 0;
                for (Integer i = 0; i < members.size(); i++) {
                    if (members[i].Assignment_Id__c == lastAssignedId) {
                        nextIndex = i + 1;
                        break;
                    }
                }
                if (nextIndex >= members.size()) {
                    nextIndex = 0;
                }
                nextAssignee = members[nextIndex];
            }
            assignGroup.Last_Allocated_RRID__c = nextAssignee.Assignment_Id__c;
            update assignGroup;
            lead.OwnerId = nextAssignee.Group_Member__c;
            update lead;
            System.debug('OwnerId'  +lead.OwnerId);
           sendEmailAndNotification(leadId);
         //   return nextAssignee.Group_Member__c;
        } catch (Exception e) {
            System.debug('ERROR in RoundRobinAssignmentService.getNextAssignee(): ' + e.getMessage() + ' at line ' + e.getLineNumber());
           // return null;
        }

    }
    
    
    

    public static void sendEmailAndNotification(List<Id> leadId) {
        try {
            // List<Lead> leadToUpdate = new List<Lead>();
            OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
            List<Lead> ldList = [
                SELECT Id, Name, OwnerId, Owner.Email, Owner.Name 
                FROM Lead 
                WHERE Id IN :leadId 
            ];
            EmailTemplate template = [
                SELECT Id, HtmlValue, Subject 
                FROM EmailTemplate 
                WHERE DeveloperName = 'FTC' 
                LIMIT 1
            ];
            CustomNotificationType notificationType = [SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'FTC' LIMIT 1];
            List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
            for(Lead ld : ldList) {
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                
                String instanceUrl = System.Label.Instance_URL;



                String htmlBody = template.HtmlValue
                    .replace('{{!Lead.OwnerFullName}}', ld.Owner.Name != null ? ld.Owner.Name : '')
                    .replace('{!Lead.Name}', ld.Name != null ? ld.Name : '')
                    .replace('{!$Label.Instance_URL}', instanceUrl)
                    .replace('{!Lead.Id}', ld.Id != null ? ld.Id : '');
                mail.setToAddresses(new List<String> { ld.Owner.Email });
                mail.setTemplateId(template.Id);
                mail.setHtmlBody(htmlBody);
                mail.setOrgWideEmailAddressId(oweaList[0].Id);
                mail.setSaveAsActivity(false);
                mail.setWhatId(ld.Id);
                System.debug('mail==>'+mail);
                emails.add(mail);
                
                Messaging.CustomNotification notification = new Messaging.CustomNotification();
                notification.setTitle('Lead Assigned');
                notification.setBody('New Lead "' + ld.Name + '" has been assigned to you');
                notification.setNotificationTypeId(notificationType.Id);
                notification.setTargetId(ld.Id); 
                notification.send(new Set<String>{ld.Owner.Id});
                System.debug('leadList----' +ldList); 

                // Lead lead = new Lead(Id = ld.Id);
                // lead.Sales_Response__c = 'Requested';
                // leadToUpdate.add(lead);

            }
            
            if (!emails.isEmpty()) {
                System.debug('Sending ' + emails.size() + ' emails.');
                Messaging.sendEmail(emails);
                // if(!leadToUpdate.isEmpty()){
                //     update leadToUpdate;
                // }
            } else {
                System.debug('No emails to send.');
            }
        }
             catch (Exception e) {
            System.debug('Error in sendEmailAndNotification: ' + e.getMessage());
        }
    }
}