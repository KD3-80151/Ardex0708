global class LeadNotModifiedEscalationBatch implements Database.Batchable<SObject> {

    global Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, SQL_Accepted_Date_Time__c, LastModifiedDate, OwnerId, Name FROM Lead WHERE SQL_Not_Modified_Escalation__c = false AND SQL_Accepted_Date_Time__c != null
        ]);
    }

    global void execute(Database.BatchableContext bc, List<Lead> scope) {
        OrgWideEmailAddress owea = [SELECT Id FROM OrgWideEmailAddress LIMIT 1];
        EmailTemplate template = [SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'LeadNotModifiedEscalation' LIMIT 1];
        CustomNotificationType notificationType = [SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'FTC' LIMIT 1];
        
         if (owea == null || template == null || notificationType == null) {
            System.debug('Required OrgWideEmailAddress, EmailTemplate or CustomNotificationType record not found. Aborting execution.');
            return;
        }
        
        Set<Id> ownerIds = new Set<Id>();
        for (Lead ld : scope) {
            ownerIds.add(ld.OwnerId);
        }
        System.debug('ownerIds :: '+ ownerIds);
        Map<Id, User> ownersMap = new Map<Id, User>([SELECT Id, ManagerId, Email, Name FROM User WHERE Id IN :ownerIds]);
        System.debug('ownersMap :: '+ ownersMap);
        Set<Id> managerIds = new Set<Id>();
        for (User owner : ownersMap.values()) {
            if (owner.ManagerId != null) {
                managerIds.add(owner.ManagerId);
            }
        }
        system.debug('managerIds :: '+ managerIds);
        Map<Id, User> managersMap = new Map<Id, User>([SELECT Id, Email, Name FROM User WHERE Id IN :managerIds]);
        System.debug('managersMap :: '+ managersMap);
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        List<Lead> leadsToUpdate = new List<Lead>();

        for (Lead ld : scope) {
            User owner = ownersMap.get(ld.OwnerId);
            if (owner == null) continue;
            User manager = owner.ManagerId != null ? managersMap.get(owner.ManagerId) : null;
            if (manager == null) continue;

            if (ld.LastModifiedDate == ld.SQL_Accepted_Date_Time__c) {
                Long diffHours = (System.now().getTime() - ld.SQL_Accepted_Date_Time__c.getTime()) / (1000 * 60 * 60);
                System.debug('diffHours :: '+ diffHours);
                if (diffHours > 24) {
                    Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                    String htmlBody = template.HtmlValue
                        .replace('{!Lead.Name}', ld.Name != null ? ld.Name : '')
                        .replace('{!Lead.Id}', ld.Id != null ? ld.Id : '');
                    mail.setToAddresses(new List<String>{manager.Email});
                    mail.setTemplateId(template.Id);
                    mail.setHtmlBody(htmlBody);
                    mail.setOrgWideEmailAddressId(owea.Id);
                    mail.setSaveAsActivity(true);
                    mail.setWhatId(ld.Id);
                    emails.add(mail);

                    Messaging.CustomNotification notification = new Messaging.CustomNotification();
                    notification.setTitle('Lead Escalation');
                    notification.setBody('Lead "' + ld.Name + '" has not been modified for 24 hours since SQL Accepted Date.');
                    notification.setNotificationTypeId(notificationType.Id);
                    notification.setTargetId(ld.Id);
                    notification.send(new Set<String>{manager.Id});

                    ld.SQL_Not_Modified_Escalation__c = true;
                    leadsToUpdate.add(ld);
                }
            }
        }
        system.debug('emails :: '+ emails);
        system.debug('leadsToUpdate :: '+ leadsToUpdate);
        if (!emails.isEmpty()) {
            Messaging.sendEmail(emails);
        }
        if (!leadsToUpdate.isEmpty()) {
            update leadsToUpdate;
        }
    }

    global void finish(Database.BatchableContext bc) {
        System.debug('Batch Executed');
    }
}