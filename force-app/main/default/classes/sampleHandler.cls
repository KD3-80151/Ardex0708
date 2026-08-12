public without Sharing class sampleHandler {
    
    public static void afterInsert(List<Sample_Demo__c> newList) {
        try {
            List<Id> sampleIds = new List<Id>();
            System.debug('Samples in after insert'+newList);
            for (Sample_Demo__c sam : newList) {
                // if (sam.Opportunity__c != null) {
                    sampleIds.add(sam.Id);
                // }
            }
            System.enqueueJob(new CreateOneDriveFoldersQueueable(sampleIds));
            // Set<Id> oppIds = new Set<Id>();
            // for (Sample_Demo__c sam : newList) {
            //     if (sam.Opportunity__c != null) {
            //         oppIds.add(sam.Opportunity__c);
            //     }
            // }
            // Map<Id, Opportunity> oppMap = new Map<Id, Opportunity>([SELECT Id, Name, (SELECT Id, Document_Id__c FROM Documents__r LIMIT 1) FROM Opportunity WHERE Id IN :oppIds]);
            // for (Sample_Demo__c samp : newList) {
            //     Opportunity relatedOpp = oppMap.get(samp.Opportunity__c);
            //     if (relatedOpp != null && relatedOpp.Documents__r.size() > 0) {
            //         String parentFolderId = relatedOpp.Documents__r[0].Document_Id__c;
            //         String folderName = 'Sample_' + samp.Name;
            //         createFolder(folderName, samp.Id, parentFolderId);
            //     }
            // }
            
            // Set<Id> leadIds = new Set<Id>();
            // for (Sample_Demo__c sam : newList) {
            //     if (sam.Lead__c != null) {
            //         leadIds.add(sam.Lead__c);
            //     }
            // }
            // if (!leadIds.isEmpty()) {
            //     Map<Id, Lead> leadMap = new Map<Id, Lead>([SELECT Id, IsConverted, Status, RecordType.Name, RecordType.DeveloperName FROM Lead WHERE Id IN :leadIds]);
            //     List<Lead> leadsToUpdate = new List<Lead>();
            //     for (Sample_Demo__c samp : newList) {
            //         if (samp.Lead__c != null) {
            //             Lead l = leadMap.get(samp.Lead__c);
            //             if (l != null && !l.IsConverted && l.RecordType.DeveloperName == 'SQL') {
            //                 l.Status = 'Sampling';
            //                 leadsToUpdate.add(l);
            //             }
            //         }
            //     }
            //     if (!leadsToUpdate.isEmpty()) {
            //         update leadsToUpdate;
            //     }
            // }
            
        } catch (Exception e) {
            System.debug('Error in Sample_Demo__c afterInsert: ' + e.getMessage());
            System.debug('Line number: ' + e.getLineNumber());
        }
    }
    
    @future(callout=true)
    public static void createFolder(String folderName, String sampleId, String parentFolderId) {
        try {
            if (String.isBlank(folderName) || String.isBlank(parentFolderId)) return;
            
            String folderId = folderFileManagerController.createOneDriveFolder(folderName, parentFolderId);
            
            Document__c doc = new Document__c(
                Name = folderName,
                Sample_Demo__c = sampleId, // Assuming there's a Sample__c lookup on Document__c
                Document_Id__c = folderId
            );
            insert doc;
            
        } catch (Exception e) {
            System.debug('Error in createFolder ==> ' + e.getMessage());
            System.debug('Line number ===> ' + e.getLineNumber());
        }
    }

    public static String getLogisticUser(){
        try{
            List<Assignment_Group_Member__c>members = [select Id,Assignment_Group__c,Assignment_Group__r.Name,Active__c,Out_Of_Office__c,Assignment_Id__c,Last_Allocated_RRID__c,Group_Member__c,Group_Member__r.Name from Assignment_Group_Member__c where Assignment_Group__r.Name = 'Logistic Assignment' and Active__c = true and Out_Of_Office__c = false order by Assignment_Id__c];
            if (members.isEmpty()) throw new AuraHandledException('No Logistic Assignment members found.');
            Assignment_Group__c groupRec = [SELECT Id, Last_Allocated_RRID__c FROM Assignment_Group__c WHERE Name = 'Logistic Assignment' LIMIT 1];
			Decimal last = groupRec.Last_Allocated_RRID__c;
            Assignment_Group_Member__c nextUser;
            if (last == null || last == 0) {
                nextUser = members[0];
            }else{
                Integer targetIndex = -1;
                for (Integer i = 0; i < members.size(); i++) {
                    if (members[i].Assignment_Id__c == last) {
                        targetIndex = i;
                        break;
                    }
                }
                if (targetIndex != -1) {
                	Integer nextIndex = targetIndex + 1;
                    if (nextIndex >= members.size()) {
                        nextIndex = 0;
                    }
                	nextUser = members[nextIndex];
                } 
                else {
                    nextUser = members[0];
                }    
            }
            groupRec.Last_Allocated_RRID__c = nextUser.Assignment_Id__c;
        	update groupRec;
            return nextUser.Group_Member__c;
        }Catch(Exception e){
            System.debug('Exception-->');
        }
        return 'no userFound';
    }
    
    
    public static void sendLogisticEmail(List<Sample_Demo__c> newRecords, Map<Id, Sample_Demo__c> oldRecordsMap) {
        if(newRecords.isEmpty()) {
            System.debug('No records to process!');
        } else {
            try{
                String logisticEmails = System.Label.Logistic_Emails;
                String instanceURL = System.Label.Instance_URL;
                List<String> emailList = new  List<String>();
                String logisticUser = getLogisticUser();
                List<User> userfound;
                if(logisticUser != null){
                    userfound = [select Id,Email from User where Id =:logisticUser Limit 1];
                }
                System.debug('userfound-->'+userfound);
                if(!userfound.isEmpty()){
                    emailList.add(userfound[0].Email);
                }else{
                    emailList = logisticEmails.split(',');    
                }     
                
                OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
                if (oweaList.isEmpty()) {
                    System.debug('No OrgWideEmailAddress found.');
                    return;
                }
                if(emailList.isEmpty()) {
                    System.debug('No email addresses found.');
                    return;
                }
                EmailTemplate template1 = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Sample_Approved_By_Manager' LIMIT 1];
                EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Logistic_Email_Template_for_Sample_without_SLI' LIMIT 1];
                CustomNotificationType notifType2 = [ SELECT Id   FROM CustomNotificationType  WHERE DeveloperName = 'SampleApprovedByManager'  LIMIT 1];
                CustomNotificationType notifType1 = [ SELECT Id  FROM CustomNotificationType  WHERE DeveloperName = 'SampleRejectedByManager' LIMIT 1 ];
                List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
                List<Sample_Demo__c> sampleToUpdate = new List<Sample_Demo__c>();
                Map<Id, Sample_Demo__c> sampleMap = new Map<Id, Sample_Demo__c>();
                Set<String> sampleIdSet = new Set<String>();
                for(Sample_Demo__c eachSample : newRecords) {
                    sampleIdSet.add(eachSample.Id);
                }
                List<Sample_Demo__c> newList = [SELECT Id, Name, Approval_Status__c, Rejected_Reason__c, OwnerId, Owner.Name, Owner.Email, CTS_Assignee__c, CTS_Assignee__r.Name FROM Sample_Demo__c WHERE Id IN :sampleIdSet];
                for(Sample_Demo__c sample : newList) {
                    if(!sampleMap.containsKey(sample.Id)) {
                        sampleMap.put(sample.Id, sample);
                    }
                }
                for(Sample_Demo__c eachSample : newRecords) {
                    if(eachSample.Approval_Status__c == 'Approved' && eachSample.Approval_Status__c != oldRecordsMap.get(eachSample.Id).Approval_Status__c) {
                        if(eachSample.Sample_To_Be_Dispatched__c == 'Yes'){
                            Messaging.SingleEmailMessage mail1 = new Messaging.SingleEmailMessage();
                            Messaging.SingleEmailMessage mail2 = new Messaging.SingleEmailMessage();
                            String htmlBody = template.HtmlValue;
                            htmlBody = htmlBody
                                .replace('{!Sample_Demo__c.Name}', eachSample.Name)
                                .replace('{!Sample_Demo__c.Id}', eachSample.Id)
                                .replace('{!Label.Instance_URL}', instanceURL);
                            String subject = template.Subject
                                .replace('{!Sample_Demo__c.Name}', eachSample.Name);
                            mail1.setToAddresses(emailList);
                            mail1.setTemplateId(template.Id);
                            mail1.setSubject(subject);
                            mail1.setHtmlBody(htmlBody);
                            mail1.setOrgWideEmailAddressId(oweaList[0].Id);
                            mail1.setSaveAsActivity(true);
                            mail1.setWhatId(eachSample.Id);
                            emails.add(mail1);
                            String htmlBody1 = template.HtmlValue;
                            htmlBody1 = htmlBody1
                                .replace('{!Sample_Demo__c.OwnerFullName}', sampleMap.get(eachSample.Id).Owner.Name != null ? sampleMap.get(eachSample.Id).Owner.Name : '')
                                .replace('{!Sample_Demo__c.Name}', sampleMap.get(eachSample.Id).Name != null ? sampleMap.get(eachSample.Id).Name : '')
                                .replace('{!Label.Instance_URL}', instanceURL != null ? instanceURL : '')
                                .replace('{!Sample_Demo__c.Id}', sampleMap.get(eachSample.Id).Id != null ? sampleMap.get(eachSample.Id).Id : '');
                            String subject1 = template.Subject
                                .replace('{!Sample_Demo__c.Name}', sampleMap.get(eachSample.Id).Name != null ? sampleMap.get(eachSample.Id).Name : '');
                            mail2.setToAddresses(new List<String> { sampleMap.get(eachSample.Id).Owner.Email });
                            mail2.setTemplateId(template.Id);
                            mail2.setSubject(subject);
                            mail2.setHtmlBody(htmlBody);
                            mail2.setOrgWideEmailAddressId(oweaList[0].Id);
                            mail2.setSaveAsActivity(true);
                            mail2.setWhatId(eachSample.Id);
                            emails.add(mail2);
                            Set<String> recepientIds = new Set<String>();
                            recepientIds.add(sampleMap.get(eachSample.Id).OwnerId);
                            Messaging.CustomNotification notification = new Messaging.CustomNotification();
                            notification.setTitle(sampleMap.get(eachSample.Id).Name + ' - Sample record has been approved by Manager');
                            notification.setBody('Tap to open and review.');
                            notification.setNotificationTypeId(notifType2.Id);
                            notification.setTargetId(sampleMap.get(eachSample.Id).Id);
                            notification.send(recepientIds);
                            Sample_Demo__c s = new Sample_Demo__c(Id = eachSample.Id, Logistic_Approval__c = 'Requested',Logistic_Assignee__c = logisticUser);
                            sampleToUpdate.add(s);
							System.debug('sampleToUpdate-->'+sampleToUpdate);
                        }else if(eachSample.Sample_To_Be_Dispatched__c == 'No'){
                            CTSSampleAssignment.assignJourneyOwnerBasisPincode(new List<Sample_Demo__c> { eachSample });
                        }
                    } 
                    if(eachSample.Approval_Status__c == 'Rejected' && eachSample.Approval_Status__c != oldRecordsMap.get(eachSample.Id).Approval_Status__c) {
                        System.debug('Approval Rejected..');
                        System.debug('eachSample.Logistic_Rejection_Reason__c==>'+eachSample.Logistic_Rejection_Reason__c);
                        
                        List<ProcessInstanceStep> steps = [SELECT Id, Actor.Name, StepStatus, Comments, CreatedDate FROM ProcessInstanceStep WHERE ProcessInstance.TargetObjectId = :eachSample.Id AND Comments != null  ORDER BY CreatedDate DESC];
                        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                        EmailTemplate template3 = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Sample_Rejected_By_Manager' LIMIT 1];
                        String htmlBody = template3.HtmlValue;
                        htmlBody = htmlBody
                            .replace('{!Sample_Demo__c.OwnerFullName}', sampleMap.get(eachSample.Id).Owner.Name != null ? sampleMap.get(eachSample.Id).Owner.Name : '')
                            .replace('{!Sample_Demo__c.Name}', sampleMap.get(eachSample.Id).Name != null ? sampleMap.get(eachSample.Id).Name : '')
                            .replace('{!Label.Instance_URL}', instanceURL != null ? instanceURL : '')
                            .replace('{!Sample_Demo__c.Rejected_Reason__c}', steps[0].Comments != null ? steps[0].Comments : '')
                            .replace('{!Sample_Demo__c.Id}', sampleMap.get(eachSample.Id).Id != null ? sampleMap.get(eachSample.Id).Id : '');
                        String subject = template3.Subject
                            .replace('{!Sample_Demo__c.Name}', sampleMap.get(eachSample.Id).Name != null ? sampleMap.get(eachSample.Id).Name : '');
                        mail.setToAddresses(new List<String> { sampleMap.get(eachSample.Id).Owner.Email });
                        mail.setTemplateId(template3.Id);
                        mail.setSubject(subject);
                        mail.setHtmlBody(htmlBody);
                        mail.setOrgWideEmailAddressId(oweaList[0].Id);
                        mail.setSaveAsActivity(true);
                        mail.setWhatId(eachSample.Id);
                        emails.add(mail);
                        Set<String> recepientIds = new Set<String>();
                        recepientIds.add(sampleMap.get(eachSample.Id).OwnerId);
                        Messaging.CustomNotification notification = new Messaging.CustomNotification();
                        notification.setTitle(sampleMap.get(eachSample.Id).Name + ' - Sample record has been rejected by Manager');
                        notification.setBody('Your lead has been rejected');
                        notification.setNotificationTypeId(notifType1.Id);
                        notification.setTargetId(sampleMap.get(eachSample.Id).Id);
                        // notification.setSenderId(sample[0].OwnerId);
                        notification.send(recepientIds);
                    }
                    if(eachSample.CTS_Approval_Status__c == 'Rejected' && eachSample.CTS_Approval_Status__c != oldRecordsMap.get(eachSample.Id).CTS_Approval_Status__c && eachSample.Sample_Asignee__c == 'CTS') {
                        EmailTemplate template2 = [ SELECT Id, HtmlValue, Subject  FROM EmailTemplate WHERE DeveloperName = 'Sample_Rejected_By_CTS' LIMIT 1  ];
                        String htmlBody = template2.HtmlValue;
                        String rejectedBy =(sampleMap.get(eachSample.Id).CTS_Assignee__r != null && sampleMap.get(eachSample.Id).CTS_Assignee__r.Name != null) ? sampleMap.get(eachSample.Id).CTS_Assignee__r.Name : 'CTS User';
                        htmlBody = htmlBody
                            .replace('{!Sample_Demo__c.OwnerFullName}', sampleMap.get(eachSample.Id).Owner.Name != null ? sampleMap.get(eachSample.Id).Owner.Name : '')
                            .replace('{!Sample_Demo__c.Name}', sampleMap.get(eachSample.Id).Name != null ? sampleMap.get(eachSample.Id).Name : '')
                            .replace('{!Sample_Demo__c.CTS_Assignee__r.Name}', rejectedBy)
                            .replace('{!Sample_Demo__c.Id}', sampleMap.get(eachSample.Id).Id);
                        String subject = template2.Subject
                            .replace('{!Sample_Demo__c.Name}', sampleMap.get(eachSample.Id).Name != null ? sampleMap.get(eachSample.Id).Name : '');
                        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                        mail.setToAddresses(new List<String>{ sampleMap.get(eachSample.Id).Owner.Email });
                        mail.setSubject(subject);
                        mail.setHtmlBody(htmlBody);
                        mail.setOrgWideEmailAddressId(oweaList.isEmpty() ? null : oweaList[0].Id);
                        mail.setSaveAsActivity(true);
                        mail.setWhatId(eachSample.Id);
                        emails.add(mail);
                    }
                }
                if (!emails.isEmpty()) {
                    System.debug('Sending ' + emails.size() + ' emails.');
                    Messaging.sendEmail(emails);
                } else {
                    System.debug('No emails to send.');
                }
                if (!sampleToUpdate.isEmpty()) {
                    update sampleToUpdate;
                    Set<String> sampleIds = new Set<String>();
                    for(Sample_Demo__c s : sampleToUpdate) {
                        sampleIds.add(s.Id);
                    }
                    updateSamples(sampleIds);
                } else {
                    System.debug('samples to update ===> ' + sampleToUpdate);
                }
            }
            catch(Exception e) {
                System.debug('Email send error ===> Line: ' + e.getLineNumber() + ' | Message: ' + e.getMessage());
            }
        }
        return;
    }
    
    @future
    public static void updateSamples(Set<String> sampleIdToUpdate) {
        try {
            List<Sample_Demo__c> sampleToUpdate = [SELECT Id, Logistic_Approval__c FROM Sample_Demo__c WHERE Id IN :sampleIdToUpdate];
            if(!sampleToUpdate.isEmpty()) {
                for(Sample_Demo__c s: sampleToUpdate) {
                    s.Logistic_Approval__c = 'Requested';
                }
                update sampleToUpdate;
            } else {
                System.debug('No samples to update.');
            }
        } catch(Exception e) {
            System.debug('Error in update samples ===> Line: ' + e.getLineNumber() + ' | Message: ' + e.getMessage());
        }
    }
    
    public static void checkCTSassigneeBandWidth(List<Sample_Demo__c> newRecords, Map<Id, Sample_Demo__c> oldRecordsMap) {
        // System.debug('newRecords ===> ' + newRecords);
        // if(!newRecords.isEmpty()) {
        //     Set<String> ctsIds = new Set<String>();
        //     Map<String, List<Sample_Demo__c>> ctsXassignedSamples = new Map<String, List<Sample_Demo__c>>();
        //     try {
        //         for(Sample_Demo__c sd : newRecords) {
        //             if(sd.CTS_Assignee__c != null && sd.CTS_Assignee__c != oldRecordsMap.get(sd.Id).CTS_Assignee__c) {
        //                 System.debug('sd.CTS_Assignee__c ===> ' + sd.CTS_Assignee__c);
        //                 ctsIds.add(sd.CTS_Assignee__c);
        //             }
        //         }
        //         System.debug('ctsIds ===> ' + ctsIds);
        //         if(!ctsIds.isEmpty()) {
        //             List<Sample_Demo__c> sampleAssignedToday = [SELECT Id, Name, OwnerId, CTS_Assignee__r.Name, CTS_Assignee__c, CTS_Assignee__r.ManagerId,  CTS_Assignee__r.Manager.Email, CTS_Assignee__r.Manager.Name, Logistic_Assignee__c, Sample_Asignee__c, CTS_Assignment_Date__c, CTS_Assigned__c, Logistic_Approval__c, Ship_To__PostalCode__s,CreatedDate FROM Sample_Demo__c WHERE CTS_Assignee__c IN :ctsIds AND CTS_Assigned__c = true AND Sample_Asignee__c = 'CTS' AND CTS_Assignment_Date__c = :System.today()];
        //             System.debug('sampleAssignedToday ===> ' + sampleAssignedToday);
        //             if(!sampleAssignedToday.isEmpty()) {
        //                 for(Sample_Demo__c s : sampleAssignedToday) {
        //                     if(!ctsXassignedSamples.containsKey(s.CTS_Assignee__c)) {
        //                         ctsXassignedSamples.put(s.CTS_Assignee__c, new List<Sample_Demo__c>());
        //                     }
        //                     ctsXassignedSamples.get(s.CTS_Assignee__c).add(s);
        //                 }
        //                 System.debug('ctsXassignedSamples ===> ' + ctsXassignedSamples);
        //                 for(Sample_Demo__c s_d : newRecords) {
        //                     System.debug('ctsXassignedSamples.get(s_d.CTS_Assignee__c).size() ===>' + ctsXassignedSamples.get(s_d.CTS_Assignee__c).size());
        //                     if(s_d.CTS_Assignee__c != null 
        //                         && s_d.CTS_Assignee__c != oldRecordsMap.get(s_d.Id).CTS_Assignee__c 
        //                         && ctsXassignedSamples.get(s_d.CTS_Assignee__c).size() >= 2) {
        //                             s_d.addError('You have already assigned 2 samples today to this user!');
        //                     }
        //                 }
        //             }
        //         }
        //     } catch(Exception e) {
        //         System.debug('Error in checkCTSassigneeBandWidth ===> Line: ' + e.getLineNumber() + ' | Message: ' + e.getMessage());
        //     }
        // }
    }
    public static void checkCommentsOnRejection(Map<Id,Sample_Demo__c> newRecords, Map<Id, Sample_Demo__c> oldRecordsMap){
        if(newRecords.isEmpty()){
            return;
        }
    
        Set<Id> rejectedIds = new Set<Id>();
        for(Sample_Demo__c sample : newRecords.values()){
            Sample_Demo__c oldSam = oldRecordsMap.get(sample.Id);
            if(sample.Approval_Status__c == 'Rejected' && sample.Approval_Status__c != oldSam.Approval_Status__c){
                rejectedIds.add(sample.Id);
            }
        }
    
        if(rejectedIds.isEmpty()){
            return;
        }
    
        Map<Id, ProcessInstanceStep> latestStepByRecordId = new Map<Id, ProcessInstanceStep>();
        for(ProcessInstanceStep step : [
            SELECT Id, Comments, CreatedDate, ProcessInstance.TargetObjectId
            FROM ProcessInstanceStep
            WHERE ProcessInstance.TargetObjectId IN :rejectedIds
            ORDER BY CreatedDate DESC
        ]){
            Id targetId = step.ProcessInstance.TargetObjectId;
            if(!latestStepByRecordId.containsKey(targetId)){
                latestStepByRecordId.put(targetId, step);   
            }
        }
    
        for(Id recId : rejectedIds){
            ProcessInstanceStep latestStep = latestStepByRecordId.get(recId);
            if(latestStep == null || String.isBlank(latestStep.Comments)){
                newRecords.get(recId).addError('Comments are mandatory when rejecting the sample.');
            }
        }
    }
}