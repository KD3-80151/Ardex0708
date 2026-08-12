/**
* @File Name : AccountApprovalHandler.cls
* @Description :
* @Author : Vamsi
* @Last Modified By :
* @Last Modified On : May 19, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | May 19, 2025 |   | Initial Version
**/

public without sharing class AccountApprovalHandler {

    @InvocableMethod(label='Send Account for Approval')
    public static List<ApprovalResult> sendForApproval(List<AccountInput> inputList) {
        System.debug('inputList==>'+inputList);
        List<ApprovalResult> results = new List<ApprovalResult>();

        for (AccountInput input : inputList) {
            ApprovalResult result = new ApprovalResult();
            System.debug('input==>'+input);
            System.debug('input.accountId==>'+input.accountId);
            try {
                if(input.accountId  != null){
                    
                    List<Account> accountRecord = [select Id,Proposed_division_code__c,OwnerId,Owner.Name,Owner.UserRoleId,Owner.UserRole.Id,Owner.UserRole.Name,Regional_Head_Approval_Status__c,Type from Account Where Id =: input.accountId Limit 1];
                    System.debug('accountRecord==>'+accountRecord);
                    if(!accountRecord.isEmpty()){
                       String divisionHead = '';
                       String regionalHead = '';
                       Id approverId;
                       String approvalName = '';
                        if(accountRecord[0].Proposed_division_code__c != ''){
                            if(accountRecord[0].Proposed_division_code__c == '22'){
                               
                                    divisionHead = getBusinessHeadApproverId(accountRecord[0].Owner.UserRoleId,'Divisional Head');
                                
                                 System.debug('divisionHead==>'+divisionHead);
                                 if(String.isBlank(divisionHead)){
                                    result.message = 'Divisional Head for This Division is not defined';
                                    results.add(result);
                                    return results;
                                 }else{
                                    approverId = divisionHead;
                                    approvalName = 'DH_Approval';
                                 }
                            }else{
                                System.debug('accountRecord[0].Owner.UserRoleId==>'+accountRecord[0].Owner.UserRoleId);
                                if(accountRecord[0].Type == 'Specifier'){
                                    regionalHead =  getBusinessHeadApproverId(accountRecord[0].Owner.UserRoleId,'National Head - Specifications'); // '005fs00000008VRAAY'; Isha Regional Head
                                }else if (accountRecord[0].Type == 'Contractor' || accountRecord[0].Type == 'Client') {
                                      regionalHead =  getBusinessHeadApproverId(accountRecord[0].Owner.UserRoleId,'Regional Head'); // '005fs00000008VRAAY'; Isha Regional Head
                                }
                               
                                System.debug('regionalHead==>'+regionalHead);
                                if(String.isBlank(regionalHead)){
                                    result.message = 'Regional Head for This Division is not defined';
                                    results.add(result);
                                    return results;
                                 }else{
                                      approverId = regionalHead;
                                      approvalName = 'Branch_Accountant_Approval_Process';
                                 }
                            }

                            System.debug('approvalName==>'+approvalName);

                            // Submit for approval
                            Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
                            req.setObjectId(input.accountId);
                            req.setSubmitterId(UserInfo.getUserId());
                            // req.setComments(approvalName);
                            req.setNextApproverIds(new Id[] { approverId });
                            req.setSkipEntryCriteria(false);

                            Approval.ProcessResult approvalResult = Approval.process(req);

                            if (approvalResult.isSuccess()) {
                                result.message = 'Account ' +  ' submitted for approval successfully.';
                                sendApprovalEmail(input.accountId,approverId,approvalName);
                                List<Task> taskRecord = [select Id,Status,WhatId,OwnerId  from Task where Subject = 'Submit Account for Branch Assignment Approval' and WhatId =:input.accountId Limit 1];
                                taskRecord[0].Status = 'Completed';
                                update taskRecord;
                                
                               
                                
                                

                            } else {
                                result.message = 'Failed to submit Account ' + input.accountId + ' for approval.';
                            }

                        }

                        

                    }

                

                }

                
               

            } catch (Exception ex) {
                result.message = 'Error for Account ' + input.accountId + ': ' + ex.getMessage();
            }

            results.add(result);
        }

        return results;
    }

     public static Id getBusinessHeadApproverId(Id currentUserRoleId,String roleName) {
        System.debug('currentUserRoleId==>'+currentUserRoleId);
        if(!String.isBlank(currentUserRoleId)) {
            Map<Id,UserRole> userRoleMap = new Map<Id,UserRole>([SELECT Id, ParentRoleId, Name FROM UserRole]);
            System.debug('userRoleMap==>'+userRoleMap);
            if(userRoleMap.containsKey(currentUserRoleId)) {
                Id bhRoleId;
                System.debug('userRoleMap.get(currentUserRoleId)==>'+userRoleMap.get(currentUserRoleId));
                bhRoleId = getBusinessHeadIdRecursive(userRoleMap, userRoleMap.get(currentUserRoleId),roleName);
                system.debug('ld utility bhRoleId :: ' + bhRoleId);
                if(bhRoleId != null) {
                    List<User> bhUserList = [SELECT Id,Name FROM User WHERE UserRoleId =:bhRoleId AND IsActive = TRUE];
                    System.debug('bhUserList====>'+bhUserList);
                    if(!bhUserList.isEmpty()) {
                        return bhUserList[0].Id;
                    }else {
                        Id mdRoleId = getMDIdRecursive(userRoleMap, userRoleMap.get(bhRoleId));
                        if(mdRoleId != null) {
                            List<User> mdUserList = [SELECT Id FROM User WHERE UserRoleId =:mdRoleId AND IsActive = TRUE];
                            if(!mdUserList.isEmpty()) {
                                return mdUserList[0].Id;
                            }
                        }
                    }
                }
            }
        }
        return null;
    }

    public static Id getMDIdRecursive(Map<Id,UserRole> userRoleMap, UserRole currentRole) {
        if(currentRole.ParentRoleId != null && userRoleMap.get(currentRole.ParentRoleId).Name != null && userRoleMap.get(currentRole.ParentRoleId).Name.containsIgnoreCase('Managing Director')) {
            return userRoleMap.get(currentRole.ParentRoleId).Id;
        }else if(currentRole.ParentRoleId != null){
            return getMDIdRecursive(userRoleMap, userRoleMap.get(currentRole.ParentRoleId));
        }else {
            return null; //TOP Role - CEO.
        }
    }


    Public static Id getBusinessHeadIdRecursive(Map<Id,UserRole> userRoleMap, UserRole currentRole,String roleName) {
         system.debug('userRoleMap'+userRoleMap);
         system.debug('currentRole---->'+currentRole);
         system.debug('roleName'+roleName);
        System.debug('currentRole.ParentRoleId==>'+currentRole.ParentRoleId);
       // System.debug('userRoleMap.get(currentRole.ParentRoleId).Name==>'+userRoleMap.get(currentRole.ParentRoleId).Name);
        //System.debug('userRoleMap.get(currentRole.ParentRoleId).Name.containsIgnoreCase(roleName)==>'+userRoleMap.get(currentRole.ParentRoleId).Name.containsIgnoreCase(roleName));
         if(currentRole.ParentRoleId != null){
             if(currentRole.ParentRoleId != null && userRoleMap.get(currentRole.ParentRoleId).Name != null && userRoleMap.get(currentRole.ParentRoleId).Name.containsIgnoreCase(roleName) ) {
            return userRoleMap.get(currentRole.ParentRoleId).Id;
        }else if(currentRole.ParentRoleId != null){
            return getBusinessHeadIdRecursive(userRoleMap, userRoleMap.get(currentRole.ParentRoleId),roleName);
        }else {
            return null; //TOP Role - CEO.
        }
             
         }else{
             return null;
         }
        
    }

   

    public class AccountInput {
        @InvocableVariable(required=true)
        public Id accountId;
    }

    public class ApprovalResult {
        @InvocableVariable
        public String message;
    }
        @future
        public static void sendApprovalEmail(Id accountId, Id approverId ,String processName) {
        try {
            System.debug('accountId ==> ' + accountId);
            System.debug('approverId ==> ' + approverId);
            System.debug('processName-->'+processName);
    
            Account acc = [
                SELECT Name, Owner.Name 
                FROM Account 
                WHERE Id = :accountId
            ];
    
            OrgWideEmailAddress[] oweaList = [
                SELECT Id 
                FROM OrgWideEmailAddress  
                ORDER BY CreatedDate DESC 
                LIMIT 1
            ];
    
            EmailTemplate tmpl = [
                SELECT Id, HtmlValue
                FROM EmailTemplate 
                WHERE DeveloperName = 'Account_Approval' 
                LIMIT 1
            ];
            System.debug('tmpl ==> ' + tmpl);
    
            User approver = [
                SELECT Email, Name  
                FROM User 
                WHERE Id = :approverId 
                LIMIT 1
            ];
            System.debug('approver ==> ' + approver);
    
            String body = tmpl.HtmlValue;
            String prevApprovalName = processName;
            System.debug('prevApprovalName==>'+prevApprovalName);
            if(prevApprovalName == 'DH_Approval' || prevApprovalName == 'FINANCE' ){
                List<ProcessInstanceStep> stepsList =[SELECT Id, Actor.Name, StepStatus, Comments, CreatedDate,OriginalActorId,OriginalActor.Name,ProcessInstance.ProcessDefinition.DeveloperName
                                                        FROM ProcessInstanceStep
                                                        WHERE ProcessInstance.TargetObjectId = :acc.Id
                                                        AND Comments != null 
                                                        ORDER BY CreatedDate DESC LIMIT 1];
                if(!stepsList.isEmpty()){
                    if(stepsList[0].ProcessInstance.ProcessDefinition.DeveloperName == 'Branch_Accountant_Approval_Process' || stepsList[0].ProcessInstance.ProcessDefinition.DeveloperName == 'DH_Approval' || stepsList[0].ProcessInstance.ProcessDefinition.DeveloperName == 'FINANCE'){
                        prevApprovalName = stepsList[0].ProcessInstance.ProcessDefinition.DeveloperName;
                    }
                }
            }
            List<ProcessInstanceStep> steps = [
                SELECT Id, Actor.Name, StepStatus, Comments, CreatedDate,OriginalActorId,OriginalActor.Name,ProcessInstance.ProcessDefinition.DeveloperName
                FROM ProcessInstanceStep
                WHERE ProcessInstance.TargetObjectId = :acc.Id
               
                AND StepStatus = 'Approved'
                ORDER BY CreatedDate DESC LIMIT 1
            ];

             // AND Comments != null  AND  ProcessInstance.ProcessDefinition.DeveloperName = :prevApprovalName 
    
            String approvalComments = 'NA';
            String actualApprover = 'NA';
            System.debug('steps -----> '+steps);
            if (!steps.isEmpty()) {
                // for (ProcessInstanceStep step : steps) {
                //     approvalComments += step.Actor.Name + ' (' + step.CreatedDate.format() + ') - ' 
                //                         + step.StepStatus + ': ' 
                //                         + step.Comments + '<br/>';
                //     }
                //     System.debug('Steps[0] ---> '+steps[0]);
                    if(steps[0].Comments != null ){
                         actualApprover = steps[0].Actor != null ? steps[0].Actor.Name : '';
                        if(steps[0].ActorId  != null && ((String)steps[0].ActorId).startsWith('005')){
                            actualApprover = steps[0].OriginalActor != null ? steps[0].OriginalActor.Name : '';
                        }
                        approvalComments =steps[0].Comments;
                    }
            } else {
                approvalComments = '';
            }
            body = body.replace('{!Account.Name}', acc.Name);
            body = body.replace('{!Account.Owner}', acc.Owner.Name);
            body = body.replace('{!User.Name}', approver.Name);
            String accountUrl = System.URL.getOrgDomainUrl().toExternalForm() + '/' + acc.Id;
            body = body.replace('{!URLFOR($Action.Account.View, relatedTo.Id)}', accountUrl);
            body = body.replace('{!Approval.Comment}', approvalComments);
            body = body.replace('{!Approval.PrevApprover}',actualApprover);

             
             //New code for Approval status Update from Email
                    String vfBaseUrl = System.Label.Approval_Site_Base_Url + '/ApprovalCommentPage';
                    String approveUrl = vfBaseUrl + '?id=' + acc.Id + '&action=Approve' + '&status=' + EncodingUtil.urlEncode(processName, 'UTF-8');
                    String rejectUrl  = vfBaseUrl + '?id=' + acc.Id + '&action=Reject' + '&status=' + EncodingUtil.urlEncode(processName, 'UTF-8');
                    body = body.replace('{!ApproveUrl}', approveUrl);
                    body = body.replace('{!RejectUrl}', rejectUrl);
             // Till Here
   

    
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setToAddresses(new String[] { approver.Email });
            mail.setSubject('Approval Needed: ' + acc.Name);
            mail.setOrgWideEmailAddressId(oweaList[0].Id);
            mail.setHtmlBody(body);
            mail.setSaveAsActivity(true);
            mail.setWhatId(acc.Id);
    
            Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
            System.debug('Email Sent Successfully');
    
            CustomNotificationType cnType = [
                SELECT Id 
                FROM CustomNotificationType 
                WHERE DeveloperName = 'Account_Approval_Notification'
            ];
            Messaging.CustomNotification customntfc = new Messaging.CustomNotification();
            customntfc.setBody('Please Approve The Account ' + acc.Name);
            customntfc.setTitle('Approval Request');
            customntfc.setNotificationTypeId(cnType.Id);
            customntfc.setSenderId(UserInfo.getUserId());
            customntfc.setTargetId(accountId);
            customntfc.send(new Set<String>{ approverId });
    
            System.debug('Notification sent successfully');
            System.debug('approver id ==> ' + approverId);
    
        } catch (Exception e) {
            System.debug('@@@Exception: ' + e.getMessage());
        }
    }

    
    // @AuraEnabled
    // public static String submitForDivisionCodeApproval(Id accountId) {
    //     try {
    //         Account acc = [SELECT Id, Name,Division_Code__c  FROM Account WHERE Id = :accountId LIMIT 1];
    //         System.debug('acc====>'+acc);
    //         System.debug('acc divisioncode====>'+acc.Division_Code__c);
    //         User approver = [SELECT Id  FROM User WHERE UserRole.Name = 'Finance' and IsActive = true  LIMIT 1];
    //         System.debug('approver====>'+approver);
    //         Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
    //         req.setObjectId(acc.Id);
    //         req.setSubmitterId(UserInfo.getUserId());
    //         req.setProcessDefinitionNameOrId('Division_Code_Approval');
    //         req.setNextApproverIds(new Id[] { approver.Id }); 
    //         req.setSkipEntryCriteria(true);
    //         Approval.ProcessResult result = Approval.process(req);
    //         System.debug('result====>'+result);
    //         if (result.isSuccess()) {
    //             return 'Approval Process Submitted Successfully!';
    //         } else {
    //             return 'Failed to submit approval process: ' + result.getInstanceStatus();
    //         }
    //     }catch (Exception e) {
    //         System.debug('Error at LineNumber====>'+e.getLineNumber()+  +'Error Message=====>'+e.getMessage());
    //         return 'Exception occurred: ' + e.getMessage();
    //     }    
    // }

    /**
     * @description MODIFIED METHOD: Submits for approval and creates a task with selected codes.
     * @param accountId - The ID of the Account
     * @param selectedCodes - List of division codes selected by the user
     * @return String - Success or error message
     */
    @AuraEnabled
    public static String submitForDivisionCodeApproval(Id accountId, List<String> selectedCodes) {
        try {
            Account acc = [SELECT Id, Name, Division_Code__c FROM Account WHERE Id = :accountId LIMIT 1];
            User approver = [SELECT Id,Name,Email FROM User WHERE UserRole.Name = 'Finance' AND IsActive = true LIMIT 1];

            Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
            req.setObjectId(acc.Id);
            req.setSubmitterId(UserInfo.getUserId());
            req.setProcessDefinitionNameOrId('Division_Code_Approval');
            req.setNextApproverIds(new Id[] { approver.Id });
            req.setSkipEntryCriteria(true);
            
            String comments = 'Requested Division Codes: ' + String.join(selectedCodes, ', ');
            req.setComments(comments);

            Approval.ProcessResult result = Approval.process(req);

            if (result.isSuccess()) {
                
                try {
                    String taskCodes = String.join(selectedCodes, '; ');
                    Task newTask = new Task(
                        WhatId = acc.Id,
                        OwnerId = approver.Id,
                        Subject = 'Review Requested Division Codes',
                        Status = 'Not Started',
                        Requested_Division_Code__c = taskCodes
                    );
                    insert newTask;
                } catch (Exception e) {
                    System.debug('Failed to create task: ' + e.getMessage());
                }
                sendDivisionCodeApprovalEmail(acc.Id, approver.Id, 'Division_Code_Approval');
                return 'Approval Process Submitted Successfully!';
            } else {
                return 'Failed to submit approval process: ' + result.getInstanceStatus();
            }
        } catch (Exception e) {
            System.debug('Error at LineNumber====>' + e.getLineNumber() + ' +Error Message=====>' + e.getMessage());
            // return 'Exception occurred: ' + e.getMessage();
            String friendlyMessage = e.getMessage();
            if (e.getMessage().contains('ALREADY_IN_PROCESS')) {
                friendlyMessage = 'This record is already in an approval process. A record can only be in one process at a time.';
            }

            throw new AuraHandledException(friendlyMessage);
        }
    }


    /**
     * @description NEW METHOD: Fetches picklist values for a given field.
     * @return List<Map<String, String>> - List of label-value pairs for LWC
     */
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getDivisionCodePicklistValues() {
        try {
            List<Map<String, String>> options = new List<Map<String, String>>();
            Schema.DescribeFieldResult fieldResult = Account.Division_Code__c.getDescribe();
            List<Schema.PicklistEntry> ple = fieldResult.getPicklistValues();
            
            for (Schema.PicklistEntry p : ple) {
                options.add(new Map<String, String>{'label' => p.getLabel(), 'value' => p.getValue()});
            }
            return options;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    public static void sendDivisionCodeApprovalEmail(Id accountId, Id approverId, String processName) {
        try {
            Account acc = [
                SELECT Name, Owner.Name
                FROM Account
                WHERE Id = :accountId
            ];

            OrgWideEmailAddress[] oweaList = [
                SELECT Id
                FROM OrgWideEmailAddress
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];

            EmailTemplate tmpl = [
                SELECT Id, HtmlValue
                FROM EmailTemplate
                WHERE DeveloperName = 'Division_Code_Approval_Email' 
                LIMIT 1
            ];

            User approver = [
                SELECT Email, Name
                FROM User
                WHERE Id = :approverId
                LIMIT 1
            ];

            String body = tmpl.HtmlValue;

            String accountUrl = System.URL.getOrgDomainUrl().toExternalForm() + '/' + acc.Id;

            body = body.replace('{!Receiving_User.Name}', approver.Name);
            body = body.replace('{!Account.Name}', acc.Name);
            body = body.replace('{!Account.Link}', accountUrl);

            // Approve/Reject links, same pattern as sendApprovalEmail
            String vfBaseUrl = System.Label.Approval_Site_Base_Url + '/ApprovalCommentPage';
            String approveUrl = vfBaseUrl + '?id=' + acc.Id + '&action=Approve' + '&status=' + EncodingUtil.urlEncode(processName, 'UTF-8');
            String rejectUrl  = vfBaseUrl + '?id=' + acc.Id + '&action=Reject' + '&status=' + EncodingUtil.urlEncode(processName, 'UTF-8');
            body = body.replace('{!ApproveUrl}', approveUrl);
            body = body.replace('{!RejectUrl}', rejectUrl);

            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setToAddresses(new String[] { approver.Email });
            mail.setSubject('Division Code Approval Request: ' + acc.Name);
            mail.setOrgWideEmailAddressId(oweaList[0].Id);
            mail.setHtmlBody(body);
            mail.setSaveAsActivity(true);
            mail.setWhatId(acc.Id);

            Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
            System.debug('Division Code Approval Email Sent Successfully');

        } catch (Exception e) {
            System.debug('@@@Exception in sendDivisionCodeApprovalEmail: ' + e.getMessage());
        }
    }

}