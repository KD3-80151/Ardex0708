public with sharing class toggleKeyAccountController {

    @AuraEnabled
   public static void submitTheApproval(Id accountId) {
    try {

         if (accountId == null) {
            throw new AuraHandledException('Account Id is required.');
        }

         Account acc = [SELECT Id, Name, Key_Approval_Needed__c,Owner.Name,CreatedDate
                       FROM Account 
                       WHERE Id = :accountId 
                       LIMIT 1];
        acc.Key_Approval_Needed__c = true;
        update acc;

        System.debug('acc==>'+acc);

        User keyAccountManager = [
             SELECT Id, Email, Name 
            FROM User 
            WHERE UserRole.Name = 'Key Account Manager' and IsActive = true order by CreatedDate Desc Limit 1
           
        ];

          Id approverId = keyAccountManager.Id;
          System.debug('approverId==>'+approverId);

        System.debug('keyAccountManager==>'+keyAccountManager);


        Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
    // req.setComments('Submitting for Key Accountant Approval');
    req.setObjectId(accountId);
    req.setProcessDefinitionNameOrId('Key_Accountant_Approval');

    // Step 3: Assign to Key Account Manager (if defined)
    if (approverId != null) {
        req.setNextApproverIds(new Id[] { approverId });
    }

    // Step 4: Submit the request
    Approval.ProcessResult result = Approval.process(req);

    if (result.isSuccess()) {
        System.debug('Approval submitted successfully: ' + result.getInstanceId());
    } else {
        System.debug('Approval submission failed: ' + result.getErrors());
    }
        
       

            if (!result.isSuccess()) {
                throw new AuraHandledException('Approval failed: ' + result.getErrors()[0].getMessage());
            }


        
        // Fetch Email Template
        EmailTemplate template = [
            SELECT Id ,Body,HtmlValue
            FROM EmailTemplate 
            WHERE DeveloperName = 'KeyAccountant' AND IsActive = true
            LIMIT 1
        ];
        OrgWideEmailAddress[] oweaList=[SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
        Account acc1 = [SELECT Id, Name, Key_Approval_Needed__c,Owner.Name,CreatedDate
                       FROM Account 
                       WHERE Id = :accountId 
                       LIMIT 1];

        String body = template.HtmlValue;
        body = body.replace('{!AccountName}', acc1.Name);
        body = body.replace('{!OwnerFullName}', acc1.Owner.Name);
        body = body.replace('{!AccCreatedDate}', String.valueOf(acc1.CreatedDate));

       
        body = body.replace('{!Account.Id}', acc1.Id);

        //New code for Approval status Update from Email
        String vfBaseUrl = System.Label.Approval_Site_Base_Url + '/ApprovalCommentPage';
        String approveUrl = vfBaseUrl + '?id=' + acc1.Id + '&action=Approve' + '&status=' + EncodingUtil.urlEncode('Key_Accountant_Approval', 'UTF-8');
        String rejectUrl  = vfBaseUrl + '?id=' + acc1.Id + '&action=Reject' + '&status=' + EncodingUtil.urlEncode('Key_Accountant_Approval', 'UTF-8');
        body = body.replace('{!ApproveUrl}', approveUrl);
        body = body.replace('{!RejectUrl}', rejectUrl);
        // Till Here 


        // Send Email
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        // mail.setTargetObjectId(approverId);
        mail.setToAddresses(new String[]{keyAccountManager.Email});
        mail.setOrgWideEmailAddressId(oweaList[0].Id);
        mail.setHtmlBody(body);         
         mail.setSubject('Key Account Notification'); 
      //  mail.setTemplateId(template.Id);
        mail.setSaveAsActivity(true);
       mail.setWhatId(acc.Id);

        Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });

        // Send Custom Notification
        CustomNotificationType notifType = [
            SELECT Id 
            FROM CustomNotificationType 
            WHERE DeveloperName = 'KeyAccountApproval' 
            LIMIT 1
        ];

        Messaging.CustomNotification notification = new Messaging.CustomNotification();
        notification.setTitle('Key Account Approval Required');
        notification.setBody('New Account "' + acc.Name + '" has been assigned to you');
        notification.setNotificationTypeId(notifType.Id);
        notification.setTargetId(acc.Id); // Account record
        notification.send(new Set<String>{ keyAccountManager.Id });

        System.debug('✅ KeyAccountant Email + Notification sent successfully');
    } catch (Exception e) {
        System.debug('⚠️ Error in sendKeyAccountantEmail: ' + e.getMessage());
    }
}

}