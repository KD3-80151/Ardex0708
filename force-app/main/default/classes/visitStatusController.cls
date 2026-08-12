public without sharing class visitStatusController {
    public String recordIdStr { get; set; }
    public String status { get; set; }
    public String rejectReason { get; set; }
    public Boolean showThankYou { get; set; }
    public Boolean isTimedOut { get; set; }
    public Boolean responseAlreadySubmitted { get; set; }
    public Boolean showRejectForm { get; set; }
    public Boolean showAssignToDealer { get; set; }
    public Boolean showRejectImage { get; set; }
    public Boolean showVisitAccepted { get; set;}
    public Boolean ctsSubmitted { get; set; }
    public String role { get; set; }
    public String selectedUserId { get; set; }
    private Visit__c visitRec;
    public List<SelectOption> picklistOptions { get; set; }
    
    public PageReference init() {
        recordIdStr = ApexPages.currentPage().getParameters().get('id');
        status = ApexPages.currentPage().getParameters().get('Status');
        role=ApexPages.currentPage().getParameters().get('Role');        
        showThankYou = false;
        isTimedOut = false;
        responseAlreadySubmitted = false;
        ctsSubmitted = false;
        showRejectForm = false;
        showAssignToDealer = false;
        showVisitAccepted = false;
        showRejectImage = false;
        
        Id recordId = (Id) recordIdStr;
        String apiName = recordId.getSObjectType().getDescribe().getName();
        String instanceURL = System.Label.Instance_URL;
        
        picklistOptions = new List<SelectOption>();
        picklistOptions.add(new SelectOption('', '--Select--')); 
        for (User usr : [Select id,name,Profile.name from user Where Profile.Name Like '%Partner Community User%' and IsActive = true]) {
            picklistOptions.add(new SelectOption(usr.Id, usr.Name));
        }
        
        OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
        CustomNotificationType notifType = [SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'Sample_Assignment' LIMIT 1];
        if(apiName == 'Visit__c') {
            visitRec = [SELECT Id, Visit_Status__c, Reject_Reason__c, CreatedDate FROM Visit__c WHERE Id = :recordIdStr LIMIT 1];
            DateTime now = System.now();
            Long diffInHours = (now.getTime() - visitRec.CreatedDate.getTime()) / (1000 * 60 * 60);
            if ((visitRec.Visit_Status__c == 'Accepted' && status == 'Accepted') ||
                (visitRec.Visit_Status__c == 'Cancelled' && status == 'Cancelled')) {
                    responseAlreadySubmitted = true;
            }else if (visitRec.Visit_Status__c == 'Accepted' || visitRec.Visit_Status__c == 'Cancelled') {
                responseAlreadySubmitted = true;
            }else if (diffInHours > 24 && status == 'Cancelled') {
                isTimedOut = true;
            }else if (status == 'Accepted') {
                updateVisitStatus(null);
                showVisitAccepted = true;
            }else if (status == 'Cancelled') {
                showRejectForm = true;
            }
        return null;} 
        else if (apiName == 'Sample_Demo__c') {
            
            Sample_Demo__c sampleDemo = [  SELECT Id, Approval_Status__c, CTS_Approval_Status__c, Rejected_Reason__c, Sample_Asignee__c  FROM Sample_Demo__c  WHERE Id = :recordIdStr  LIMIT 1  ];
            
            if (role == 'Manager') {
                if ((sampleDemo.Approval_Status__c == 'Approved' && status == 'Approved') ||
                    (sampleDemo.Approval_Status__c == 'Rejected' && status == 'Rejected')) {
                        responseAlreadySubmitted = true;
                    } else if (sampleDemo.Approval_Status__c == 'Approved' || sampleDemo.Approval_Status__c == 'Rejected') {
                        responseAlreadySubmitted = true;
                    } else if (status == 'Approved') {
                        updateSampleStatus(null); 
                        showThankYou = true;
                    } else if (status == 'Rejected') {
                        showRejectForm = true;
                    }
            }
            
            if (role == 'CTS' && sampleDemo.Sample_Asignee__c == 'CTS') {
                if (sampleDemo.CTS_Approval_Status__c == 'Approved' || sampleDemo.CTS_Approval_Status__c == 'Rejected') {
                    ctsSubmitted = true;
                } else if (status == 'Approved') {
                    updateSampleStatusForCTS((Id)recordIdStr, status, null);
                    showThankYou = true;
                } else if (status == 'Rejected') {
                    showRejectForm = true;
                }
            }
        return null;}
        
        else if(apiName == 'Lead') {
            RecordType SQLrt = [SELECT Id, Name, DeveloperName, SobjectType, IsActive FROM RecordType WHERE Name = 'SQL' AND IsActive = true LIMIT 1];
            Lead lead = [SELECT Id, Name, Company, Email, Phone, LeadSource, OwnerId, Owner.Name, Owner.Email, Status, Sales_Rejected_Reason__c, Sales_Response__c FROM Lead WHERE Id = :recordIdStr LIMIT 1];
            if((lead.Sales_Response__c == 'Accepted' && status == 'Accepted') || (lead.Sales_Response__c == 'Rejected' && status == 'Rejected') 
            || (lead.Sales_Response__c == 'Dealer' && status == 'Dealer')) {
                responseAlreadySubmitted = true;
            }else if(lead.Sales_Response__c == 'Accepted' || lead.Sales_Response__c == 'Rejected' || lead.Sales_Response__c == 'Dealer') {
                responseAlreadySubmitted = true;
            }else if(status == 'Accepted') {
                lead.RecordTypeId = SQLrt.Id;
                lead.SQL_Accepted_Date_Time__c = System.now();
                lead.Status = 'New';
                lead.Sales_Response__c = 'Accepted';
                update lead;
               // leadController.createVisitForJourney(new List<Id> { lead.Id });
                EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'SQL_Lead_Accepted' LIMIT 1];
                List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                String htmlBody = template.HtmlValue;
                htmlBody = htmlBody
                    .replace('{!Lead.Name}', lead.Name != null ? lead.Name : '')
                    .replace('{!Lead.Id}', lead.Id != null ? lead.Id : '')
                    .replace('{!Label.Instance_URL}', instanceURL != null ? instanceURL : '')
                    .replace('{!Lead.Email}', lead.Email != null ? lead.Email : '')
                    .replace('{!Lead.Phone}', lead.Phone != null ? lead.Phone : '')
                    .replace('{!Lead.Company}', lead.Company != null ? lead.Company : '')
                    .replace('{!Lead.LeadSource}', lead.LeadSource != null ? lead.LeadSource : '')
                    .replace('{!Lead.OwnerFullName}', lead.Owner.Name != null ? lead.Owner.Name : '');
                String subject = template.Subject
                    .replace('{!Lead.Name}', lead.Name != null ? lead.Name : '');
                mail.setToAddresses(new List<String> { lead.Owner.Email });
                mail.setTemplateId(template.Id);
                mail.setSubject(subject);
                mail.setHtmlBody(htmlBody);
                mail.setOrgWideEmailAddressId(oweaList[0].Id);
                mail.setSaveAsActivity(false);
                mail.setWhatId(lead.Id);
                emails.add(mail);
                if (!emails.isEmpty()) {
                    System.debug('Sending ' + emails.size() + ' emails.');
                    Messaging.sendEmail(emails);
                } else {
                    System.debug('No emails to send.');
                }
                Set<String> recepientIds = new Set<String>();
                recepientIds.add(lead.OwnerId);
                Messaging.CustomNotification notification = new Messaging.CustomNotification();
                notification.setTitle(lead.Name + ' - lead record has been assigned to you.');
                notification.setBody('PLease click on the notification to view the record.');
                notification.setNotificationTypeId(notifType.Id);
                notification.setTargetId(lead.Id);
                // notification.setSenderId(sample[0].OwnerId);
                notification.send(recepientIds);
               // showThankYou = true;Approve
                processApproval(recordId, 'SQL_Approval_Process', 'Approve');
                String redirectUrl = 'https://power-speed-75952--dev.sandbox.lightning.force.com/lightning/r/Lead/' 
                    + lead.Id + '/view';

                    PageReference pr = new PageReference(redirectUrl);
                    pr.setRedirect(true);
                    return pr;
            
            }else if(status == 'Rejected') {
                showRejectForm = true;
            }else if(status == 'Dealer'){
                //commPartnerUsers = [Select id,name,Profile.name from user Where Profile.Name Like '%Partner Community User%' and IsActive = true];
                showAssignToDealer = true;
            }
        } else {
            System.debug('Not a valid object');
            return null;
        }
     return null;}
    
    public static void processApproval(Id recordId, String processName, String action) {
        try {
            System.debug('User Id: ' + UserInfo.getUserId());

            System.debug('User Name: ' + UserInfo.getUserName());
            
            System.debug('User Type: ' + UserInfo.getUserType());
            
            System.debug('Profile: ' + UserInfo.getProfileId());
 
            List<ProcessInstanceWorkitem> workItems = [SELECT Id, ProcessInstance.ProcessDefinition.DeveloperName FROM ProcessInstanceWorkitem WHERE ProcessInstance.TargetObjectId = :recordId AND ProcessInstance.Status = 'Pending' AND (ProcessInstance.ProcessDefinition.Name = :processName OR ProcessInstance.ProcessDefinition.DeveloperName = :processName)];
            if(!workItems.isEmpty()) {
                for(ProcessInstanceWorkitem wItem : workItems) {
                    Approval.ProcessWorkitemRequest req = new Approval.ProcessWorkitemRequest();
                    req.setWorkitemId(wItem.Id);
                    req.setAction(action);
                    req.setComments('via lead SQL_Email Template');
                    Approval.ProcessResult result = Approval.process(req);
                }
            }           
        } catch (Exception e) {
            system.debug('error ===> ' + e.getLineNumber() + ' ---> ' + e.getMessage());
        }
    }
    
    public PageReference assignToDealer(){
        recordIdStr = ApexPages.currentPage().getParameters().get('id');
        Id recordId = (Id) recordIdStr;
        String apiName = recordId.getSObjectType().getDescribe().getName();
        system.debug('recordId ===> ' + recordId + '  apiName ===> ' + apiName + '  recordIdStr ===> ' + recordIdStr + 'selectedUserId===> ' + selectedUserId);
        if (String.isBlank(selectedUserId)) {
            system.debug('no error');
            ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.ERROR, 'Select Any User to proceed!!'));
            return null;
        }
        system.debug('to update lead');
        if(apiName == 'Lead' && selectedUserId != null) {
            List<Lead> ldList = [SELECT Id,Name,OwnerId,Dealer_Assigned_By__c,Sales_Response__c FROM Lead WHERE Id =: recordId LIMIT 1];
            if(!ldList.isEmpty()){
                ldList[0].Sales_Response__c = 'Dealer';
                ldList[0].Dealer_Assigned_By__c = ldList[0].OwnerId;
                ldList[0].OwnerId = selectedUserId;
            }
            update ldList;
            system.debug('lead updated');
        }
        showAssignToDealer = false;
        showThankYou = true;
        return null;
    }
    
    public PageReference submitRejectReason() {
        recordIdStr = ApexPages.currentPage().getParameters().get('id');
        Id recordId = (Id) recordIdStr;
        String apiName = recordId.getSObjectType().getDescribe().getName();
        if (String.isBlank(rejectReason)) {
            ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.ERROR, 'Fill Reject Reason'));
            return null;
        }
        String instanceURL = System.Label.Instance_URL;
        OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
        CustomNotificationType notifType = [ SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'Sample_Assignment' LIMIT 1 ];
        if(apiName == 'Visit__c') {
            updateVisitStatus(rejectReason);
        }
        else if (apiName == 'Sample_Demo__c') {
            Sample_Demo__c sampleDemo = [   SELECT Id, Sample_Asignee__c FROM Sample_Demo__c WHERE Id = :recordIdStr LIMIT 1];
            if (role == 'CTS') {
                updateSampleStatusForCTS((Id)recordIdStr, 'Rejected', rejectReason);
            }else{
                updateSampleStatus(rejectReason);
            }
        }
        else if(apiName == 'Lead') {
            Lead lead = [SELECT Id, Name, Company, Previous_MQL_Owner__c, Lead_Sub_Stage__c,Email, Phone, LeadSource, OwnerId, Owner.Name, Owner.Email, Status, Sales_Rejected_Reason__c FROM Lead WHERE Id = :recordIdStr LIMIT 1];
            lead.Sales_Response__c = 'Rejected';
            lead.Sales_Rejected_Reason__c = rejectReason;
            lead.Status = 'Lost';
            lead.Lead_Sub_Stage__c = 'Sales Rejected';
            //lead.OwnerId = lead.Previous_MQL_Owner__c;
            update lead;
            EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'SQL_Lead_Rejected' LIMIT 1];
            List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            String htmlBody = template.HtmlValue;
            htmlBody = htmlBody
                .replace('{!Lead.Name}', lead.Name != null ? lead.Name : '')
                .replace('{!Lead.Id}', lead.Id != null ? lead.Id : '')
                .replace('{!Label.Instance_URL}', instanceURL != null ? instanceURL : '')
                .replace('{!Lead.Email}', lead.Email != null ? lead.Email : '')
                .replace('{!Lead.Phone}', lead.Phone != null ? lead.Phone : '')
                .replace('{!Lead.Company}', lead.Company != null ? lead.Company : '')
                .replace('{!Lead.LeadSource}', lead.LeadSource != null ? lead.LeadSource : '')
                .replace('{!Lead.OwnerFullName}', lead.Owner.Name != null ? lead.Owner.Name : '');
            String subject = template.Subject
                .replace('{!Lead.Name}', lead.Name != null ? lead.Name : '');
            mail.setToAddresses(new List<String> { lead.Owner.Email });
            mail.setTemplateId(template.Id);
            mail.setSubject(subject);
            mail.setHtmlBody(htmlBody);
            mail.setOrgWideEmailAddressId(oweaList[0].Id);
            mail.setSaveAsActivity(false);
            mail.setWhatId(lead.Id);
            emails.add(mail);
            if (!emails.isEmpty()) {
                System.debug('Sending ' + emails.size() + ' emails.');
                Messaging.sendEmail(emails);
            } else {
                System.debug('No emails to send.');
            }
            Set<String> recepientIds = new Set<String>();
            recepientIds.add(lead.OwnerId);
            Messaging.CustomNotification notification = new Messaging.CustomNotification();
            notification.setTitle(lead.Name + ' - lead record has been re-assigned to you.');
            notification.setBody('PLease click on the notification to view the record.');
            notification.setNotificationTypeId(notifType.Id);
            notification.setTargetId(lead.Id);
            // notification.setSenderId(sample[0].OwnerId);
            notification.send(recepientIds);
        }
        showRejectForm = false;
        showAssignToDealer = false;
        showRejectImage = true;
        processApproval(recordId, 'SQL_Approval_Process', 'Reject');
        return null;
    }
    
    private void updateSampleStatus(String reason) {
        Sample_Demo__c v = new Sample_Demo__c(Id = recordIdStr);
        // v.Approval_Status__c = status;
        
        CustomNotificationType notifType1 = [ SELECT Id  FROM CustomNotificationType  WHERE DeveloperName = 'SampleRejectedByManager' LIMIT 1 ];
        CustomNotificationType notifType2 = [ SELECT Id   FROM CustomNotificationType  WHERE DeveloperName = 'SampleApprovedByManager'  LIMIT 1];
        Sample_Demo__c sampleDemo = [SELECT Id, Name, Approval_Status__c, Rejected_Reason__c, OwnerId, Owner.Name, Owner.Email FROM Sample_Demo__c WHERE Id = :recordIdStr LIMIT 1];
        String instanceURL = System.Label.Instance_URL;
        OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        if (reason != null) {
            v.Rejected_Reason__c = reason;
            List<ProcessInstanceWorkitem> workItems = [
                SELECT Id, ProcessInstanceId, ActorId
                FROM ProcessInstanceWorkitem
                WHERE ProcessInstance.TargetObjectId = :sampleDemo.Id
                LIMIT 1
            ];
            
            if (!workItems.isEmpty()) {
                Approval.ProcessWorkitemRequest req = new Approval.ProcessWorkitemRequest();
                req.setComments(reason);
                req.setAction('Reject');
                req.setWorkitemId(workItems[0].Id);
                
                Approval.ProcessResult result = Approval.process(req);
                
                if (result.isSuccess()) {
                    System.debug('Record rejected successfully');
                } else {
                    System.debug('Approval errors: ' + result.getErrors());
                }
            }
            // EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Sample_Rejected_By_Manager' LIMIT 1];
            // String htmlBody = template.HtmlValue;
            // htmlBody = htmlBody
            //     .replace('{!Sample_Demo__c.OwnerFullName}', sampleDemo.Owner.Name != null ? sampleDemo.Owner.Name : '')
            //     .replace('{!Sample_Demo__c.Name}', sampleDemo.Name != null ? sampleDemo.Name : '')
            //     .replace('{!Label.Instance_URL}', instanceURL != null ? instanceURL : '')
            //     .replace('{!Sample_Demo__c.Rejected_Reason__c}', reason != null ? reason : '')
            //     .replace('{!Sample_Demo__c.Id}', sampleDemo.Id != null ? sampleDemo.Id : '');
            // String subject = template.Subject
            //     .replace('{!Sample_Demo__c.Name}', sampleDemo.Name != null ? sampleDemo.Name : '');
            // mail.setToAddresses(new List<String> { sampleDemo.Owner.Email });
            // mail.setTemplateId(template.Id);
            // mail.setSubject(subject);
            // mail.setHtmlBody(htmlBody);
            // mail.setOrgWideEmailAddressId(oweaList[0].Id);
            // mail.setSaveAsActivity(true);
            // mail.setWhatId(sampleDemo.Id);
            // emails.add(mail);
            
            Set<String> recepientIds = new Set<String>();
            recepientIds.add(sampleDemo.OwnerId);
            Messaging.CustomNotification notification = new Messaging.CustomNotification();
            notification.setTitle(sampleDemo.Name + ' - Sample record has been rejected by Manager');
            notification.setBody('Reason for rejection: ' + reason );
            notification.setNotificationTypeId(notifType1.Id);
            notification.setTargetId(sampleDemo.Id);
            // notification.setSenderId(sample[0].OwnerId);
            notification.send(recepientIds);
        }
        else{
            // EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Sample_Approved_By_Manager' LIMIT 1];
            // String htmlBody = template.HtmlValue;
            // htmlBody = htmlBody
            //     .replace('{!Sample_Demo__c.OwnerFullName}', sampleDemo.Owner.Name != null ? sampleDemo.Owner.Name : '')
            //     .replace('{!Sample_Demo__c.Name}', sampleDemo.Name != null ? sampleDemo.Name : '')
            //     .replace('{!Label.Instance_URL}', instanceURL != null ? instanceURL : '')
            //     .replace('{!Sample_Demo__c.Id}', sampleDemo.Id != null ? sampleDemo.Id : '');
            // String subject = template.Subject
            //     .replace('{!Sample_Demo__c.Name}', sampleDemo.Name != null ? sampleDemo.Name : '');
            // mail.setToAddresses(new List<String> { sampleDemo.Owner.Email });
            // mail.setTemplateId(template.Id);
            // mail.setSubject(subject);
            // mail.setHtmlBody(htmlBody);
            // mail.setOrgWideEmailAddressId(oweaList[0].Id);
            // mail.setSaveAsActivity(false);
            // emails.add(mail);
            List<ProcessInstanceWorkitem> workItems = [
                SELECT Id, ProcessInstanceId, ActorId
                FROM ProcessInstanceWorkitem
                WHERE ProcessInstance.TargetObjectId = :sampleDemo.Id
                LIMIT 1
            ];
            
            if (!workItems.isEmpty()) {
                Approval.ProcessWorkitemRequest req = new Approval.ProcessWorkitemRequest();
                req.setComments('Approved');
                req.setAction('Approve');  // or 'Reject'
                req.setWorkitemId(workItems[0].Id);
                
                Approval.ProcessResult result = Approval.process(req);
                
                if (result.isSuccess()) {
                    System.debug('Record approved successfully');
                } else {
                    System.debug('Approval errors: ' + result.getErrors());
                }
            }
            Set<String> recepientIds = new Set<String>();
            recepientIds.add(sampleDemo.OwnerId);
            Messaging.CustomNotification notification = new Messaging.CustomNotification();
            notification.setTitle(sampleDemo.Name + ' - Sample record has been approved by Manager');
            notification.setBody('Tap to open and review.');
            notification.setNotificationTypeId(notifType2.Id);
            notification.setTargetId(sampleDemo.Id);
            // notification.setSenderId(sample[0].OwnerId);
            notification.send(recepientIds);
        }
        if (!emails.isEmpty()) {
            System.debug('Sending ' + emails.size() + ' emails.');
            Messaging.sendEmail(emails);
        } else {
            System.debug('No emails to send.');
        }
        update v;
        system.debug('v ===> ' + v);
    }
    
    private void updateVisitStatus(String reason) {
        Visit__c v = new Visit__c(Id = recordIdStr);
        v.Visit_Status__c = status;
        if (reason != null) {
            v.Reject_Reason__c = reason;
            
        }
        if(status == 'Accepted'){
            v.Visit_Accepted_Time__c = System.now();
        }if(status == 'Cancelled'){
            v.Visit_Rejected_Time__c = System.now();
        }
        update v;
        system.debug('v ===> ' + v);
    }
    
    public static void updateSampleStatusForCTS(Id sampleId, String action, String reason) {
        if (sampleId == null) return;
        Sample_Demo__c sampleRec = [ SELECT Id,OwnerId,Name ,Owner.Name, Owner.Email, Sample_Asignee__c, CTS_Assignee__r.Name,CTS_Assignee__c, CTS_Assignee__r.Email,  CTS_Approval_Status__c, CTS_Rejected_reason__c   FROM Sample_Demo__c   WHERE Id = :sampleId LIMIT 1];
        
        if (sampleRec.Sample_Asignee__c == 'CTS' ) {
            if(action.equalsIgnoreCase('approve') || action.equalsIgnoreCase('approved')|| action.equalsIgnoreCase('Approved')) {
                sampleRec.CTS_Approval_Status__c = 'Approved';
                sampleRec.CTS_Rejected_reason__c = null;
            } else if (action.equalsIgnoreCase('reject') || action.equalsIgnoreCase('rejected')) {
                sampleRec.CTS_Approval_Status__c = 'Rejected';
                sampleRec.CTS_Rejected_reason__c = reason;
                
                String rejectedBy =(sampleRec.CTS_Assignee__r != null && sampleRec.CTS_Assignee__r.Name != null) ? sampleRec.CTS_Assignee__r.Name : 'CTS User';
                sampleRec.CTS_Assignee__c = null;
                
                OrgWideEmailAddress[] oweaList = [ SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1  ];
                EmailTemplate template = [ SELECT Id, HtmlValue, Subject  FROM EmailTemplate WHERE DeveloperName = 'Sample_Rejected_By_CTS' LIMIT 1  ];
                
                String htmlBody = template.HtmlValue;
                htmlBody = htmlBody
                    .replace('{!Sample_Demo__c.OwnerFullName}', sampleRec.Owner.Name != null ? sampleRec.Owner.Name : '')
                    .replace('{!Sample_Demo__c.Name}', sampleRec.Name != null ? sampleRec.Name : '')
                    .replace('{!Sample_Demo__c.CTS_Assignee__r.Name}', rejectedBy)
                    .replace('{!Sample_Demo__c.CTS_Rejected_reason__c}', reason != null ? reason : '')
                    .replace('{!Sample_Demo__c.Id}', sampleRec.Id);
                
                String subject = template.Subject
                    .replace('{!Sample_Demo__c.Name}', sampleRec.Name != null ? sampleRec.Name : '');
                
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                mail.setToAddresses(new List<String>{ sampleRec.Owner.Email });
                mail.setSubject(subject);
                mail.setHtmlBody(htmlBody);
                mail.setOrgWideEmailAddressId(oweaList.isEmpty() ? null : oweaList[0].Id);
                mail.setSaveAsActivity(true);
                mail.setWhatId(sampleRec.Id);
                
                Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });              
            }else { 
                sampleRec.CTS_Approval_Status__c = 'Requested';
                sampleRec.CTS_Rejected_reason__c = null;
            } 
            system.debug('sampleRec ===> ' + sampleRec);
            update sampleRec;
        }
    }
    
}