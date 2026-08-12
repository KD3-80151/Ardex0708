public with sharing class EstimateApprovalHandler {
   // @InvocableMethod(label='Submit Quote for Approval' description='Submits Quote for approval and sends notifications')
    @AuraEnabled(cacheable=true)
   public static void submitForApproval(List<Id> quoteIds) {
        System.debug('quoteIds ---> ' + quoteIds);
        if (quoteIds == null || quoteIds.isEmpty()) return;

        List<Quote> quotes = [SELECT Id, Name, OwnerId FROM Quote WHERE Id IN :quoteIds];
        System.debug('quotes ---> ' + quotes);
        if (quotes.isEmpty()) return;

        Set<Id> ownerIds = new Set<Id>();
        for (Quote q : quotes) {
            if (q.OwnerId != null) ownerIds.add(q.OwnerId);
        }
        system.debug('ownerIds ---> ' + ownerIds);
        if (ownerIds.isEmpty()) return;

        Map<Id, User> ownerMap = new Map<Id, User>([
            SELECT Id, Name, ManagerId FROM User WHERE Id IN :ownerIds
        ]);
        system.debug('ownerMap ---> ' + ownerMap);
        List<Approval.ProcessSubmitRequest> requests = new List<Approval.ProcessSubmitRequest>();
        for (Quote q : quotes) {
            User owner = ownerMap.get(q.OwnerId);
            if (owner == null || owner.ManagerId == null) continue;

            Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
            req.setObjectId(q.Id);
            req.setProcessDefinitionNameOrId('Estimate_Approval_Process');
            req.setComments('Auto-submitted for approval since Expiration Date > 6 months');
            req.setNextApproverIds(new Id[] { owner.ManagerId });
            requests.add(req);
        }

        if (requests.isEmpty()) return;

        system.debug('requests ---> ' + requests);
        List<Id> approvedQuoteIds = new List<Id>();

        for (Approval.ProcessSubmitRequest req : requests) {
            Approval.ProcessResult result = Approval.process(req);
            if (result.isSuccess()) {
                approvedQuoteIds.add(req.getObjectId());
            }
        }

        if (!approvedQuoteIds.isEmpty()) {
            sendEmailAndNotification(approvedQuoteIds);
        }
    }

    public static void sendEmailAndNotification(List<Id> quoteIds) {
        if (quoteIds == null || quoteIds.isEmpty()) return;

        OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
        system.debug('oweaList ---> ' + oweaList);
        List<Quote> quoteList = [SELECT Id, Name, OwnerId FROM Quote WHERE Id IN :quoteIds];
        system.debug('quoteList ---> ' + quoteList);
        if (quoteList.isEmpty()) return;

        Set<Id> ownerIds = new Set<Id>();
        for (Quote q : quoteList) {
            if (q.OwnerId != null) ownerIds.add(q.OwnerId);
        }
        if (ownerIds.isEmpty()) return;
        system.debug('ownerIds ---> ' + ownerIds);
        Map<Id, User> ownerMap = new Map<Id, User>([
            SELECT Id, Name, ManagerId, Manager.Name, Manager.Email FROM User WHERE Id IN :ownerIds
        ]);
        system.debug('ownerMap ---> ' + ownerMap);
        EmailTemplate template = [SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE Name = 'Estimate Expiry Email Template' LIMIT 1];
        if (template == null) {
            System.debug('Email Template "Estimate Expiry Email Template" not found');
            return; 
        }
        CustomNotificationType notificationType = [SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'FTC' LIMIT 1];
         if (notificationType == null) {
            return; 
        }
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        system.debug('template ---> ' + template);
        system.debug('notificationType ---> ' + notificationType);
        for (Quote q : quoteList) {
            User owner = ownerMap.get(q.OwnerId);
            if (owner == null || owner.ManagerId == null || String.isBlank(owner.Manager.Email)) continue;

            String instanceUrl = URL.getOrgDomainUrl().toExternalForm();

            String htmlBody = template.HtmlValue
                .replace('{!Quote.Name}', q.Name != null ? q.Name : '')
                .replace('{!Quote.OwnerFullName}', owner.Name != null ? owner.Name : '')
                .replace('{!Quote.Link}', instanceUrl + '/' + q.Id);
               
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setToAddresses(new String[] { owner.Manager.Email });
            mail.setHtmlBody(htmlBody);
            mail.setSubject(template.Subject);
            mail.setOrgWideEmailAddressId(oweaList.isEmpty() ? null : oweaList[0].Id);
            mail.setSaveAsActivity(true);
            mail.setWhatId(q.Id);
            emails.add(mail);

            Messaging.CustomNotification notificationToManager = new Messaging.CustomNotification();
            notificationToManager.setTitle('Approval Needed for Estimate ' + q.Name);
            notificationToManager.setBody('Need approval for the estimation having expiration date more than 6 months.');
            notificationToManager.setNotificationTypeId(notificationType.Id);
            notificationToManager.setTargetId(q.Id);
            notificationToManager.send(new Set<String>{ owner.ManagerId });
        }
        system.debug('emails ---> ' + emails);
        try {
            if (!emails.isEmpty()) {
                Messaging.sendEmail(emails);
            }
        } catch (Exception e) {
            System.debug('Failed to send email: ' + e.getMessage());
        }

    }
}