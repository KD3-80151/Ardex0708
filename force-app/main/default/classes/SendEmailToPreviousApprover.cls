public class SendEmailToPreviousApprover {
    @InvocableMethod(label='Send Email To Prevoius Approver')
    public static void sendingEmailToPreviousApprover(List<String> accIdList)
    {
        String accId=accIdList[0];
        System.debug('Account Id================>'+accId);
        List<ProcessInstanceStep> Descsteps = [
                SELECT Id,ActorId, Actor.Name,Actor.Email, StepStatus, Comments, CreatedDate,ProcessInstance.TargetObjectId
                FROM ProcessInstanceStep
                WHERE ProcessInstance.TargetObjectId =:accId
                AND Comments != null
                ORDER BY CreatedDate DESC
            ];
        if(Descsteps.isEmpty()){
            return;
        }
        String comment=!Descsteps.isEmpty()? Descsteps[0].Comments:null;
        if(comment!=null)
        {
            Account acc=[SELECT Id,Name,Reject_Reason__c,Approval_Sent__c  FROM Account WHERE Id=:accId LIMIT 1];
            if(acc!=null){
            acc.Reject_Reason__c=comment;
                acc.Approval_Sent__c =false;
                            
            update acc;
                System.debug('Comment updated successfully............');
            }
        }
        
        String firstApEmail=Descsteps[0].Actor.Email;
        String actorId=Descsteps[0].ActorId;
        String prevname=Descsteps[0].Actor.Name;
        
        sendEmail(firstApEmail,accId,comment,actorId,prevname);
        
        String secondApEmail=Descsteps[Descsteps.size()-1].Actor.Email;
        String lastActorId=Descsteps[Descsteps.size()-1].ActorId;
        String lastName=Descsteps[Descsteps.size()-1].Actor.Name;
        
        if(firstApEmail!=secondApEmail)
        {
            sendEmail(secondApEmail,accId,comment,lastActorId,lastName);
        }
   
        
    }
    public static void sendEmail(String email,String accId,String comment,String actorId,String username){
         Account acc=[SELECT Id,Name,Reject_Reason__c,Owner.Name FROM Account WHERE Id=:accId LIMIT 1];

        
         EmailTemplate tmpl = [
                SELECT Id, HtmlValue
                FROM EmailTemplate 
                WHERE DeveloperName = 'SendingEmailToPreviousApprover' 
                LIMIT 1
            ];
        String body = tmpl.HtmlValue;
         OrgWideEmailAddress[] oweaList = [
                SELECT Id 
                FROM OrgWideEmailAddress  
                ORDER BY CreatedDate DESC 
                LIMIT 1
            ];
        Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
        
        String accountUrl = System.URL.getOrgDomainUrl().toExternalForm() + '/' + accId;
        body = body.replace('{!URLFOR($Action.Account.View, relatedTo.Id)}', accountUrl);
        body=body.replace('{!Account.Name}',acc.Name);
        body=body.replace('{!Account.Owner}',acc.Owner.Name);
        body=body.replace('{!Approval.Comment}',comment);
        body=body.replace('{!User.Name}',username);
        
        
        System.debug('Email of receiver=========>'+email);
        mail.setToAddresses(new String[] { email });
        mail.setOrgWideEmailAddressId(oweaList[0].Id);
        mail.setHtmlBody(body);
        mail.setSaveAsActivity(true);
        mail.setWhatId( acc.Id);
        
        Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
        System.debug('Sending email to prevous approvers Email Sent Successfully');
        
        
        CustomNotificationType cnType = [
                SELECT Id 
                FROM CustomNotificationType 
                WHERE DeveloperName = 'Account_Approval_Notification'
            ];
            Messaging.CustomNotification customntfc = new Messaging.CustomNotification();
            customntfc.setBody('Approval Rejected to ' + acc.Name);
            customntfc.setTitle('Approval Rejected');
            customntfc.setNotificationTypeId(cnType.Id);
            customntfc.setSenderId(UserInfo.getUserId());
            customntfc.setTargetId(accId);
            customntfc.send(new Set<String>{ actorId });
    
            System.debug('Notification sent successfully');
        
        
    }

}