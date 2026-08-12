public class OpportunityProductHandler {
    public static void updatePricingOnOpp(Map<Id,OpportunityLineItem> newOLIMap){
        try{
            Set<Id> oppIds = new Set<Id>();
            Id specRTId = [SELECT Id FROM RecordType WHERE SObjectType = 'Opportunity' AND DeveloperName = 'Specification' LIMIT 1].Id;
            // if(specRTId == null) return;
            System.debug('specRTId: ' + specRTId);
            for (OpportunityLineItem oli : newOLIMap.values()) {
                if (oli.OpportunityId != null) {
                    oppIds.add(oli.OpportunityId);
                }
            }
			Map<Id, Opportunity> oppIdXoppMap = new Map<Id, Opportunity>([SELECT Id, RecordTypeId, Opportunity__c, (SELECT Id, Product2.Name FROM OpportunityLineItems) FROM Opportunity WHERE Id IN :oppIds]);            
            List<Opportunity> oppToUpdate = new List<Opportunity>();
            for (Id oppId : oppIds) {
                if(oppIdXoppMap.containsKey(oppId) && (oppIdXoppMap.get(oppId).RecordTypeId != specRTId && oppIdXoppMap.get(oppId).Opportunity__c == null)) {
	                oppToUpdate.add(new Opportunity(Id = oppId, StageName = 'Pricing'));
                }
            }
            if(!oppToUpdate.isEmpty()){
                update oppToUpdate;
            }
        }catch(Exception e){
            System.debug('Error=========>'+e.getMessage()+'Line number======>'+e.getLineNumber());
        }
    }
    public static void sendApprovalToOpportuntiy(Map<Id,OpportunityLineItem> newOLIMap, Map<Id,OpportunityLineItem> qliListBefore){
        try{
            List<OpportunityLineItem> lineItemsList=[SELECT Id,ServiceDate,Product2.Name,ProductCode,Product2Id,Discount_Percenatge__c ,TotalPrice,Name,Quantity,OpportunityId,ListPrice,UnitPrice,PricebookEntryId,PricebookEntry.Regional_Head_Approval_Threshold__c,PricebookEntry.Division_Head_Approval_Thr__c,PricebookEntry.Sales_Head_Approval_Threshold__c,PricebookEntry.MD_Approval_Threshold__c FROM OpportunityLineItem WHERE Id IN :newOLIMap.keySet()];

            List<OpportunityLineItem> productsForApproval =[SELECT Id,ServiceDate,Discount_Percenatge__c,ProductCode,Product2Id,Product2.Name,TotalPrice,Name,Quantity,OpportunityId,ListPrice,UnitPrice,PricebookEntryId,PricebookEntry.Regional_Head_Approval_Threshold__c,PricebookEntry.Division_Head_Approval_Thr__c,PricebookEntry.Sales_Head_Approval_Threshold__c,PricebookEntry.MD_Approval_Threshold__c FROM OpportunityLineItem WHERE OpportunityId =:lineItemsList[0].OpportunityId AND Id NOT IN:newOLIMap.keySet()];
            Integer levelOfAppr = 0;
            System.debug('qliListBefore ===> ' + qliListBefore);
            for (OpportunityLineItem item : lineItemsList) {
                Integer level = 0;
                Decimal unitPrice = (Decimal)item.TotalPrice / (Decimal)item.Quantity;
                
                productsForApproval.add(item);
                if ((qliListBefore.containsKey(item.Id) && unitPrice != qliListBefore.get(item.Id).UnitPrice && unitPrice < item.ListPrice) || ((!qliListBefore.containsKey(item.Id)) && unitPrice < item.ListPrice)) {
                    Decimal regThreshold   = (Decimal)item.PricebookEntry.Regional_Head_Approval_Threshold__c;
                    Decimal divThreshold   = (Decimal)item.PricebookEntry.Division_Head_Approval_Thr__c;
                    Decimal salesThreshold = (Decimal)item.PricebookEntry.Sales_Head_Approval_Threshold__c;
                    
                    System.debug('---------------------------------------------');
                    System.debug('Unit Price: ' + unitPrice);
                    System.debug('List Price: ' + item.ListPrice);
                    System.debug('Regional Threshold: ' + regThreshold);
                    System.debug('Division Threshold: ' + divThreshold);
                    System.debug('Sales Head Threshold: ' + salesThreshold);
                    
                    if (unitPrice >= regThreshold) {
                        level = 1; 
                    } else if (unitPrice >= divThreshold) {
                        level = 2; 
                    } else if (unitPrice >= salesThreshold) {
                        level = 3; 
                    } else {
                        level = 4; 
                    }
                    
                    System.debug('Item approver level ========> ' + level);
                    
                    if (level > levelOfAppr) {
                        levelOfAppr = level;
                    }
                }
            }
            System.debug('Highest Approver levl=============>'+levelOfAppr);
            Date sixMonthsFromNow = System.today().addMonths(6);
            List<Opportunity> oppList=[
                SELECT Id, Name, Owner.UserRoleId, Owner.Name, Highest_Approver__c, Approval_Sent__c, MD_Approval_Status__c, 
                SH_Approval_Status__c, DH_Approval_Status__c, RH_Approval_Status__c, Owner.ManagerId, Owner.Manager.Email, 
                Owner.Manager.Name, Product_Expiration_Date__c, Initial_Product_Approval_Sent__c
                FROM Opportunity 
                WHERE Id =:lineItemsList[0].OpportunityId 
                LIMIT 1
            ];
            if(levelOfAppr>0 && oppList[0].Initial_Product_Approval_Sent__c == true){
                oppList[0].Highest_Approver__c=levelOfAppr==4?'Managing Director':levelOfAppr==3?'Sales Head':levelOfAppr==2?'Divisional Head':levelOfAppr==1?'Regional Head':'';
                oppList[0].RH_Approval_Status__c='Pending';
                oppList[0].DH_Approval_Status__c='Pending';
                oppList[0].SH_Approval_Status__c='Pending';
                oppList[0].MD_Approval_Status__c='Pending';
                oppList[0].Approval_Status__c='Pending';
                oppList[0].Final_Submit_for_Approval_Done__c=false;
                
                update oppList[0];
                System.debug('highest approver===========>'+oppList[0].Highest_Approver__c);
                System.debug('Opportunity=============>'+oppList[0]);
                
                
                // Sending Approval to Regional head
                Id regionalHead =   AccountApprovalHandler.getBusinessHeadApproverId(oppList[0].Owner.UserRoleId,'Regional Head'); 
                System.debug('regional head id===========>'+regionalHead);
                Approval.ProcessSubmitRequest req=new Approval.ProcessSubmitRequest();
                req.setObjectId(oppList[0].Id);
                req.setComments('Regional_Head_Approval_Process');
                req.setSubmitterId(UserInfo.getUserId());
                req.setNextApproverIds(new Id[]{regionalHead});
                
                Approval.ProcessResult approvalRequest=Approval.process(req);
                if(approvalRequest.isSuccess()){
                    System.debug('Approval sent Successfully====>');
                    List<User> approverUsers =[SELECT Id,Name,Email FROM USer WHERE Id=:regionalHead LIMIT 1];
                    System.debug('Approver Email======>'+approverUsers[0].Email);
                    EmailTemplate tmpl=[SELECT Id,Htmlvalue FROM EmailTemplate WHERE DeveloperName='Opportunity_Approval' LIMIT 1];
                    OrgWideEmailAddress[] oweaList=[SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
                    
                    String productTableHtml = buildProductTableHtml(productsForApproval);
                    String body=tmpl.HtmlValue;
                    body=body.replace('{!User.Name}',approverUsers[0].Name);
                    body=body.replace('{!Opportunity .Name}',oppList[0].Name);
                    body=body.replace('{!Opportunity .Owner}',oppList[0].Owner.Name);
                    body=body.replace('{!Approval.Comment}',' NA');
                    body=body.replace('{!PreviousApprover}',' NA');

                    body = body.replace('{!ProductTable}', productTableHtml);
                    
                    String oppUrl=System.URL.getOrgDomainUrl().toExternalForm()+'/'+oppList[0].Id;
                    body=body.replace('{!URLFOR($Action.Opportunity.View, relatedTo.Id)}',oppUrl);
                    //New code for Approval status Update from Email
                    String vfBaseUrl = System.Label.Approval_Site_Base_Url + '/ApprovalCommentPage';
                    String approveUrl = vfBaseUrl + '?id=' + oppList[0].Id + '&action=Approve' + '&status=' + EncodingUtil.urlEncode('Regional_Head_Approval_Process', 'UTF-8');
					String rejectUrl  = vfBaseUrl + '?id=' + oppList[0].Id + '&action=Reject' + '&status=' + EncodingUtil.urlEncode('Regional_Head_Approval_Process', 'UTF-8');
					body = body.replace('{!ApproveUrl}', approveUrl);
					body = body.replace('{!RejectUrl}', rejectUrl);
                    // Till Here 
                    Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
                    mail.setToAddresses(new String[]{approverUsers[0].Email});
                    mail.setOrgWideEmailAddressId(oweaList[0].Id);
                    mail.setSubject('Approval Needed For: '+oppList[0].Name);
                    mail.setSaveAsActivity(true);
                    mail.setHtmlBody(body);
                    mail.setWhatId(oppList[0].Id);      
                    
                    Messaging.sendEmail(new Messaging.SingleEmailMessage[]{mail});
                    System.debug('Email Sent successfully to the regional head');
                }
            }
            if(oppList[0].Product_Expiration_Date__c > sixMonthsFromNow && !(levelOfAppr > 0)) {
                if(oppList[0].Owner.ManagerId == null) {
                    System.debug('No manager associated this records owner.');
                    return;
                }
                if(oppList[0].Owner.Manager.Email == null) {
                    System.debug('Manger doesnt have any email specified.');
                    return;
                }
                if(oppList[0].Initial_Product_Approval_Sent__c == false) {
                    oppList[0].Initial_Product_Approval_Sent__c = true;
                    update oppList;
                }
                Approval.ProcessSubmitRequest req=new Approval.ProcessSubmitRequest();
                Id ownerId = [SELECT OwnerId FROM Opportunity WHERE Id = :oppList[0].Id LIMIT 1].OwnerId;
                req.setObjectId(oppList[0].Id);
                req.setComments('Expiry_date_approval_for_Manager');
                req.setProcessDefinitionNameOrId('Expiry_date_approval_for_Manager');
                req.setSubmitterId(UserInfo.getUserId());
                req.setNextApproverIds(new Id[]{oppList[0].Owner.ManagerId});
                if(UserInfo.getUserType() == 'Guest'){
                    req.setSubmitterId(ownerId);
                }
                
                Approval.ProcessResult approvalRequest=Approval.process(req);
                if(approvalRequest.isSuccess()){
                    System.debug('Approval sent Successfully====>');
                    System.debug('Approver Email======> ' + oppList[0].Owner.Manager.Email);
                    EmailTemplate tmpl=[SELECT Id,Htmlvalue FROM EmailTemplate WHERE DeveloperName='Opportunity_Approval' LIMIT 1];
                    OrgWideEmailAddress[] oweaList=[SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
                    
                    String productTableHtml = buildProductTableHtml(productsForApproval);
                    String body=tmpl.HtmlValue;
                    body=body.replace('{!User.Name}',oppList[0].Owner.Manager.Name);
                    body=body.replace('{!Opportunity .Name}',oppList[0].Name);
                    body=body.replace('{!Opportunity .Owner}',oppList[0].Owner.Name);
                    body=body.replace('{!Approval.Comment}',' NA');
                    body=body.replace('{!PreviousApprover}',' NA');
                    body = body.replace('{!ProductTable}', productTableHtml);
                    
                    String oppUrl=System.URL.getOrgDomainUrl().toExternalForm()+'/'+oppList[0].Id;
                    body=body.replace('{!URLFOR($Action.Opportunity.View, relatedTo.Id)}',oppUrl);
                    //New code for Approval status Update from Email
                    String vfBaseUrl = System.Label.Approval_Site_Base_Url + '/ApprovalCommentPage';
                    String approveUrl = vfBaseUrl + '?id=' + oppList[0].Id + '&action=Approve' + '&status=' + EncodingUtil.urlEncode('Expiry_date_approval_for_Manager', 'UTF-8');
					String rejectUrl  = vfBaseUrl + '?id=' + oppList[0].Id + '&action=Reject' + '&status=' + EncodingUtil.urlEncode('Expiry_date_approval_for_Manager', 'UTF-8');
					body = body.replace('{!ApproveUrl}', approveUrl);
					body = body.replace('{!RejectUrl}', rejectUrl);
                    // Till Here 
                    Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
                    mail.setToAddresses(new String[]{oppList[0].Owner.Manager.Email});
                    mail.setOrgWideEmailAddressId(oweaList[0].Id);
                    mail.setSubject('Approval Needed For: '+oppList[0].Name);
                    mail.setSaveAsActivity(true);
                    mail.setWhatId(oppList[0].Id);
                    mail.setHtmlBody(body);
                    
                    Messaging.sendEmail(new Messaging.SingleEmailMessage[]{mail});
                    System.debug('Email Sent successfully to the manager');
                }
            }
        }catch(Exception e){
            System.debug('Error=========>'+e.getMessage()+'Line number======>'+e.getLineNumber());
        }
    }
    
    /* public static void sendApprovalToOpportuntiyOnUpdate(Map<Id,OpportunityLineItem> oldOLIMap,Map<Id,OpportunityLineItem> newOLIMap){
        try{
            Set<Id> lISet=new Set<Id>();
            for(Id id:newOLIMap.keySet()){
                if(newOLIMap.get(id).Quantity != oldOLIMap.get(id).Quantity || newOLIMap.get(id).UnitPrice != oldOLIMap.get(id).UnitPrice){
                    lISet.add(id);
                }
            }
            
            List<OpportunityLineItem> lineItemsList=[SELECT Id,TotalPrice,Product2.Name,Discount_Percenatge__c,ServiceDate,ProductCode,Product2Id,Name,Quantity,OpportunityId,ListPrice,UnitPrice,PricebookEntryId,PricebookEntry.Regional_Head_Approval_Threshold__c,PricebookEntry.Division_Head_Approval_Thr__c,PricebookEntry.Sales_Head_Approval_Threshold__c,PricebookEntry.MD_Approval_Threshold__c FROM OpportunityLineItem WHERE Id IN :lISet];
            List<OpportunityLineItem> productsForApproval =[SELECT Id,TotalPrice,Discount_Percenatge__c,ServiceDate,ProductCode,Product2Id,Product2.Name,Name,Quantity,OpportunityId,ListPrice,UnitPrice,PricebookEntryId,PricebookEntry.Regional_Head_Approval_Threshold__c,PricebookEntry.Division_Head_Approval_Thr__c,PricebookEntry.Sales_Head_Approval_Threshold__c,PricebookEntry.MD_Approval_Threshold__c FROM OpportunityLineItem WHERE OpportunityId =:lineItemsList[0].OpportunityId AND Id NOT IN :lISet];
            Integer levelOfAppr = 0;
            
            for (OpportunityLineItem item : lineItemsList) {
                Integer level = 0;
                Decimal unitPrice = (Decimal)item.TotalPrice / (Decimal)item.Quantity;
                
                productsForApproval.add(item);
                if (unitPrice < item.ListPrice) {
                    Decimal regThreshold   = (Decimal)item.PricebookEntry.Regional_Head_Approval_Threshold__c;
                    Decimal divThreshold   = (Decimal)item.PricebookEntry.Division_Head_Approval_Thr__c;
                    Decimal salesThreshold = (Decimal)item.PricebookEntry.Sales_Head_Approval_Threshold__c;
                    
                    System.debug('---------------------------------------------');
                    System.debug('Unit Price: ' + unitPrice);
                    System.debug('List Price: ' + item.ListPrice);
                    System.debug('Regional Threshold: ' + regThreshold);
                    System.debug('Division Threshold: ' + divThreshold);
                    System.debug('Sales Head Threshold: ' + salesThreshold);
                    
                    if (unitPrice >= regThreshold) {
                        level = 1; 
                    } else if (unitPrice >= divThreshold) {
                        level = 2; 
                    } else if (unitPrice >= salesThreshold) {
                        level = 3; 
                    } else {
                        level = 4; 
                    }
                    
                    System.debug('Item approver level ========> ' + level);
                    
                    if (level > levelOfAppr) {
                        levelOfAppr = level;
                    }
                }
            }
            
            System.debug('---------------------------------------------');
            System.debug('Highest Approver Level =============> ' + levelOfAppr);
            
            if(levelOfAppr>0){
                List<Opportunity> oppList=[SELECT Id,Name,Owner.UserRoleId,Owner.Name,Highest_Approver__c,Approval_Sent__c,MD_Approval_Status__c,SH_Approval_Status__c,DH_Approval_Status__c,RH_Approval_Status__c FROM Opportunity WHERE Id =:lineItemsList[0].OpportunityId LIMIT 1];
                oppList[0].Highest_Approver__c=levelOfAppr==4?'Managing Director':levelOfAppr==3?'Sales Head':levelOfAppr==2?'Divisional Head':levelOfAppr==1?'Regional Head':'';
                oppList[0].RH_Approval_Status__c='Pending';
                oppList[0].DH_Approval_Status__c='Pending';
                oppList[0].SH_Approval_Status__c='Pending';
                oppList[0].MD_Approval_Status__c='Pending';
                oppList[0].Approval_Status__c='Pending';
                oppList[0].Final_Submit_for_Approval_Done__c=false;
                
                update oppList[0];
                System.debug('highest approver===========>'+oppList[0].Highest_Approver__c);
                System.debug('Opportunity=============>'+oppList[0]);
                
                
                // Sending Approval to Regional head
                Id regionalHead =   AccountApprovalHandler.getBusinessHeadApproverId(oppList[0].Owner.UserRoleId,'Regional Head'); 
                System.debug('regional head id===========>'+regionalHead);
                Approval.ProcessSubmitRequest req=new Approval.ProcessSubmitRequest();
                req.setObjectId(oppList[0].Id);
                req.setComments('Regional_Head_Approval_Process');
                req.setSubmitterId(UserInfo.getUserId());
                req.setNextApproverIds(new Id[]{regionalHead});
                
                Approval.ProcessResult approvalRequest=Approval.process(req);
                if(approvalRequest.isSuccess()){
                    System.debug('Approval sent Successfully====>');
                    List<User> approverUsers =[SELECT Id,Name,Email FROM USer WHERE Id=:regionalHead LIMIT 1];
                    System.debug('Approver Email======>'+approverUsers[0].Email);
                    EmailTemplate tmpl=[SELECT Id,Htmlvalue FROM EmailTemplate WHERE DeveloperName='Opportunity_Approval' LIMIT 1];
                    OrgWideEmailAddress[] oweaList=[SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
                    
                    String productTableHtml = buildProductTableHtml(productsForApproval);
                    String body=tmpl.HtmlValue;
                    body=body.replace('{!User.Name}',approverUsers[0].Name);
                    body=body.replace('{!Opportunity .Name}',oppList[0].Name);
                    body=body.replace('{!Opportunity .Owner}',oppList[0].Owner.Name);
                    body=body.replace('{!Approval.Comment}',' ');
                    body = body.replace('{!ProductTable}', productTableHtml);
                    
                    String oppUrl=System.URL.getOrgDomainUrl().toExternalForm()+'/'+oppList[0].Id;
                    body=body.replace('{!URLFOR($Action.Opportunity.View, relatedTo.Id)}',oppUrl);
                    
                    Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
                    mail.setToAddresses(new String[]{approverUsers[0].Email});
                    mail.setOrgWideEmailAddressId(oweaList[0].Id);
                    mail.setSubject('Approval Needed For: '+oppList[0].Name);
                    mail.setSaveAsActivity(true);
                    mail.setWhatId(oppList[0].Id);
                    mail.setHtmlBody(body);
                    
                    Messaging.sendEmail(new Messaging.SingleEmailMessage[]{mail});
                    System.debug('Email Sent successfully to the regionla head');
                    
                    
                }
                
                
            }
        }catch(Exception e){
            System.debug('Error=========>'+e.getMessage()+'Line Number===>'+e.getLineNumber());
        }
    } */
    @InvocableMethod(label='Send Approval To Next Approver')
    public static void sendApprovalToNextApprover(List<FlowInputWrapper> inputList){
        try{
            FlowInputWrapper inputs=inputList[0];
            String opportunityId=inputs.opportunityId;
            String approver=inputs.approverName;
            String processName=inputs.processName;
            String roleId=inputs.roleId;
            
            System.debug('Opportunity Id==========>'+opportunityId);
            System.debug('Approver name===========>'+approver);
            System.debug('Process Name============>'+processName);
            System.debug('roleId==================>'+roleId);
            
            if(opportunityId!=null && approver!=null &&processName!=null){
                Id ownerId = [SELECT OwnerId FROM Opportunity WHERE Id = :opportunityId LIMIT 1].OwnerId;
                Id approverId =   AccountApprovalHandler.getBusinessHeadApproverId(roleId,approver); 
                System.debug('approverId ===========>'+approverId);
                Approval.ProcessSubmitRequest req=new Approval.ProcessSubmitRequest();
                req.setObjectId(opportunityId);
                req.setComments(processName);
                req.setSubmitterId(UserInfo.getUserId());
                req.setNextApproverIds(new Id[]{approverId});
                if(UserInfo.getUserType() == 'Guest'){
                    List<ProcessInstanceWorkitem> workItems = [SELECT ActorId FROM ProcessInstanceWorkitem WHERE ProcessInstance.TargetObjectId =:opportunityId ORDER BY CreatedDate DESC LIMIT 1];
                    if(!workItems.isEmpty() && workItems[0].ActorId!=null){
                        req.setSubmitterId(workItems[0].ActorId);
                    }else{
                       req.setSubmitterId(ownerId);
                    }
                }

                
                
                System.debug('Opportunity Id==========>'+opportunityId);
                System.debug('Approver name===========>'+approver);
                System.debug('Process Name============>'+processName);
                System.debug('roleId==================>'+roleId);
                
                Approval.ProcessResult approvalRequest=Approval.process(req);
                if(approvalRequest.isSuccess()){
                    System.debug('Approval sent Successfully====>');
                    List<Opportunity> oppList=[SELECT Id,Name,Owner.UserRoleId,Owner.Name,Highest_Approver__c,Approval_Sent__c,MD_Approval_Status__c,SH_Approval_Status__c,DH_Approval_Status__c,RH_Approval_Status__c FROM Opportunity WHERE Id =:opportunityId LIMIT 1];
                    List<User> approverUsers =[SELECT Id,Name,Email FROM USer WHERE Id=:approverId LIMIT 1];
                    System.debug('Approver Email======>'+approverUsers[0].Email);
                    EmailTemplate tmpl=[SELECT Id,Htmlvalue FROM EmailTemplate WHERE DeveloperName='Opportunity_Approval' LIMIT 1];
                    OrgWideEmailAddress[] oweaList=[SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
                    
                    List<ProcessInstanceStep> steps = [ SELECT Id, Actor.Name, StepStatus, Comments, CreatedDate,OriginalActorId,OriginalActor.Name,ProcessInstance.ProcessDefinition.DeveloperName FROM ProcessInstanceStep WHERE ProcessInstance.TargetObjectId = :opportunityId AND Comments != null AND StepStatus ='Approved' ORDER BY CreatedDate DESC LIMIT 1];
                    
                    String approvalComments =!steps.isEmpty()?steps[0].Comments:'';
                    String actualApprover = ' NA';
                     if(steps[0].Comments != null ){
                         actualApprover = steps[0].Actor != null ? steps[0].Actor.Name : '';
                        if(steps[0].ActorId  != null && ((String)steps[0].ActorId).startsWith('005')){
                            actualApprover = steps[0].OriginalActor != null ? steps[0].OriginalActor.Name : '';
                        }
                    }
                    List<OpportunityLineItem> productsForApproval =[SELECT Id,ServiceDate,Discount_Percenatge__c,ProductCode,Product2Id,Product2.Name,TotalPrice,Name,Quantity,OpportunityId,ListPrice,UnitPrice,PricebookEntryId,PricebookEntry.Regional_Head_Approval_Threshold__c,PricebookEntry.Division_Head_Approval_Thr__c,PricebookEntry.Sales_Head_Approval_Threshold__c,PricebookEntry.MD_Approval_Threshold__c FROM OpportunityLineItem WHERE OpportunityId =:opportunityId];
                    String productTableHtml = buildProductTableHtml(productsForApproval);
                    String body=tmpl.HtmlValue;
                    body=body.replace('{!User.Name}',approverUsers[0].Name);
                    body=body.replace('{!Opportunity .Name}',oppList[0].Name);
                    body=body.replace('{!Opportunity .Owner}',oppList[0].Owner.Name);
                    body=body.replace('{!Approval.Comment}',approvalComments);
                    body=body.replace('{!PreviousApprover}',actualApprover);
                    body = body.replace('{!ProductTable}', productTableHtml);
                    
                    
                    String oppUrl=System.URL.getOrgDomainUrl().toExternalForm()+'/'+oppList[0].Id;
                    body=body.replace('{!URLFOR($Action.Opportunity.View, relatedTo.Id)}',oppUrl);
                    //New code for Approval status Update from Email
                    String vfBaseUrl = System.Label.Approval_Site_Base_Url + '/ApprovalCommentPage';
					String approveUrl = vfBaseUrl + '?id=' + opportunityId + '&action=Approve' + '&status=' + EncodingUtil.urlEncode(processName, 'UTF-8');
					String rejectUrl  = vfBaseUrl + '?id=' + opportunityId + '&action=Reject' + '&status=' + EncodingUtil.urlEncode(processName, 'UTF-8');
					body = body.replace('{!ApproveUrl}', approveUrl);
					body = body.replace('{!RejectUrl}', rejectUrl);
                    // Till Here 
                    
                    Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
                    mail.setToAddresses(new String[]{approverUsers[0].Email});
                    mail.setOrgWideEmailAddressId(oweaList[0].Id);
                    mail.setSubject('Approval Needed For: '+oppList[0].Name);
                    mail.setSaveAsActivity(true);
                    mail.setWhatId(oppList[0].Id);
                    mail.setHtmlBody(body);
                    
                    Messaging.sendEmail(new Messaging.SingleEmailMessage[]{mail});
                    System.debug('Email Sent successfully to the regionla head');
                }
            }     
        }catch(Exception e){
            System.debug('Error=========>'+e.getMessage()+'Line Number===>'+e.getLineNumber());
        }           
    }
    public class FlowInputWrapper{
        @InvocableVariable(Label='Opportuntiy Id')
        public String opportunityId;
        
        @InvocableVariable(Label='Approver Role Name')
        public String approverName;
        
        @InvocableVariable(Label='Approval Process Name')
        public String processName;
        
        @InvocableVariable(Label='User Role Id')
        public String roleId;
    }


    // =================================================================================
    // @author Abhilash D R
    // @AuraEnabled METHOD FOR SubmitForApprovalOnOpportunity LWC
    // =================================================================================
    @AuraEnabled(cacheable=false)
    public static String submitOppForApproval(Id opportunityId) {
        try {
            // 1. Query all line items for this opportunity
            List<OpportunityLineItem> lineItemsList = [
                SELECT Id, TotalPrice, Name, Quantity, OpportunityId, ListPrice, UnitPrice, PricebookEntryId,ServiceDate,Product2.Name,ProductCode,Discount_Percenatge__c,
                       PricebookEntry.Regional_Head_Approval_Threshold__c, 
                       PricebookEntry.Division_Head_Approval_Thr__c, 
                       PricebookEntry.Sales_Head_Approval_Threshold__c, 
                       PricebookEntry.MD_Approval_Threshold__c 
                FROM OpportunityLineItem 
                WHERE OpportunityId = :opportunityId
            ];
            
            if (lineItemsList.isEmpty()) {
                return 'No products found on this Opportunity to submit for approval.';
            }

            // 2. Call the new private helper method with all the line items
            String resultMessage = checkAndSubmitApproval(lineItemsList, true); 
            return resultMessage;

        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            if (e.getMessage().contains('ALREADY_IN_PROCESS')) {
                throw new AuraHandledException('This Opportunity is already in an approval process. Please wait for it to be completed or recalled.');
            }
            throw new AuraHandledException('Error: ' + e.getMessage() + ' at line ' + e.getLineNumber());
        }
    }

    // =================================================================================
    // @author Abhilash D R
    // PRIVATE HELPER METHOD
    // Contains existing original approval logic, now reusable and returns a status message.
    // =================================================================================
    private static String checkAndSubmitApproval(List<OpportunityLineItem> lineItemsToProcess, Boolean shouldUpdateStage) {
        
        if (lineItemsToProcess.isEmpty()) {
            return 'No line items provided for approval check.';
        }

        List<OpportunityLineItem> productsForApproval = new List<OpportunityLineItem>();
        Integer levelOfAppr = 0;

        for (OpportunityLineItem item : lineItemsToProcess) {
            Integer level = 0;
            if (item.Quantity == null || item.Quantity == 0) {
                continue;
            }
            
            Decimal unitPrice = (Decimal)item.TotalPrice / (Decimal)item.Quantity;
        
            productsForApproval.add(item);
            if (unitPrice < item.ListPrice) {
                Decimal regThreshold   = (item.PricebookEntry.Regional_Head_Approval_Threshold__c != null) ? (Decimal)item.PricebookEntry.Regional_Head_Approval_Threshold__c : 0;
                Decimal divThreshold   = (item.PricebookEntry.Division_Head_Approval_Thr__c != null) ? (Decimal)item.PricebookEntry.Division_Head_Approval_Thr__c : 0;
                Decimal salesThreshold = (item.PricebookEntry.Sales_Head_Approval_Threshold__c != null) ? (Decimal)item.PricebookEntry.Sales_Head_Approval_Threshold__c : 0;
        
                if (unitPrice >= regThreshold) {
                    level = 1; 
                } else if (unitPrice >= divThreshold) {
                    level = 2; 
                } else if (unitPrice >= salesThreshold) {
                    level = 3; 
                } else {
                    level = 4; 
                }
        
                if (level > levelOfAppr) {
                    levelOfAppr = level;
                }
            }
        }
        
        System.debug('Highest Approver level: ' + levelOfAppr);
        Date sixMonthsFromNow = System.today().addMonths(6);
        List<Opportunity> oppList = [
            SELECT Id, Name, Owner.UserRoleId, StageName, Owner.Name, Highest_Approver__c, Approval_Sent__c, 
            MD_Approval_Status__c, SH_Approval_Status__c, DH_Approval_Status__c, RH_Approval_Status__c, 
            Owner.ManagerId, Owner.Manager.Email, Owner.Manager.Name, Product_Expiration_Date__c 
            FROM Opportunity 
            WHERE Id = :lineItemsToProcess[0].OpportunityId 
            LIMIT 1
        ];
        if (levelOfAppr > 0) {
            Id oppId = lineItemsToProcess[0].OpportunityId;
            Opportunity oppToUpdate = oppList[0];
            if (shouldUpdateStage && oppToUpdate.StageName != 'Pricing') {
                oppToUpdate.StageName = 'Pricing';
            }
            oppToUpdate.Highest_Approver__c = levelOfAppr == 4 ? 'Managing Director' :
                                              levelOfAppr == 3 ? 'Sales Head' :
                                              levelOfAppr == 2 ? 'Divisional Head' : 'Regional Head';
            oppToUpdate.RH_Approval_Status__c = 'Pending';
            oppToUpdate.DH_Approval_Status__c = 'Pending';
            oppToUpdate.SH_Approval_Status__c = 'Pending';
            oppToUpdate.MD_Approval_Status__c = 'Pending';
            oppToUpdate.Approval_Status__c = 'Pending';
            oppToUpdate.Initial_Product_Approval_Sent__c = true;

            update oppToUpdate;
            
            Id regionalHead = AccountApprovalHandler.getBusinessHeadApproverId(oppToUpdate.Owner.UserRoleId, 'Regional Head'); 
            if (regionalHead == null) {
                throw new AuraHandledException('Could not find Regional Head approver. Please check configuration.');
            }
            
            Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
            req.setObjectId(oppToUpdate.Id);
            req.setComments('Regional_Head_Approval_Process');
            req.setSubmitterId(UserInfo.getUserId());
            req.setNextApproverIds(new Id[]{regionalHead});
            
            
            Approval.ProcessResult approvalRequest = Approval.process(req);
            
            if (approvalRequest.isSuccess()) {
                System.debug('Approval sent Successfully');
                
                List<User> approverUsers = [SELECT Id, Name, Email FROM User WHERE Id = :regionalHead LIMIT 1];
                if (approverUsers.isEmpty() || approverUsers[0].Email == null) {
                    System.debug('Approver found, but no email address. Skipping email.');
                    return 'Approval submitted to ' + oppToUpdate.Highest_Approver__c + ' (Could not send email).';
                }
                
                EmailTemplate tmpl = [SELECT Id, HtmlValue FROM EmailTemplate WHERE DeveloperName = 'Opportunity_Approval' LIMIT 1];
                OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
                
                if (oweaList.isEmpty()) {
                    System.debug('No Org Wide Email Address found. Skipping email.');
                    return 'Approval submitted to ' + oppToUpdate.Highest_Approver__c + ' (Could not send email).';
                }

                String productTableHtml = buildProductTableHtml(productsForApproval);

                String body = tmpl.HtmlValue;
                body = body.replace('{!User.Name}', approverUsers[0].Name);
                body = body.replace('{!Opportunity .Name}', oppToUpdate.Name);
                body = body.replace('{!Opportunity .Owner}', oppToUpdate.Owner.Name);
                body = body.replace('{!Approval.Comment}', ' ');
                body = body.replace('{!PreviousApprover}',' NA');
                body = body.replace('{!ProductTable}', productTableHtml);
                
                String oppUrl = System.URL.getOrgDomainUrl().toExternalForm() + '/' + oppToUpdate.Id;
                body = body.replace('{!URLFOR($Action.Opportunity.View, relatedTo.Id)}', oppUrl);
                String vfBaseUrl = System.Label.Approval_Site_Base_Url + '/ApprovalCommentPage';
				String approveUrl = vfBaseUrl + '?id=' + oppToUpdate.Id + '&action=Approve' + '&status=' + EncodingUtil.urlEncode('Regional_Head_Approval_Process', 'UTF-8');
				String rejectUrl  = vfBaseUrl + '?id=' + oppToUpdate.Id + '&action=Reject' + '&status=' + EncodingUtil.urlEncode('Regional_Head_Approval_Process', 'UTF-8');
				body = body.replace('{!ApproveUrl}', approveUrl);
				body = body.replace('{!RejectUrl}', rejectUrl);
                
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                mail.setToAddresses(new String[]{approverUsers[0].Email});
                mail.setOrgWideEmailAddressId(oweaList[0].Id);
                mail.setSubject('Approval Needed For: ' + oppToUpdate.Name);
                mail.setSaveAsActivity(true);
                mail.setWhatId(oppToUpdate.Id);
                mail.setHtmlBody(body);
                
                Messaging.sendEmail(new Messaging.SingleEmailMessage[]{mail});
                System.debug('Email Sent successfully to the regional head');

                return 'Approval submitted successfully to ' + oppToUpdate.Highest_Approver__c;

            } else {
                String errorMsg = 'Could not submit for approval. ';
                for (Database.Error err : approvalRequest.getErrors()) {
                    errorMsg += err.getMessage() + ' ';
                }
                throw new AuraHandledException(errorMsg);
            }
            
        }
        /* if(oppList[0].Product_Expiration_Date__c > sixMonthsFromNow && !(levelOfAppr > 0)) {
            if(oppList[0].Owner.ManagerId == null) {
                System.debug('No manager associated this records owner.');
                return 'No manager associated this records owner.';
            }
            if(oppList[0].Owner.Manager.Email == null) {
                System.debug('Manger doesnt have any email specified.');
                return 'Manger doesnt have any email specified.';
            }
            Approval.ProcessSubmitRequest req=new Approval.ProcessSubmitRequest();
            req.setObjectId(oppList[0].Id);
            req.setComments('Expiry_date_approval_for_Manager');
            req.setProcessDefinitionNameOrId('Expiry_date_approval_for_Manager');
            req.setSubmitterId(UserInfo.getUserId());
            req.setNextApproverIds(new Id[]{oppList[0].Owner.ManagerId});
            
            Approval.ProcessResult approvalRequest=Approval.process(req);
            if(approvalRequest.isSuccess()){
                System.debug('Approval sent Successfully====>');
                System.debug('Approver Email======> ' + oppList[0].Owner.Manager.Email);
                EmailTemplate tmpl=[SELECT Id,Htmlvalue FROM EmailTemplate WHERE DeveloperName='Opportunity_Approval' LIMIT 1];
                OrgWideEmailAddress[] oweaList=[SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
                
                String productTableHtml = buildProductTableHtml(productsForApproval);
                String body=tmpl.HtmlValue;
                body=body.replace('{!User.Name}',oppList[0].Owner.Manager.Name);
                body=body.replace('{!Opportunity .Name}',oppList[0].Name);
                body=body.replace('{!Opportunity .Owner}',oppList[0].Owner.Name);
                body=body.replace('{!Approval.Comment}',' ');
                body = body.replace('{!ProductTable}', productTableHtml);
                
                String oppUrl=System.URL.getOrgDomainUrl().toExternalForm()+'/'+oppList[0].Id;
                body=body.replace('{!URLFOR($Action.Opportunity.View, relatedTo.Id)}',oppUrl);
                
                Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
                mail.setToAddresses(new String[]{oppList[0].Owner.Manager.Email});
                mail.setOrgWideEmailAddressId(oweaList[0].Id);
                mail.setSubject('Approval Needed For: '+oppList[0].Name);
                mail.setSaveAsActivity(true);
                mail.setWhatId(oppList[0].Id);
                mail.setHtmlBody(body);
                
                Messaging.sendEmail(new Messaging.SingleEmailMessage[]{mail});
                System.debug('Email Sent successfully to the manager');
            }
            return 'Approval submitted successfully to manager.';
        } */
        else {
            return 'No approval required for this Opportunity.';
        }
    }

    // =================================================================================
    // --- NEW PRIVATE HELPER METHOD TO BUILD THE TABLE ---
    // =================================================================================
    /**
    * @author Abhilash D R
    * @description Builds the complete HTML table for a given list of products.
    * @param lineItemsToShow The list of OpportunityLineItems to display.
    * @return String The complete HTML table structure.
    */
    private static String buildProductTableHtml(List<OpportunityLineItem> lineItemsToShow) {
        String productTableHtml = '<hr style="border:none; border-top:1px solid #eaeaea; margin:20px 0;">';
        productTableHtml += '<p style="font-size:14px; margin:6px 0; color:#444;"><strong>Products for Approval:</strong></p>';
        
        // If no products, return a message.
        if (lineItemsToShow.isEmpty()) {
            return '<p style="font-size:14px; margin:6px 0; color:#444;">No products require approval.</p>';
        }

        // Start building the table HTML
        productTableHtml = '<table width="100%" cellpadding="0" cellspacing="0" style="border-collapse: collapse; margin-top: 10px;">';
        productTableHtml += '<thead>';
        productTableHtml += '<tr style="background-color: #f6f6f7;">';
        productTableHtml += '<th style="padding: 8px; text-align: left; font-size: 13px; color: #333;">Product Name</th>';
        productTableHtml += '<th style="padding: 8px; text-align: center; font-size: 13px; color: #333;">Code</th>';
        productTableHtml += '<th style="padding: 8px; text-align: center; font-size: 13px; color: #333;">Quantity</th>';
        productTableHtml += '<th style="padding: 8px; text-align: center; font-size: 13px; color: #333;">List Price</th>';
        productTableHtml += '<th style="padding: 8px; text-align: right; font-size: 13px; color: #333;">Sales Price</th>';
        productTableHtml += '<th style="padding: 8px; text-align: center; font-size: 13px; color: #333;">Discount %</th>';
        productTableHtml += '<th style="padding: 8px; text-align: center; font-size: 13px; color: #333;">Date</th>';
        productTableHtml += '</tr>';
        productTableHtml += '</thead>';
        productTableHtml += '<tbody>';

        // Add a row for each product
        for (OpportunityLineItem oli : lineItemsToShow) {
            
            // Calculate the actual sales price
            Decimal salesPrice = 0.00;
            if (oli.Quantity != null && oli.Quantity != 0 && oli.TotalPrice != null) {
                salesPrice = ((Decimal)oli.TotalPrice / (Decimal)oli.Quantity).setScale(2);
            } else if (oli.UnitPrice != null) {
                // Fallback to UnitPrice if quantity is zero
                salesPrice = oli.UnitPrice.setScale(2);
            }

            productTableHtml += '<tr style="border-bottom:1px solid #eaeaea;">';
            productTableHtml += '<td style="padding:8px;">' + (oli.Product2.Name != null ? oli.Product2.Name : '') + '</td>';
            productTableHtml += '<td style="padding:8px; text-align:center;">' + (oli.ProductCode != null ? oli.ProductCode : '') + '</td>';
            productTableHtml += '<td style="padding:8px; text-align:center;">' + (oli.Quantity != null ? oli.Quantity : 0) + '</td>';
            productTableHtml += '<td style="padding:8px; text-align:center;">' + (oli.ListPrice != null ? oli.ListPrice : 0) + '</td>';
            productTableHtml += '<td style="padding:8px; text-align:right;">' + String.valueOf(salesPrice) + '</td>';
            productTableHtml += '<td style="padding:8px; text-align:center;">' + (oli.Discount_Percenatge__c != null ? oli.Discount_Percenatge__c : 0) + '</td>';
            productTableHtml += '<td style="padding:8px; text-align:center;">' + (oli.ServiceDate != null ? String.valueOf(oli.ServiceDate) : '') + '</td>';
            productTableHtml += '</tr>';
        }

        // Close the tags
        productTableHtml += '</tbody>';
        productTableHtml += '</table>';

        return productTableHtml;
    }
    public static void callSubmitForApproval(Map<Id,OpportunityLineItem> opplineItemsMap, Map<Id,OpportunityLineItem> qliListBefore){
        Set<Id> oppIds = new Set<Id>();
        for (OpportunityLineItem oli : opplineItemsMap.values()) {
            if (oli.OpportunityId != null) {
                oppIds.add(oli.OpportunityId);
            }
        }

        if (!oppIds.isEmpty()) {
            // 2. Find all *other* products on these Opps
            System.debug('oppIds: ' + oppIds);
            System.debug('opplineItemsMap: ' + opplineItemsMap);
            System.debug('opplineItemsMap.values(): ' + opplineItemsMap.values());
            System.debug('opplineItemsMap.keySet(): ' + opplineItemsMap.keySet());
            Map<Id, OpportunityLineItem> existingOlis = new Map<Id, OpportunityLineItem>([
                SELECT Id, OpportunityId 
                FROM OpportunityLineItem 
                WHERE OpportunityId IN :oppIds 
                // AND Id NOT IN :opplineItemsMap.keySet() // Exclude the ones being inserted
            ]);

            // 3. Find which Opps already have products
            Set<Id> oppsWithExistingProducts = new Set<Id>();
            for (OpportunityLineItem existingOli : existingOlis.values()) {
                oppsWithExistingProducts.add(existingOli.OpportunityId);
            }

            // 4. Create a new map to pass to the handler,
            //    containing *only* the new products for those Opps
            Map<Id, OpportunityLineItem> olisForApproval = new Map<Id, OpportunityLineItem>();
            for (OpportunityLineItem newOli : opplineItemsMap.values()) {
                if (oppsWithExistingProducts.contains(newOli.OpportunityId)) {
                    olisForApproval.put(newOli.Id, newOli);
                }
            }
            // 5. Only call the handler if this new map is not empty
            if (!olisForApproval.isEmpty()) {
                OpportunityProductHandler.sendApprovalToOpportuntiy(olisForApproval, qliListBefore);
            }
        }
    }



    public static void updateOpportunityStage(List<OpportunityLineItem> newList) {
        if(newList.isEmpty()) return;

         Set<Id> oppIds = new Set<Id>();
        for (OpportunityLineItem oli : newList) {
            if (oli.OpportunityId != null) {
                oppIds.add(oli.OpportunityId);
            }
        }

        if (oppIds.isEmpty()) return;

        List<Opportunity> oppList = [SELECT Id, StageName, Proposal_Uploaded__c, RecordTypeId FROM Opportunity WHERE Id IN :oppIds];

        Id specRTId = [SELECT Id FROM RecordType WHERE SObjectType = 'Opportunity' AND DeveloperName = 'Specification' LIMIT 1].Id;
        if(specRTId == null) return;
        List<Opportunity> oppsToUpdate = new List<Opportunity>();

        for (Opportunity opp : oppList) {
            if (opp.Proposal_Uploaded__c == true && opp.RecordTypeId == specRTId && opp.StageName != 'Proposal Submission') {
                opp.StageName = 'Proposal Submission';
                oppsToUpdate.add(opp);
            }
        }

        if (!oppsToUpdate.isEmpty()) {
            update oppsToUpdate;
        }
    }
}