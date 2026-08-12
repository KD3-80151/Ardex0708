public class EstimateLineItemHandler {
    public static void sendApprovalToOpportuntiy(Map<Id,QuoteLineItem> newOLIMap){
        try{
            List<QuoteLineItem> lineItemsList=[SELECT Id,Discount_Percenatge__c,ServiceDate,LineNumber,Product2Id,Product2.Name,Product2.ProductCode,TotalPrice,Quantity,ListPrice,UnitPrice,PricebookEntryId,PricebookEntry.Regional_Head_Approval_Threshold__c,PricebookEntry.Division_Head_Approval_Thr__c,PricebookEntry.Sales_Head_Approval_Threshold__c,PricebookEntry.MD_Approval_Threshold__c,QuoteId FROM QuoteLineItem WHERE Id IN :newOLIMap.keySet()];
            
            List<QuoteLineItem> productsForApproval =[SELECT Id,Discount_Percenatge__c,LineNumber,ServiceDate,Product2Id,Product2.Name,Product2.ProductCode,TotalPrice,Quantity,ListPrice,UnitPrice,PricebookEntryId,PricebookEntry.Regional_Head_Approval_Threshold__c,PricebookEntry.Division_Head_Approval_Thr__c,PricebookEntry.Sales_Head_Approval_Threshold__c,PricebookEntry.MD_Approval_Threshold__c,QuoteId FROM QuoteLineItem WHERE QuoteId=:lineItemsList[0].QuoteId AND Id NOT IN :newOLIMap.keySet()];
            Integer levelOfAppr = 0;
            
            for (QuoteLineItem item : lineItemsList) {
                Integer level = 0;
                Decimal unitPrice = (Decimal)item.TotalPrice / (Decimal)item.Quantity;
                System.debug('Total Price '+item.TotalPrice);
                System.debug('Quantity '+item.Quantity);
                System.debug('unitprice '+unitPrice);
                if (unitPrice < item.ListPrice) {
                    productsForApproval.add(item);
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
            if(levelOfAppr>0){
                List<Quote> oppList=[SELECT Id,Name,Owner.UserRoleId,Owner.Name,Highest_Approver__c,Approval_Sent__c,MD_Approval_Status__c,SH_Approval_Status__c,DH_Approval_Status__c,RH_Approval_Status__c FROM Quote WHERE Id =:lineItemsList[0].QuoteId LIMIT 1];
                oppList[0].Highest_Approver__c=levelOfAppr==4?'Managing Director':levelOfAppr==3?'Sales Head':levelOfAppr==2?'Divisional Head':levelOfAppr==1?'Regional Head':'';
                oppList[0].RH_Approval_Status__c='Pending';
                oppList[0].DH_Approval_Status__c='Pending';
                oppList[0].SH_Approval_Status__c='Pending';
                oppList[0].MD_Approval_Status__c='Pending';
                oppList[0].Estimate_Approval_Status__c='Pending';
                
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
                    EmailTemplate tmpl=[SELECT Id,Htmlvalue FROM EmailTemplate WHERE DeveloperName='Estimate_Approval_Tempalte' LIMIT 1];
                    OrgWideEmailAddress[] oweaList=[SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
                    
                    String productTableHtml = buildProductTableHtml(productsForApproval);
                    String body=tmpl.HtmlValue;
                    body=body.replace('{!User.Name}',approverUsers[0].Name);
                    body=body.replace('{!Opportunity .Name}',oppList[0].Name);
                    body=body.replace('{!Opportunity .Owner}',oppList[0].Owner.Name);
                    body=body.replace('{!Approval.Comment}',' ');
                    body=body.replace('{!PreviousApprover}',' NA');
                    body = body.replace('{!ProductTable}', productTableHtml);
                    
                    //New code for Approval status Update from Email
                    String vfBaseUrl = System.Label.Approval_Site_Base_Url + '/ApprovalCommentPage';
                    String approveUrl = vfBaseUrl + '?id=' + oppList[0].Id + '&action=Approve' + '&status=' + EncodingUtil.urlEncode('Regional_Head_Approval_Process', 'UTF-8');
					String rejectUrl  = vfBaseUrl + '?id=' + oppList[0].Id + '&action=Reject' + '&status=' + EncodingUtil.urlEncode('Regional_Head_Approval_Process', 'UTF-8');
					body = body.replace('{!ApproveUrl}', approveUrl);
					body = body.replace('{!RejectUrl}', rejectUrl);
                    // Till Here 
                    String oppUrl=System.URL.getOrgDomainUrl().toExternalForm()+'/'+oppList[0].Id;
                    body=body.replace('{!URLFOR($Action.Opportunity.View, relatedTo.Id)}',oppUrl);
                    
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
        }catch(Exception e){
            System.debug('Error=========>'+e.getMessage()+'Line number======>'+e.getLineNumber());
        }
    }
    
    public static void sendApprovalToOpportuntiyOnUpdate(Map<Id,QuoteLineItem> oldOLIMap,Map<Id,QuoteLineItem> newOLIMap){
        try{
            Set<Id> lISet=new Set<Id>();
            for(Id id:newOLIMap.keySet()){
                if(newOLIMap.get(id).Quantity != oldOLIMap.get(id).Quantity || newOLIMap.get(id).UnitPrice != oldOLIMap.get(id).UnitPrice){
                    lISet.add(id);
                }
            }
            
            List<QuoteLineItem> lineItemsList=[SELECT Id,Discount_Percenatge__c,TotalPrice,Product2Id,Product2.ProductCode,Product2.Name,LineNumber,Quantity,QuoteId,ListPrice,UnitPrice,PricebookEntryId,PricebookEntry.Regional_Head_Approval_Threshold__c,PricebookEntry.Division_Head_Approval_Thr__c,PricebookEntry.Sales_Head_Approval_Threshold__c,PricebookEntry.MD_Approval_Threshold__c FROM QuoteLineItem WHERE Id IN :lISet];
            
            List<QuoteLineItem> productsForApproval =[SELECT Id,Discount_Percenatge__c,LineNumber,ServiceDate,Product2Id,Product2.Name,Product2.ProductCode,TotalPrice,Quantity,ListPrice,UnitPrice,PricebookEntryId,PricebookEntry.Regional_Head_Approval_Threshold__c,PricebookEntry.Division_Head_Approval_Thr__c,PricebookEntry.Sales_Head_Approval_Threshold__c,PricebookEntry.MD_Approval_Threshold__c,QuoteId FROM QuoteLineItem WHERE QuoteId=:lineItemsList[0].QuoteId AND Id NOT IN :lISet];
            Integer levelOfAppr = 0;
            
            for (QuoteLineItem item : lineItemsList) {
                Integer level = 0;
                Decimal unitPrice = (Decimal)item.TotalPrice / (Decimal)item.Quantity;
                System.debug('Total Price '+item.TotalPrice);
                System.debug('Quantity '+item.Quantity);
                System.debug('unitprice '+unitPrice);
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
                List<Quote> oppList=[SELECT Id,Name,Owner.UserRoleId,Owner.Name,Highest_Approver__c,Approval_Sent__c,MD_Approval_Status__c,SH_Approval_Status__c,DH_Approval_Status__c,RH_Approval_Status__c FROM Quote WHERE Id =:lineItemsList[0].QuoteId LIMIT 1];
                oppList[0].Highest_Approver__c=levelOfAppr==4?'Managing Director':levelOfAppr==3?'Sales Head':levelOfAppr==2?'Divisional Head':levelOfAppr==1?'Regional Head':'';
                oppList[0].RH_Approval_Status__c='Pending';
                oppList[0].DH_Approval_Status__c='Pending';
                oppList[0].SH_Approval_Status__c='Pending';
                oppList[0].MD_Approval_Status__c='Pending';
                oppList[0].Estimate_Approval_Status__c='Pending';
                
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
                    EmailTemplate tmpl=[SELECT Id,Htmlvalue FROM EmailTemplate WHERE DeveloperName='Estimate_Approval_Tempalte' LIMIT 1];
                    OrgWideEmailAddress[] oweaList=[SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
                    
                    String productTableHtml = buildProductTableHtml(productsForApproval);
                    String body=tmpl.HtmlValue;
                    body=body.replace('{!User.Name}',approverUsers[0].Name);
                    body=body.replace('{!Opportunity .Name}',oppList[0].Name);
                    body=body.replace('{!Opportunity .Owner}',oppList[0].Owner.Name);
                    body=body.replace('{!Approval.Comment}',' ');
                    body=body.replace('{!PreviousApprover}',' NA');
                    body = body.replace('{!ProductTable}', productTableHtml);
                    
                    //New code for Approval status Update from Email
                    String vfBaseUrl = System.Label.Approval_Site_Base_Url + '/ApprovalCommentPage';
                    String approveUrl = vfBaseUrl + '?id=' + oppList[0].Id + '&action=Approve' + '&status=' + EncodingUtil.urlEncode('Regional_Head_Approval_Process', 'UTF-8');
					String rejectUrl  = vfBaseUrl + '?id=' + oppList[0].Id + '&action=Reject' + '&status=' + EncodingUtil.urlEncode('Regional_Head_Approval_Process', 'UTF-8');
					body = body.replace('{!ApproveUrl}', approveUrl);
					body = body.replace('{!RejectUrl}', rejectUrl);
                    // Till Here 
                    String oppUrl=System.URL.getOrgDomainUrl().toExternalForm()+'/'+oppList[0].Id;
                    body=body.replace('{!URLFOR($Action.Opportunity.View, relatedTo.Id)}',oppUrl);
                    
                    Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
                    mail.setToAddresses(new String[]{approverUsers[0].Email});
                    mail.setOrgWideEmailAddressId(oweaList[0].Id);
                    mail.setSubject('Approval Needed For: '+oppList[0].Name);
                    mail.setSaveAsActivity(true);
                    mail.setHtmlBody(body);
                    mail.setWhatId(oppList[0].Id);
                    
                    Messaging.sendEmail(new Messaging.SingleEmailMessage[]{mail});
                    System.debug('Email Sent successfully to the regionla head');
                    
                    
                }
                
                
            }
        }catch(Exception e){
            System.debug('Error=========>'+e.getMessage()+'Line Number===>'+e.getLineNumber());
        }
    }

    private static String buildProductTableHtml(List<QuoteLineItem> lineItemsToShow) {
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
        for (QuoteLineItem oli : lineItemsToShow) {
            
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
            productTableHtml += '<td style="padding:8px; text-align:center;">' + (oli.Product2.ProductCode != null ? oli.Product2.ProductCode : '') + '</td>';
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
    @InvocableMethod(label='Send Estimate Approval To Next Approver')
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
                Id approverId =   AccountApprovalHandler.getBusinessHeadApproverId(roleId,approver); 
                Id ownerId = [SELECT OwnerId FROM Quote WHERE Id = :opportunityId LIMIT 1].OwnerId;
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
                    List<Quote> oppList=[SELECT Id,Name,Owner.UserRoleId,Owner.Name,Highest_Approver__c,Approval_Sent__c,MD_Approval_Status__c,SH_Approval_Status__c,DH_Approval_Status__c,RH_Approval_Status__c FROM Quote WHERE Id =:opportunityId LIMIT 1];
                    List<User> approverUsers =[SELECT Id,Name,Email FROM USer WHERE Id=:approverId LIMIT 1];
                    System.debug('Approver Email======>'+approverUsers[0].Email);
                    EmailTemplate tmpl=[SELECT Id,Htmlvalue FROM EmailTemplate WHERE DeveloperName='Estimate_Approval_Tempalte' LIMIT 1];
                    OrgWideEmailAddress[] oweaList=[SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
                    
                    List<ProcessInstanceStep> steps = [ SELECT Id, Actor.Name, StepStatus, Comments, CreatedDate,OriginalActorId,OriginalActor.Name,ProcessInstance.ProcessDefinition.DeveloperName FROM ProcessInstanceStep WHERE ProcessInstance.TargetObjectId = :opportunityId AND Comments != null AND StepStatus ='Approved' ORDER BY CreatedDate DESC LIMIT 1];
                    
                    String approvalComments =steps[0].Comments;
                    String actualApprover = ' NA';
                     if(steps[0].Comments != null ){
                         actualApprover = steps[0].Actor != null ? steps[0].Actor.Name : '';
                        if(steps[0].ActorId  != null && ((String)steps[0].ActorId).startsWith('005')){
                            actualApprover = steps[0].OriginalActor != null ? steps[0].OriginalActor.Name : '';
                        }
                    }
                    List<QuoteLineItem> productsForApproval =[SELECT Id,Discount_Percenatge__c,LineNumber,ServiceDate,Product2Id,Product2.Name,Product2.ProductCode,TotalPrice,Quantity,ListPrice,UnitPrice,PricebookEntryId,PricebookEntry.Regional_Head_Approval_Threshold__c,PricebookEntry.Division_Head_Approval_Thr__c,PricebookEntry.Sales_Head_Approval_Threshold__c,PricebookEntry.MD_Approval_Threshold__c,QuoteId FROM QuoteLineItem WHERE QuoteId=:opportunityId];
                    String productTableHtml = buildProductTableHtml(productsForApproval);
                    String body=tmpl.HtmlValue;
                    body=body.replace('{!User.Name}',approverUsers[0].Name);
                    body=body.replace('{!Opportunity .Name}',oppList[0].Name);
                    body=body.replace('{!Opportunity .Owner}',oppList[0].Owner.Name);
                    body=body.replace('{!Approval.Comment}',approvalComments);
                    body=body.replace('{!PreviousApprover}',actualApprover);
                    body = body.replace('{!ProductTable}', productTableHtml);
                    
                     
                    //New code for Approval status Update from Email
                    String vfBaseUrl = System.Label.Approval_Site_Base_Url + '/ApprovalCommentPage';
                    String approveUrl = vfBaseUrl + '?id=' + oppList[0].Id + '&action=Approve' + '&status=' + EncodingUtil.urlEncode(processName, 'UTF-8');
					String rejectUrl  = vfBaseUrl + '?id=' + oppList[0].Id + '&action=Reject' + '&status=' + EncodingUtil.urlEncode(processName, 'UTF-8');
					body = body.replace('{!ApproveUrl}', approveUrl);
					body = body.replace('{!RejectUrl}', rejectUrl);
                    // Till Here 
                    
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

    public static void syncQuote(List<QuoteLineItem> newRecords) {
        if(newRecords.isEmpty()) {
            System.debug('No records to work on!');
            return;
        }
        try {
            Set<Id> syncedQuoteIds = new Set<Id>();
            for(QuoteLineItem qli : newRecords) {
                if(qli.QuoteId != null) {
                    syncedQuoteIds.add(qli.QuoteId);
                }
            }
            if(!syncedQuoteIds.isEmpty()) {
                UtilityClass.syncOpportunityProductsWithQuotes(syncedQuoteIds);
            }
        }catch(Exception e) {
            System.debug('Error while syncing quote ===> ' + e.getMessage() + ' at Line ===> ' + e.getLineNumber());
        }
    }
    public static void sendApprovalBasedOnDML(Map<Id,QuoteLineItem> oldRecords,Map<Id,QuoteLineItem> newRecords){
        if(oldRecords==null && newRecords.isEmpty()) {
            System.debug('No records to work on!');
            return;
        }
        try{
            // if(oldRecords==null || oldRecords.isEmpty()|| oldRecords.size()==0){
            //     System.debug('triggerd newitems size----------->'+newRecords.size());
            //     sendApprovalToOpportuntiy(newRecords);
            // }else{
            //     System.debug('triggerd olditems size----------->'+oldRecords.size());
            //     sendApprovalToOpportuntiyOnUpdate(oldRecords,newRecords);
            // }
            System.debug('oldItems ------>'+oldRecords);
            System.debug('newItems ------>'+newRecords);
            Map<Id,QuoteLineItem> lineItemsToSendApproval=new Map<id,QuoteLineItem>();
            if(oldRecords!=null){
                for(QuoteLineItem qli:oldRecords.values()){
                    if(qli.TotalPrice != newRecords.get(qli.Id).TotalPrice){
                        lineItemsToSendApproval.put(qli.Id,newRecords.get(qli.Id));
                    }
                }
            }
            if(newRecords!=null){
                for(QuoteLineItem qli:newRecords.values()){
                    if(oldRecords!=null && !oldRecords.containsKey(qli.Id)){
                        lineItemsToSendApproval.put(qli.Id,qli);
                    }
                }
            }
            
            if(lineItemsToSendApproval!=null ){
                System.debug('lineItemsToSendApproval----------->'+lineItemsToSendApproval);
                sendApprovalToOpportuntiy(lineItemsToSendApproval);
            }
        }catch(Exception e){
            System.debug('Error while seggregating DML on quote ===> ' + e.getMessage() + ' at Line ===> ' + e.getLineNumber());
        }
    }
}