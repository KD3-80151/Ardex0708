public class MailOnApprovalRejectionController {
    
    
    @InvocableMethod(Label='Sending Email TO Prev and curr Approver')
    public static void sendEmailOnReject(List<RejectedEmailWrapper> inputList){
     
        try{
             RejectedEmailWrapper input=inputList[0];
        String roleId=input.roleId;
        String approverName=input.approverName;
        String submitterId=input.submitterId;
        String oppId=input.oppId;
        Id approverId =   AccountApprovalHandler.getBusinessHeadApproverId(roleId,approverName); 
        List<Opportunity> oppList=[SELECT Id,Name,Owner.UserRoleId,Owner.Name,Highest_Approver__c,Approval_Sent__c,MD_Approval_Status__c,SH_Approval_Status__c,DH_Approval_Status__c,RH_Approval_Status__c FROM Opportunity WHERE Id =:oppId LIMIT 1];
        List<User> approverUsers =[SELECT Id,Name,Email FROM USer WHERE Id=:approverId LIMIT 1];
        List<User> submitterUsers =[SELECT Id,Name,Email FROM USer WHERE Id=:submitterId LIMIT 1];
        System.debug('Approver Email======>'+approverUsers[0].Email);
        System.debug('Submitter Email======>'+submitterUsers[0].Email);
        EmailTemplate tmpl=[SELECT Id,Htmlvalue FROM EmailTemplate WHERE DeveloperName='Email_TO_prev_Approver_and_Cur_Approver_On_Rejection' LIMIT 1];
        OrgWideEmailAddress[] oweaList=[SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
        
        List<ProcessInstanceStep> steps = [ SELECT Id, Actor.Name, StepStatus, Comments, CreatedDate FROM ProcessInstanceStep WHERE ProcessInstance.TargetObjectId = :oppId AND Comments != null AND StepStatus ='Rejected' ORDER BY CreatedDate DESC LIMIT 1];
        
        String approvalComments =!steps.isEmpty()?steps[0].Comments:'';
        
        String body=tmpl.HtmlValue;
        body=body.replace('{!User.Name}',approverUsers[0].Name);
        body=body.replace('{!Opportunity .Name}',oppList[0].Name);
        body=body.replace('{!Opportunity .Owner}',oppList[0].Owner.Name);
        body=body.replace('{!Approval.Comment}',approvalComments);
        body=body.replace('{!Opportunity.RejectedBy}',approverUsers[0].Name);
        
        
        String oppUrl=System.URL.getOrgDomainUrl().toExternalForm()+'/'+oppList[0].Id;
        body=body.replace('{!URLFOR($Action.Opportunity.View, relatedTo.Id)}',oppUrl);
        
        Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
        mail.setToAddresses(new String[]{approverUsers[0].Email});
        mail.setOrgWideEmailAddressId(oweaList[0].Id);
        mail.setSubject('Approval Rejected For: '+oppList[0].Name);
        mail.setSaveAsActivity(true);
        mail.setWhatId(oppList[0].Id);
        mail.setHtmlBody(body);
        
        Messaging.sendEmail(new Messaging.SingleEmailMessage[]{mail});
        System.debug('Email Sent for Approver successfully');
            
        // Submitter Email
        String body2=tmpl.HtmlValue;
        body2=body2.replace('{!User.Name}',submitterUsers[0].Name);
        body2=body2.replace('{!Opportunity .Name}',oppList[0].Name);
        body2=body2.replace('{!Opportunity .Owner}',oppList[0].Owner.Name);
        body2=body2.replace('{!Approval.Comment}',approvalComments);
        body2=body2.replace('{!Opportunity.RejectedBy}',approverUsers[0].Name);
        body2=body2.replace('{!URLFOR($Action.Opportunity.View, relatedTo.Id)}',oppUrl);
        
        Messaging.SingleEmailMessage mail2=new Messaging.SingleEmailMessage();
        mail2.setToAddresses(new String[]{submitterUsers[0].Email});
        mail2.setOrgWideEmailAddressId(oweaList[0].Id);
        mail2.setSubject('Approval Rejected For: '+oppList[0].Name);
        mail2.setSaveAsActivity(true);
        mail2.setWhatId(oppList[0].Id);
        mail2.setHtmlBody(body2);
        
        Messaging.sendEmail(new Messaging.SingleEmailMessage[]{mail2});
        System.debug('Email Sent for Prevoius Approver successfully');
        
        // Notifications
        CustomNotificationType cnType=[SELECT Id FROM CustomNotificationType WHERE DeveloperName='Approval_Rejected_On_Opportunity'];
            Messaging.CustomNotification cn1=new Messaging.CustomNotification();
            cn1.setBody('Approval Has Been Rejected For : '+oppList[0].Name);
            cn1.setTitle('Opportunity Approval Rejected');
            cn1.setNotificationTypeId(cnType.Id);
            cn1.setTargetId(oppList[0].Id);
            cn1.send(new Set<String>{approverUsers[0].Id,submitterUsers[0].Id});
            System.debug('Approver Id====>'+approverUsers[0].Id);
            System.debug('Submitter Id====>'+submitterUsers[0].Id);
        
        }catch(Exception e){
            System.debug('Error Occured '+e.getmessage()+'Line Number===>'+e.getLineNumber());
        }
        
    }
  
     public class RejectedEmailWrapper{
            @InvocableVariable(Label='User Role Id')
            public String roleId;
            
            @InvocableVariable(Label='Approver name')
            public String approverName;
                
            @InvocableVariable(Label='Submitted By')
            public String submitterId;
                
            @InvocableVariable(label='Opportunity Id')
            public String oppId;
    }
}