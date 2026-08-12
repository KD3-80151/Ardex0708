public withOut sharing class sampleApprovalController {
    @AuraEnabled
    public static String submitApproval(String sampleId) {
        if(sampleId == null || sampleId == '') {
            return 'Sample Id is required!';
        }
        List<Sample_Demo__c> sample = [SELECT Id, Name, OwnerId, Approval_Status__c FROM Sample_Demo__c WHERE Id = :sampleId LIMIT 1];
        List<User> owner = [SELECT Id, ManagerId, Manager.Name, Manager.Email FROM User WHERE Id = :sample[0].OwnerId LIMIT 1];
        if(owner[0].ManagerId == null){
            return 'No manager assigned to the current owner of this sample record!';
        }
        Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
        req.setProcessDefinitionNameOrId('Sample_Approval');
        req.setComments('Submitting sample record for approval.');
        req.setObjectId(sampleId);
        req.setSubmitterId(UserInfo.getUserId());
        Approval.ProcessResult result = Approval.process(req);
        if (result.isSuccess()) {
            System.debug('Record submitted for approval successfully');
        } else {
            System.debug('Errors: ' + result.getErrors());
        }
        OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
        EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Sample_Approval_to_Manager' LIMIT 1];
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        if (oweaList.isEmpty()) {
                return 'No OrgWideEmailAddress found.';
        }
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ owner[0].Manager.Email });
        mail.setTemplateId(template.Id);
        mail.setTargetObjectId(owner[0].ManagerId);
        mail.setWhatId(sample[0].Id);
        mail.setOrgWideEmailAddressId(oweaList[0].Id);
        mail.setSaveAsActivity(false);
        emails.add(mail);
        if (!emails.isEmpty()) {
                System.debug('Sending ' + emails.size() + ' emails.');
                Messaging.sendEmail(emails);
        } else {
                System.debug('No emails to send.');
        }
        
        CustomNotificationType notifType = [
            SELECT Id 
            FROM CustomNotificationType 
            WHERE DeveloperName = 'Sample_Approval_to_Manager'
            LIMIT 1
        ];
        Set<String> recepientIds = new Set<String>();
        recepientIds.add(owner[0].ManagerId);
        Messaging.CustomNotification notification = new Messaging.CustomNotification();
        notification.setTitle('Approval required for Sample: ' + sample[0].Name);
        notification.setBody('Review the details of the sample record and approve or reject it.');
        notification.setNotificationTypeId(notifType.Id);
        notification.setTargetId(sample[0].Id);
        notification.setSenderId(sample[0].OwnerId);
        notification.send(recepientIds);
        
        // sample[0].Approval_Status__c = 'Sent';
        // update sample;
        return 'Approval sent to ' + owner[0].Manager.Name + ' successfully!';
    }
    
    @AuraEnabled
    public static string updateSample(Sample_Demo__c sample,Boolean sampleDispatchDateChanged){
        
        System.debug('sample==>'+sample);
        System.debug('sampleDispatchDateChanged==>'+sampleDispatchDateChanged);
        if(sample == null) {
            return 'Sample is required!';
        }
        try {
            
            update sample;
            Sample_Demo__c currentSample = [SELECT Id, Name, OwnerId,Owner.Name, Owner.Email,Previous_Sample_Dispatch_Date__c, Sample_Dispatch_Date__c, Logistic_Assignee__c, Sample_Asignee__c, CTS_Assignment_Date__c, CTS_Assigned__c, Logistic_Approval__c, Ship_To__PostalCode__s, Ship_To__CountryCode__s, Ship_To__StateCode__s, Ship_To__City__s, Ship_To__Street__s FROM Sample_Demo__c WHERE Id = :sample.Id LIMIT 1];
            
            List<Task> tasksToUpdate = new List<Task>();
            if(sampleDispatchDateChanged && currentSample.Sample_Asignee__c == 'CTS'){
                List<Case> cases = [SELECT Id, OwnerId, Owner.Email,Owner.Name, Sample_Demo__c, Sample_Demo__r.Name from Case order by CreatedDate Desc Limit 1];
                EmailTemplate template = [ SELECT Id, Body, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Visit_Date_Changed' LIMIT 1 ];
                System.debug('cases[0].Owner.Name==>'+cases[0].Owner.Name);
                
                String htmlBody = template.HtmlValue;
                String subject = template.Subject;
                htmlBody = htmlBody
                    .replace('{!OwnerName}', cases[0].Owner.Name)
                    .replace(
                    '{!Case.Sales_Person_Proposed_Date__c}',
                currentSample.Previous_Sample_Dispatch_Date__c != null
                    ? String.valueOf(currentSample.Previous_Sample_Dispatch_Date__c)
                    : 'Not Provided'
                    )
                    .replace(
                    '{!Case.Logistics_Proposed_Date__c}',
                currentSample.Sample_Dispatch_Date__c != null
                    ? String.valueOf(currentSample.Sample_Dispatch_Date__c)
                    : 'Not Provided'
                    )
                    .replace('{!Case.Id}', cases[0].Id)
                    .replace('{!$Label.Instance_URL}', System.URL.getOrgDomainUrl().toExternalForm());
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                mail.setToAddresses(new String[] { cases[0].Owner.Email });
                mail.setSubject(subject);
                mail.setHtmlBody(htmlBody);
                mail.setSaveAsActivity(true);
                mail.setWhatId(cases[0].Id);
                Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
                CustomNotificationType cnType = [ SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'Visit_Date_Changed' LIMIT 1 ];
                
                Messaging.CustomNotification notify = new Messaging.CustomNotification();
                notify.setTitle('Visit Date Changed');
                notify.setBody(
                    'Salesperson proposed ' + String.valueOf(currentSample.Previous_Sample_Dispatch_Date__c) +
                    ', Logistics proposed ' + String.valueOf(currentSample.Sample_Dispatch_Date__c) +
                    '. Please review and update the visit date.'
                    );
                notify.setNotificationTypeId(cnType.Id);
                notify.setSenderId(UserInfo.getUserId());
                notify.setTargetId(cases[0].Id);
                notify.send(new Set<String>{cases[0].OwnerId});
                
                
                EmailTemplate salesTemplate = [ SELECT Id, Body, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Visit_Date_Changed_Sales' LIMIT 1 ];
                String htmlBody1 = salesTemplate.HtmlValue;
                String subject1= salesTemplate.Subject;
                
                System.debug('currentSample-->'+currentSample);
                System.debug('currentSample-->'+currentSample.Sample_Dispatch_Date__c);
                htmlBody1 = htmlBody1
                    .replace('{!OwnerName}', currentSample.Owner.Name)
                    .replace('{!SampleDispatchDate}',
                (currentSample.Sample_Dispatch_Date__c != null ?
                    String.valueOf(currentSample.Sample_Dispatch_Date__c) : 'Not Provided'))
                    .replace('{!SampleId}', currentSample.Id)
                    .replace('{!$Label.Instance_URL}', System.URL.getOrgDomainUrl().toExternalForm());
                
                subject = subject
                    .replace('{!OwnerName}', currentSample.Owner.Name)
                    .replace('{!Sample_Demo__c.Name}', currentSample.Name);
                
                Messaging.SingleEmailMessage mail1 = new Messaging.SingleEmailMessage();
                mail1.setToAddresses(new String[] { currentSample.Owner.Email });
                mail1.setSubject(subject);
                mail1.setHtmlBody(htmlBody1);
                mail1.setSaveAsActivity(true);
                mail1.setWhatId(currentSample.Id);
                
                Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail1 });

                Task newTask = new Task();
                newTask.Subject = 'Sample Dispatch Date have Changed';
                newTask.whatId = sample.Id;
                newTask.ActivityDate = System.today() + 2;
                newTask.OwnerId = UserInfo.getUserId();  

                tasksToUpdate.add(newTask);
                
                System.debug('✅ Email sent successfully to ' + currentSample.Owner.Email);
            }

            if(!tasksToUpdate.isEmpty()){
                insert tasksToUpdate;
            }
            
            List<Visit__c> visitToInsert = new List<Visit__c>();
            System.debug('sample ---> ' + sample);
            // sample.Logistic_Assignee__c = UserInfo.getUserId();
            
            
            
            // if(sample.Logistic_Approval__c == 'Accepted' && currentSample.Sample_Asignee__c == 'CTS'){
                // currentSample.Logistic_Approval__c = sample.Logistic_Approval__c;
                // currentSample.CTS_Assigned__c = true;
                // currentSample.CTS_Assignment_Date__c = System.today();
                // currentSample.Logistic_Assignee__c = UserInfo.getUserId();
                // update currentSample;
                // CTSSampleAssignment.assignJourneyOwnerBasisPincode(new List<Sample_Demo__c> { currentSample });
                // Sample_Demo__c newSample = [SELECT Id, Name, OwnerId, CTS_Assignee__c,CTS_Assignee__r.Name,CTS_Assignee__r.Manager.Email, CTS_Assignee__r.Manager.Name,Logistic_Assignee__c, Sample_Asignee__c, CTS_Assignment_Date__c, CTS_Assigned__c, Logistic_Approval__c, Ship_To__PostalCode__s, Ship_To__CountryCode__s, Ship_To__StateCode__s, Ship_To__City__s, Ship_To__Street__s,CTS_Assignee__r.ManagerId,CreatedDate FROM Sample_Demo__c WHERE Id = :sample.Id LIMIT 1];
                // List<Sample_Demo__c> assignedSample = [SELECT Id, Name, OwnerId, CTS_Assignee__r.Name, CTS_Assignee__c, CTS_Assignee__r.ManagerId,  CTS_Assignee__r.Manager.Email, CTS_Assignee__r.Manager.Name, Logistic_Assignee__c, Sample_Asignee__c, CTS_Assignment_Date__c, CTS_Assigned__c, Logistic_Approval__c, Ship_To__PostalCode__s,CreatedDate FROM Sample_Demo__c WHERE CTS_Assignee__c = :newSample.CTS_Assignee__c AND CTS_Assigned__c = true AND Sample_Asignee__c = 'CTS' AND CTS_Assignment_Date__c = :System.today()];
                // System.debug('assignedSample.size() ---> ' + assignedSample.size());
                // if(assignedSample.size() > 2) {
                    //     User owner = [SELECT Id, ManagerId,Manager.Email FROM User WHERE Id = :newSample.CTS_Assignee__c LIMIT 1];
                    //     newSample.CTS_Assignee__c = null;//1)visit will created when there is value in cts assgine,2)send mail to manager to reassign
                    //     newSample.CTS_Assigned__c = false;
                    //     update newSample;
                    //     if (newSample.CTS_Assignee__r.ManagerId != null) {
                        //         String instanceURL = System.Label.Instance_URL;
                        //         OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
                        //         if (oweaList.isEmpty()) {
                            //             return 'No OrgWideEmailAddress found!';
                        //         }
                        //         String emailTemp = sampleDispatchDateChanged ? 'Reassign_Sample_Date_Changed' : 'Reassign_Sample';
                        //         EmailTemplate baseTemplate = [SELECT HtmlValue, Subject FROM EmailTemplate  WHERE DeveloperName =: emailTemp LIMIT 1 ];
                        //         List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
                        //         String htmlBody = baseTemplate.HtmlValue
                        //             .replace('{!Sample_Demo__c.Name}', newSample.Name)
                        //             .replace('{!Sample_Demo__c.Id}', newSample.Id)
                        //             .replace('{!Label.Instance_URL}', instanceURL)
                        //             .replace('{!recipient.Name}', newSample.CTS_Assignee__r.Manager.Name)
                        //             .replace('{!Sample_Demo__c.CreatedDate}', newSample.CreatedDate.format())
                        //             .replace('{!Sample_Demo__c.CTS_Assignee__c}', newSample.CTS_Assignee__r.Name)
                        //             .replace('{!Sample_Demo__c.Sample_Dispatch_Date__c}', newSample.Sample_Dispatch_Date__c.format())
                        //             .replace('{!Sample_Demo__c.Previous_Sample_Dispatch_Date__c}', newSample.Previous_Sample_Dispatch_Date__c.format());
                        //         String subject = baseTemplate.Subject.replace('{!Sample_Demo__c.Name}', newSample.Name);
                        //         System.debug(' newSample.CTS_Assignee__r.Manager.Email ===> ' + newSample.CTS_Assignee__r.Manager.Email);
                        //         Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                        //         mail.setToAddresses(new List<String>{newSample.CTS_Assignee__r.Manager.Email});
                        //         mail.setSubject(subject);
                        //         mail.setHtmlBody(htmlBody);
                        //         mail.setOrgWideEmailAddressId(oweaList[0].Id);
                        //         mail.setSaveAsActivity(false);
                        //         emails.add(mail);
                        //         if (!emails.isEmpty()) {
                            //             Messaging.sendEmail(emails);
                        //         }
                    //     }
                // }
                // if(newSample.CTS_Assignee__c != null) {
                    //     Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
                    //     req.setProcessDefinitionNameOrId('Sample_Approval_to_CTS');
                    //     req.setComments('Submitting sample record for approval to CTS.');
                    //     req.setNextApproverIds(new Id[] { newSample.CTS_Assignee__c });
                    //     req.setObjectId(newSample.Id);
                    //     req.setSubmitterId(UserInfo.getUserId());
                    //     Approval.ProcessResult result = Approval.process(req);
                    //     if (result.isSuccess()) {
                        //         System.debug('Record submitted for approval successfully');
                    //     } else {
                        //         System.debug('Errors: ' + result.getErrors());
                    //     }
                // }
                // if(newSample.CTS_Assignee__c != null) {
                    //     Visit__c v = new Visit__c(
                    //         Sample_Demo__c                  = newSample.Id,
                    //         Visit_Created_From__c           = 'Automation',
                    //         Visit_Date_Time__c 	            = System.now().addDays(1),
                    //         Visit_Type__c 		            = 'Others',
                    //         OwnerId 				        = newSample.CTS_Assignee__c,
                    //         Visit_Address__Street__s 		= newSample.Ship_To__Street__s != null ? newSample.Ship_To__Street__s : '',
                    //         Visit_Address__City__s 		    = newSample.Ship_To__City__s != null ? newSample.Ship_To__City__s : '',
                    //         Visit_Address__StateCode__s 	= newSample.Ship_To__StateCode__s != null ? newSample.Ship_To__StateCode__s : '',
                    //         Visit_Address__PostalCode__s 	= newSample.Ship_To__PostalCode__s != null ? newSample.Ship_To__PostalCode__s : '',
                    //         Visit_Address__CountryCode__s 	= newSample.Ship_To__CountryCode__s != null ? newSample.Ship_To__CountryCode__s : ''
                    //     );
                    //     visitToInsert.add(v);
                // }
            // }
            // else {
                currentSample.Logistic_Approval__c = sample.Logistic_Approval__c;
                currentSample.Logistic_Assignee__c = UserInfo.getUserId();
                currentSample.Logistic_Rejection_Reason__c = sample.Logistic_Rejection_Reason__c;
                update currentSample;
                Visit__c v = new Visit__c(
                    Sample_Demo__c                  = currentSample.Id,
                Visit_Created_From__c           = 'Automation',
                Visit_Date_Time__c 	            = System.now().addDays(1),
                Visit_Type__c 		            = 'Others',
                OwnerId 				        = currentSample.OwnerId,
                Visit_Address__Street__s 		= currentSample.Ship_To__Street__s != null ? currentSample.Ship_To__Street__s : '',
                Visit_Address__City__s 		    = currentSample.Ship_To__City__s != null ? currentSample.Ship_To__City__s : '',
                Visit_Address__StateCode__s 	= currentSample.Ship_To__StateCode__s != null ? currentSample.Ship_To__StateCode__s : '',
                Visit_Address__PostalCode__s 	= currentSample.Ship_To__PostalCode__s != null ? currentSample.Ship_To__PostalCode__s : '',
                Visit_Address__CountryCode__s 	= currentSample.Ship_To__CountryCode__s != null ? currentSample.Ship_To__CountryCode__s : ''
                    );
                visitToInsert.add(v);
            // }
            if(!visitToInsert.isEmpty()) {
                // insert visitToInsert;
            }
            Sample_Demo__c latestSamapleData = [SELECT Id, Name, OwnerId, Owner.Email, CTS_Assignee__c, CTS_Assignee__r.Email, Sample_Asignee__c FROM Sample_Demo__c WHERE Id = :sample.Id LIMIT 1];
            EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Sample_Assignment_Email' LIMIT 1];
            EmailTemplate approvalTemplate= [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Sample_Approval_to_CTS' LIMIT 1];
            OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
            List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
            // if (oweaList.isEmpty()) {
                //     return 'No OrgWideEmailAddress found.';
            // }
            if (latestSamapleData.Sample_Asignee__c == 'Self/Applicatory'
            && latestSamapleData.Owner.Email != null) {
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                mail.setTemplateId(template.Id);
                mail.setTargetObjectId(latestSamapleData.OwnerId);
                mail.setToAddresses(new List<String>{ latestSamapleData.Owner.Email });
                mail.setOrgWideEmailAddressId(oweaList[0].Id);
                mail.setWhatId(latestSamapleData.Id);
                mail.setSaveAsActivity(true);
                emails.add(mail);
            }
            // else if (latestSamapleData.Sample_Asignee__c == 'CTS'
            //     && latestSamapleData.CTS_Assignee__c != null
            //     && String.isNotBlank(latestSamapleData.CTS_Assignee__r.Email)) {
                //     Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                //     mail.setTemplateId(approvalTemplate.Id);
                //     mail.setTargetObjectId(latestSamapleData.CTS_Assignee__c);
                //     mail.setToAddresses(new List<String>{ latestSamapleData.CTS_Assignee__r.Email });
                //     mail.setOrgWideEmailAddressId(oweaList[0].Id);
                //     mail.setWhatId(latestSamapleData.Id);
                //     mail.setSaveAsActivity(false);
                //     emails.add(mail);
                //     visitStatusController.updateSampleStatusForCTS(latestSamapleData.Id, 'Requested', null);
                //     system.debug('mail--->'+mail);
                //     system.debug('email--->'+latestSamapleData.CTS_Assignee__r.Email);
            // }
            if (!emails.isEmpty()) {
                System.debug('Sending ' + emails.size() + ' emails.');
                Messaging.sendEmail(emails);
            } else {
                System.debug('No emails to send.');
            }
            CustomNotificationType notifType = [ SELECT Id  FROM CustomNotificationType  WHERE DeveloperName = 'Sample_Assignment' LIMIT 1];
            Set<String> recepientIds = new Set<String>();
            recepientIds.add(latestSamapleData.OwnerId);
            Messaging.CustomNotification notification = new Messaging.CustomNotification();
            notification.setTitle(latestSamapleData.Name + ' - sample record has been assigned to you.');
            notification.setBody('For more click on this notificaion.');
            notification.setNotificationTypeId(notifType.Id);
            notification.setTargetId(latestSamapleData.Id);
            // notification.setSenderId(sample[0].OwnerId);
            notification.send(recepientIds);
            return 'Success';
        } catch (Exception e) {
            return 'Error: ' + e.getMessage() + ' at line number: ' + e.getLineNumber() + '.';
        }
    }
}