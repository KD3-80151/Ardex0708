public without sharing class UtilityClass {
    public static void approvalRejected(Set<Id> rejectedIds){
        try{
            if(!rejectedIds.isEmpty()){
                Map<Id, ProcessInstanceStep> recentProcessInstanceStepMap = new Map<Id, ProcessInstanceStep>();
                for (ProcessInstanceStep step :[SELECT Id, ProcessInstance.TargetObjectId, StepStatus, Comments, CreatedDate FROM ProcessInstanceStep WHERE ProcessInstance.TargetObjectId IN :rejectedIds ORDER BY CreatedDate DESC]) {
                    Id tgt = step.ProcessInstance.TargetObjectId;
                    if (!recentProcessInstanceStepMap.containsKey(tgt)) {
                        recentProcessInstanceStepMap.put(tgt, step);
                    }
                }
                
                for (Id accId : rejectedIds) {
                    ProcessInstanceStep step = recentProcessInstanceStepMap.get(accId);
                    if (step != null && step.StepStatus == 'Rejected' && String.isBlank(step.Comments)) {
                        Trigger.newMap.get(accId).addError('Reject reason is mandatory to proceed.');
                    }
                }
            }
        }catch(Exception e){
            system.debug('error ===> ' + e.getLineNumber() + ' message ===> ' + e.getMessage());
        }
    }
    
    @AuraEnabled(cacheable=true)
    public static Map<String, String> getPicklistValue(String objName, String fieldName) {
        Map<String, String> picklistValues = new Map<String, String>();
        if (String.isBlank(objName) || String.isBlank(fieldName)) {
            System.debug('Object or field name is blank');
            return picklistValues;
        }
        try {
            Schema.SObjectType sObjType = Schema.getGlobalDescribe().get(objName);
            if (sObjType == null) {
                System.debug('No SObject type found for name: ' + objName);
                return picklistValues;
            }
            Schema.DescribeSObjectResult describeResult = sObjType.getDescribe();
            Schema.SObjectField field = describeResult.fields.getMap().get(fieldName);
            if (field == null) {
                System.debug('No SObject field found for name: ' + fieldName);
                return picklistValues;
            }
            for (Schema.PicklistEntry entry : field.getDescribe().getPicklistValues()) {
                if (entry.isActive()) {
                    picklistValues.put(entry.getLabel(), entry.getValue()); // or reverse if needed
                }
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
        }
        System.debug('picklistValues: ' + picklistValues);
        return picklistValues;
    }
    
    @AuraEnabled
    public static SObject getRecord(String objectName, String recordId) {
        System.debug('objectName: ' + objectName);
        System.debug('recordId: ' + recordId);
        if(String.isBlank(objectName) || String.isBlank(recordId)) {
            return null;
        }
        System.debug('objectName: ' + objectName);
        System.debug('recordId: ' + recordId);
        String query = 'SELECT ';
        Map<String, Schema.SObjectField> fields = Schema.getGlobalDescribe().get(objectName).getDescribe().fields.getMap();
        query += String.join(new List<String>(fields.keySet()), ',');
        query += ' FROM ' + objectName + ' WHERE Id = :recordId';
        return Database.query(query);
    }
    
    @future
    public static void shareLeadWithUser(Map<Id, Id> leadUserMap, String accessLevel) {
        try{
            Set<Id> leadIds = leadUserMap.keySet();
            Set<Id> userIds = new Set<Id>(leadUserMap.values());
            Map<Id, Set<Id>> existingShares = new Map<Id, Set<Id>>();
            List<LeadShare> sharesToInsert = new List<LeadShare>();
            
            if (leadUserMap == null || leadUserMap.isEmpty()) {
                return;
            }
            for (LeadShare ls : [SELECT LeadId, UserOrGroupId FROM LeadShare WHERE LeadId IN :leadIds AND UserOrGroupId IN :userIds]){
                if (!existingShares.containsKey(ls.LeadId)) {
                    existingShares.put(ls.LeadId, new Set<Id>());
                }
                existingShares.get(ls.LeadId).add(ls.UserOrGroupId);
            }
            for (Id leadId : leadUserMap.keySet()) {
                Id userId = leadUserMap.get(leadId);
                if (!existingShares.containsKey(leadId) || !existingShares.get(leadId).contains(userId)) {
                    LeadShare ls = new LeadShare();
                    ls.LeadId = leadId;
                    ls.UserOrGroupId = userId;
                    ls.LeadAccessLevel = accessLevel;
                    sharesToInsert.add(ls);
                }
            }
            
            if (!sharesToInsert.isEmpty()) {
                insert sharesToInsert;
            }
            //Updating Leads Sales_Response__c ='Requested' --->Lakshmi
            List<Lead> leadsToUpdate = new List<Lead>();

            EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'SQL_Assignment_Email' LIMIT 1];
            OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
            CustomNotificationType notifType = [SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'Lead_Sales_Assignment' LIMIT 1];
            List<Lead> updatedlead = [SELECT ID, Name,Previous_MQL_Owner__c, OwnerId,Sales_Response__c, Owner.Email,Address,PostalCode FrOm Lead WHERE Id IN :leadIds];
            List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
            if(!updatedlead.isEmpty()){
                for (Lead ld : updatedlead) {
                    Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                    mail.setTemplateId(template.Id);
                    mail.setTargetObjectId(ld.OwnerId);
                    mail.setWhatId(ld.Id);
                    mail.setSaveAsActivity(false);
                    mail.setOrgWideEmailAddressId(oweaList[0].Id);
                    system.debug('emails ==> ' + mail);
                    emails.add(mail);
                    //ld.IsUnreadByOwner = false;

                     ld.Sales_Response__c = 'Requested';
                     leadsToUpdate.add(ld);
                }
                //update updatedlead;
                if (!emails.isEmpty()) {
                    Messaging.sendEmail(emails);
                }
                if(!leadsToUpdate.isEmpty()){
                    update leadsToUpdate;	
                }
                for (Lead ld : updatedlead) {
                    Messaging.CustomNotification notification = new Messaging.CustomNotification();
                    notification.setTitle('Approval required for Lead: ' + ld.Name);
                    notification.setBody('Review the details of the lead record and approve or reject it.');
                    notification.setNotificationTypeId(notifType.Id);
                    notification.setTargetId(ld.Id);
                    notification.send(new Set<String>{ ld.OwnerId });
                }
                for (Lead ld : updatedlead) {
                    Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
                    req.setObjectId(ld.Id);
                    req.setSubmitterId(ld.Previous_MQL_Owner__c); 
                    req.setProcessDefinitionNameOrId('SQL_Approval_Process'); 
                    req.setNextApproverIds(new Id[] { ld.OwnerId });
                    Approval.ProcessResult result = Approval.process(req);
                }
                
            }
        }catch(Exception e){
            system.debug('Error in line ===> ' + e.getLineNumber() + ' ---> ' + e.getMessage());
        }
    }
    
    /* @future
public static void shareLeadWithUser(Id leadId, Id userId, String accessLevel) {
if (leadId == null || userId == null) {
return;
}

// Check if share already exists to avoid duplicates
List<LeadShare> existing = [
SELECT Id, LeadAccessLevel, UserOrGroupId
FROM LeadShare
WHERE LeadId = :leadId AND UserOrGroupId = :userId
LIMIT 1
];

if (existing.isEmpty()) {
LeadShare ls = new LeadShare();
ls.LeadId = leadId;
ls.UserOrGroupId = userId;         // must be a valid User or Group Id
ls.LeadAccessLevel = accessLevel;  // 'Read' or 'Edit'
insert ls;
}
EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'SQL_Assignment_Email' LIMIT 1];
OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
List<Lead> updatedlead = [SELECT ID, Name, OwnerId, Owner.Email,Address,PostalCode FrOm Lead WHERE Id = :LeadId];
CustomNotificationType notifType = [SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'Lead_Sales_Assignment' LIMIT 1];
Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
// mail.setToAddresses(new List<String>{ ld.Owner.Email });
mail.setTemplateId(template.Id);
mail.setTargetObjectId(updatedlead[0].OwnerId);
mail.setWhatId(updatedlead[0].Id);
mail.setSaveAsActivity(false);
mail.setOrgWideEmailAddressId(oweaList[0].Id);
Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });

Set<String> recepientIds = new Set<String>();
recepientIds.add(updatedlead[0].OwnerId);
Messaging.CustomNotification notification = new Messaging.CustomNotification();
notification.setTitle('Approval required for Lead: ' + updatedlead[0].Name);
notification.setBody('Review the details of the lead record and approve or reject it.');
notification.setNotificationTypeId(notifType.Id);
notification.setTargetId(updatedlead[0].Id);
notification.send(recepientIds);
}*/
    
    private static String resolveCode(String input, Schema.DescribeFieldResult fieldDesc) {
        if (String.isBlank(input)) return null;
        String trimmed = input.trim();
        
        for (Schema.PicklistEntry entry : fieldDesc.getPicklistValues()) {
            if (entry.getValue() == trimmed || entry.getLabel() == trimmed) {
                return entry.getValue();
            }
        }
        return null;
    }
    
    public static String getCode(String input, SObjectField fieldApiName) {
        return resolveCode(input, fieldApiName.getDescribe());
    }

    public static void syncOpportunityProductsWithQuotes(Set<Id> quoteIds) {
        if (quoteIds == null || quoteIds.isEmpty()) {
            System.debug('No Quote Ids provided for synchronization.');
            return;
        }

        try {
            Map<Id, Quote> quoteMap = new Map<Id, Quote>([
                SELECT Id, OpportunityId, Pricebook2Id
                FROM Quote
                WHERE Id IN :quoteIds
                AND Synced__c = true
                AND OpportunityId != null
            ]);

            if (quoteMap.isEmpty()) {
                System.debug('No Quotes found with associated Opportunities.');
                return;
            }

            List<QuoteLineItem> allQLIs = [
                SELECT Id, QuoteId, Product2Id, Quantity, UnitPrice, PricebookEntryId, Description, ServiceDate
                FROM QuoteLineItem
                WHERE QuoteId IN :quoteMap.keySet()
                AND Product2Id != null
                AND PricebookEntryId != null
            ];

            if (allQLIs.isEmpty()) {
                System.debug('No Quote Line Items found for provided Quotes.');
                return;
            }

            Set<Id> oppIds = new Set<Id>();
            for (Quote q : quoteMap.values()) {
                if (q.OpportunityId != null) {
                    oppIds.add(q.OpportunityId);
                }
            }

            if (oppIds.isEmpty()) {
                System.debug('No Opportunities linked to provided Quotes.');
                return;
            }

            List<OpportunityLineItem> allOLIs = [
                SELECT Id, OpportunityId, Product2Id, Quantity, UnitPrice, PricebookEntryId, Description, ServiceDate
                FROM OpportunityLineItem
                WHERE OpportunityId IN :oppIds
                AND Product2Id != null
            ];

            Map<Id, Map<Id, OpportunityLineItem>> oppToOliMap = new Map<Id, Map<Id, OpportunityLineItem>>();
            for (OpportunityLineItem oli : allOLIs) {
                if (!oppToOliMap.containsKey(oli.OpportunityId)) {
                    oppToOliMap.put(oli.OpportunityId, new Map<Id, OpportunityLineItem>());
                }
                oppToOliMap.get(oli.OpportunityId).put(oli.Product2Id, oli);
            }

            List<OpportunityLineItem> olisToInsert = new List<OpportunityLineItem>();
            List<OpportunityLineItem> olisToUpdate = new List<OpportunityLineItem>();

            for (QuoteLineItem qli : allQLIs) {
                Quote parentQuote = quoteMap.get(qli.QuoteId);
                if (parentQuote == null || parentQuote.OpportunityId == null) {
                    continue;
                }

                Id oppId = parentQuote.OpportunityId;
                Map<Id, OpportunityLineItem> oliByProduct = oppToOliMap.get(oppId);

                Decimal newQty = (qli.Quantity != null && qli.Quantity > 0) ? qli.Quantity : 0;

                if (oliByProduct != null && oliByProduct.containsKey(qli.Product2Id)) {
                    OpportunityLineItem existingOli = oliByProduct.get(qli.Product2Id);
                    existingOli.Quantity = newQty;
                    existingOli.ServiceDate = qli.ServiceDate;
                    existingOli.Description = qli.Description;
                    olisToUpdate.add(existingOli);
                } else {
                    if (qli.PricebookEntryId != null && qli.UnitPrice != null) {
                        OpportunityLineItem newOli = new OpportunityLineItem(
                            OpportunityId = oppId,
                            Description = qli.Description,
                            ServiceDate = qli.ServiceDate,
                            PricebookEntryId = qli.PricebookEntryId,
                            Quantity = newQty,
                            UnitPrice = qli.UnitPrice
                        );
                        olisToInsert.add(newOli);
                    } else {
                        System.debug('Skipping QLI ' + qli.Id + ' due to missing PricebookEntryId or UnitPrice.');
                    }
                }
            }

            if (!olisToUpdate.isEmpty()) {
                try {
                    update olisToUpdate;
                    System.debug('Updated OLIs: ' + olisToUpdate.size());
                } catch (DmlException dmle) {
                    System.debug('Error updating OLIs: ' + dmle.getMessage());
                }
            }

            if (!olisToInsert.isEmpty()) {
                try {
                    insert olisToInsert;
                    System.debug('Inserted OLIs: ' + olisToInsert.size());
                } catch (DmlException dmle) {
                    System.debug(' Error inserting OLIs: ' + dmle.getMessage());
                }
            }

        } catch (QueryException qe) {
            System.debug(' QueryException: ' + qe.getMessage());
        } catch (DmlException dmle) {
            System.debug(' DmlException: ' + dmle.getMessage());
        } catch (Exception e) {
            System.debug(' Unexpected Exception: ' + e.getMessage() + ' at line ' + e.getLineNumber());
        }
    }
}