public with sharing class Renewcontroller {

    @AuraEnabled(cacheable=true)
    public static Quote getRecordData(Id recordId) {
        if (recordId == null) return null;

        return [
            SELECT Id, Name, ExpirationDate, Renew_Expiration_Date__c, Renewal_Approval_Status__c, OwnerId FROM Quote WHERE Id = :recordId LIMIT 1
        ];
    }

 @AuraEnabled
public static void updateAndSubmitApproval(Id recordId, Date renewDate) {
    if (recordId == null || renewDate == null) {
        throw new AuraHandledException('Record Id and Renew Date must not be null.');
    }

    Quote q;
    try {
        q = [SELECT Id, Name, QuoteNumber, OwnerId, Renewal_Approval_Status__c ,ExpirationDate,Renew_Expiration_Date__c,Status
             FROM Quote 
             WHERE Id = :recordId 
             LIMIT 1];
        if (q.OwnerId == null) {
            throw new AuraHandledException('Quote has no owner.');
        }
    } catch (Exception e) {
        throw new AuraHandledException('Quote not found or invalid: ' + e.getMessage());
    }

    // Check pending approval
    List<ProcessInstance> piList = [SELECT Id, Status FROM ProcessInstance WHERE TargetObjectId = :q.Id AND Status = 'Pending'];
    if (!piList.isEmpty()) {
        throw new AuraHandledException('Approval is already in process for this Quote.');
    }

    User owner;
    try {
        owner = [SELECT Id, Name, Email, ManagerId FROM User WHERE Id = :q.OwnerId LIMIT 1];
        if (owner.ManagerId == null) {
            throw new AuraHandledException('Quote owner has no manager assigned.');
        }
    } catch (Exception e) {
        throw new AuraHandledException('Owner not found or invalid: ' + e.getMessage());
    }

    User manager;
    try {
        manager = [SELECT Id, FirstName, Email FROM User WHERE Id = :owner.ManagerId LIMIT 1];
    } catch (Exception e) {
        throw new AuraHandledException('Manager not found or invalid: ' + e.getMessage());
    }

    try {
        // Update renew date
        q.Renew_Expiration_Date__c = renewDate.addDays(1);
        q.Renewal_Approval_Status__c = 'Sent';
        update q;
    } catch (Exception e) {
        throw new AuraHandledException('Error updating Quote: ' + e.getMessage());
    }

    try {
        // Submit approval
        Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
        req.setObjectId(q.Id);
        req.setSubmitterId(UserInfo.getUserId());
        req.setNextApproverIds(new Id[] { manager.Id });
        req.setProcessDefinitionNameOrId('Quote_Approval_Process');
        Approval.ProcessResult result = Approval.process(req);
        if (!result.isSuccess()) {
            throw new AuraHandledException('Approval submission failed.');
        }
    } catch (Exception e) {
        throw new AuraHandledException('Error submitting approval: ' + e.getMessage());
    }

    try {
        // Send email
        EmailTemplate template = [SELECT Id, HtmlValue FROM EmailTemplate WHERE DeveloperName = 'Estimate_Approval' LIMIT 1];
        String htmlBody = template.HtmlValue;
        htmlBody = htmlBody
            .replace('{!User.FirstName}', manager.FirstName != null ? manager.FirstName : '')
            .replace('{!Quote.Owner}', owner.Name != null ? owner.Name : '')
            .replace('{!Quote.Name}', q.QuoteNumber != null ? q.QuoteNumber : '')
            .replace('{!Quote.Link}', URL.getOrgDomainUrl().toExternalForm() + '/' + q.Id)
            .replace('{!Quote.Status}',q.Status!=null ? q.Status : '')
            .replace('{!Quote.ExpirationDate}',q.ExpirationDate!=null ? String.valueOf(q.ExpirationDate) : '')
            .replace('{!Quote.Renew_Expiration_Date__c}',q.Renew_Expiration_Date__c!=null ? String.valueOf(q.Renew_Expiration_Date__c) : '');


        //New code for Approval status Update from Email
                    String vfBaseUrl = System.Label.Approval_Site_Base_Url + '/ApprovalCommentPage';
                    String approveUrl = vfBaseUrl + '?id=' + q.Id + '&action=Approve' + '&status=' + EncodingUtil.urlEncode('Quote_Approval_Process', 'UTF-8');
					String rejectUrl  = vfBaseUrl + '?id=' + q.Id + '&action=Reject' + '&status=' + EncodingUtil.urlEncode('Quote_Approval_Process', 'UTF-8');
					htmlBody = htmlBody.replace('{!ApproveUrl}', approveUrl);
					htmlBody = htmlBody.replace('{!RejectUrl}', rejectUrl);
        // Till Here 

        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ manager.Email });
        mail.setSubject('Approval Required for Estimate Renewal');
        mail.setHtmlBody(htmlBody);
        mail.setSaveAsActivity(true);
        mail.setWhatId(q.Id);
        Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });
    } catch (Exception e) {
        System.debug('Error sending email: ' + e.getMessage());
    }

    try {
        sendApprovalNotification(q, owner, manager);
    } catch (Exception e) {
        System.debug('Error sending custom notification: ' + e.getMessage());
    }

    System.debug('Approval submitted, email + notification sent to manager.');
}



private static void sendApprovalNotification(Quote q, User owner, User manager) {
    try {
        CustomNotificationType notifType = [
            SELECT Id 
            FROM CustomNotificationType
            WHERE DeveloperName = 'Estimate_Approval_Notification'
            LIMIT 1
        ];

        Messaging.CustomNotification notification = new Messaging.CustomNotification();
        notification.setTitle('Estimate Renewal Approval Required');
        notification.setBody('A renewal request for "' + q.Name + '" has been submitted by ' + owner.Name + '.');
        notification.setNotificationTypeId(notifType.Id);
        notification.setSenderId(UserInfo.getUserId());
        notification.setTargetId(q.Id);       
        notification.send(new Set<String>{ manager.Id}); 
       // notification.setRecipientIds(new List<Id>{ manager.Id });


    } catch (Exception ex) {
        System.debug('Error sending custom notification: ' + ex.getMessage());
    }
}





}