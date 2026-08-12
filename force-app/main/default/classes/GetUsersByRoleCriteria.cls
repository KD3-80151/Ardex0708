/**
* @File Name : GetUsersByRoleCriteria .cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : May 19, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | May 19, 2025 |   | Initial Version
**/

public class GetUsersByRoleCriteria  {

	  public class InputWrapper {

		@InvocableVariable(label='account Id' required=true)
        public String accId; 

        @InvocableVariable(label='Owner Role' required=true)
        public Id ownerRoleId;

        @InvocableVariable(label='Role Name' required=true)
        public String roleName;

		@InvocableVariable(label='Approval Process Name' required=true)
        public String approvalName;
    }

    @InvocableMethod(label='Process Users by Role and Name')
    public static void processUsers(List<InputWrapper> inputs) {
        System.debug('inputs==>'+inputs);
        for (InputWrapper input : inputs) {
			System.debug('input.ownerRoleId==>'+input.ownerRoleId);
			System.debug('input.roleName==>'+input.roleName);
            String nextApproverId;
            if(input.roleName == 'Finance'){
                nextApproverId = getBranchAccountantHead();
            }else{
                 nextApproverId = AccountApprovalHandler.getBusinessHeadApproverId(input.ownerRoleId, input.roleName);
                
            }
            if(nextApproverId == null){
             ProcessInstanceStep processInstantStep =  [SELECT Id, ActorId, StepStatus, CreatedDate
    FROM ProcessInstanceStep
    WHERE ProcessInstance.TargetObjectId =: input.accId
    ORDER BY CreatedDate DESC
    LIMIT 1];
                
                sendNoNextRoleNotification (processInstantStep.ActorId, input.accId);
                
            }
          
		  System.debug('nextApproverId==>'+nextApproverId);
          List<Account> accountRecord = [select Id,Proposed_division_code__c,OwnerId,Owner.Name,Owner.UserRoleId,Owner.UserRole.Id,Owner.UserRole.Name,Regional_Head_Approval_Status__c from Account Where Id =: input.accId Limit 1];
            System.debug('accountRecord==>'+accountRecord);
            if(nextApproverId != null){
            Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
			req.setObjectId(input.accId);
			req.setSubmitterId(UserInfo.getUserId());
             if(UserInfo.getUserType() == 'Guest'){
                req.setSubmitterId(accountRecord[0].OwnerId);
            }
			// req.setComments(input.approvalName);
			req.setNextApproverIds(new Id[] { nextApproverId });
			req.setSkipEntryCriteria(false);

			Approval.ProcessResult approvalResult = Approval.process(req);
                if (approvalResult.isSuccess()) {
                    
                    AccountApprovalHandler.sendApprovalEmail(input.accId,nextApproverId ,input.approvalName);
                    List<Account> accountRecord1 = [select Id,Proposed_division_code__c,OwnerId,Owner.Name,Owner.UserRoleId,Owner.UserRole.Id,Owner.UserRole.Name,Regional_Head_Approval_Status__c from Account Where Id =: input.accId Limit 1];
            System.debug('accountRecord1==>'+accountRecord1);
                    if(input.approvalName == 'FINANCE'){
                            accountRecord1[0].Regional_Head_Approval_Status__c = 'Approved';
                            update accountRecord1[0];
                    }
                    
                } else {
                    
                }

            }
		    
			
        }
    }
    
    

     public static void sendNoNextRoleNotification(String submitterId, String accountId) {
        // Fetch submitter user
        User submitter = [SELECT Id, Email, Name FROM User WHERE Id = :submitterId LIMIT 1];
        Account acc = [SELECT Id, Name, Owner.Name, CreatedDate FROM Account WHERE Id = :accountId LIMIT 1];

        // Email Body with inline CSS
        String emailBody = ''
        + '<html>'
        + '<head>'
        + '<style>'
        + '  body { font-family: Arial, sans-serif; background-color: #f9f9f9; padding: 20px; }'
        + '  .container { background: #ffffff; border: 1px solid #ddd; border-radius: 8px; padding: 20px; max-width: 600px; margin: auto; }'
        + '  .header { font-size: 20px; font-weight: bold; color: #d9534f; margin-bottom: 10px; }'
        + '  .content { font-size: 14px; color: #333; line-height: 1.5; }'
        + '  .footer { margin-top: 20px; font-size: 12px; color: #888; }'
        + '</style>'
        + '</head>'
        + '<body>'
        + '<div class="container">'
        + '  <div class="header">Approval Submission Failed</div>'
        + '  <div class="content">'
        + '    <p>Dear ' + submitter.Name + ',</p>'
        + '    <p>The approval process you submitted for the following Account could not proceed because the next role approver was not found.</p>'
        + '    <p><strong>Account Name:</strong> ' + acc.Name + '<br/>'
        + '    <strong>Account Owner:</strong> ' + acc.Owner.Name + '<br/>'
        
        + '    <strong>Created Date:</strong> ' + acc.CreatedDate.format() + '</p>'
        + '    <p>Please contact your system administrator for assistance.</p>'
        + '  </div>'
        + '  <div class="footer">This is an automated message. Please do not reply.</div>'
        + '</div>'
        + '</body>'
        + '</html>';

        // Build email
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new String[] { submitter.Email });
        mail.setSubject('Approval Process Issue: Next Role Not Found');
        mail.setHtmlBody(emailBody);
        mail.setSaveAsActivity(true);
        mail.setWhatId(acc.Id);

        Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });

        // Send Notification
        sendInAppNotification(submitter.Id, acc.Id);
    }

    // Send custom notification
    @future
    public static void sendInAppNotification(Id userId, Id accountId) {
        Messaging.CustomNotification notification = new Messaging.CustomNotification();
        notification.setTitle('Approval Process Issue');
        notification.setBody('The approval process for Account could not proceed because the next role approver is missing.');
        notification.setNotificationTypeId([SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'NextApproverNotFound' LIMIT 1].Id);
        notification.setTargetId(accountId);
        notification.send(new Set<String>{ userId });
    }


    public static String getBranchAccountantHead() {
    try {
        List<User> getAccBranchHead = [
            SELECT Id, UserRole.DeveloperName 
            FROM User 
            WHERE UserRole.DeveloperName = 'Finance' and IsActive = true 
            LIMIT 1
        ];
        
        if (!getAccBranchHead.isEmpty()) {
            return getAccBranchHead[0].Id;
        }
    } catch (Exception e) {
        System.debug('Error in getBranchAccountantHead: ' + e.getMessage());
    }
    return null;
}

}