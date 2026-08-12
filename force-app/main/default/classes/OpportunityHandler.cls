public class OpportunityHandler {
    
    
    public static void afterInsert(List<Opportunity> newList) {
    try {
        List<Id> oppIds = new List<Id>();
        Set<Id> accountIds = new Set<Id>();
        for (Opportunity opp : newList) {
            if (opp.AccountId != null) {
                oppIds.add(opp.Id);
                accountIds.add(opp.AccountId);
            }
        }
        System.debug('accountIds====>'+accountIds);
        System.enqueueJob(new CreateOneDriveFoldersQueueable(oppIds));

        // Map<Id,Id> oppIdByCamId = new Map<Id,Id>();
        // List<Opportunity> oppsToUpdate = new List<Opportunity>();
        // if(!oppIds.isEmpty()){
        //     List<lead> leadsList = [SELECT Id,Name,ConvertedOpportunityId,ConvertedAccountId,Campaign__c FROM Lead WHERE ConvertedOpportunityId IN :oppIds AND IsConverted = true ];
        //     if(!leadsList.isEmpty()){
        //         for(Lead l : leadsList){
        //             if(l.ConvertedOpportunityId !=null){
        //                 oppIdByCamId.put(l.ConvertedOpportunityId,l.Campaign__c);
        //             }
        //         }
        //         if(!oppIdByCamId.isEmpty()){
        //             for(Id oppId:oppIds){
        //                 Opportunity opp = new Opportunity();
        //                 opp.Id = oppId;
        //                 opp.CampaignId = oppIdByCamId.get(oppId);
        //                 oppsToUpdate.add(opp);
        //             }
        //         }
        //         if(!oppsToUpdate.isEmpty()){
        //             update oppsToUpdate;
        //         }
        //     }   
        // }
        //-------------------------------------- Commented due to another better solution.
        // Logic to tag campaign to opp
        List<Lead> leads = [ SELECT Id, ConvertedAccountId, ConvertedContactId, ConvertedDate FROM Lead WHERE IsConverted = TRUE 
                            AND ConvertedAccountId IN :accountIds ORDER BY ConvertedDate DESC ];
        Map<Id, Lead> accountToLead = new Map<Id, Lead>();
        Set<Id> contactIds = new Set<Id>();
        for (Lead l : leads)
            if (!accountToLead.containsKey(l.ConvertedAccountId)) {
                accountToLead.put(l.ConvertedAccountId, l);
                if (l.ConvertedContactId != null) contactIds.add(l.ConvertedContactId);
            }
        if (contactIds.isEmpty()) return;
        System.debug('contactIds ===> ' + contactIds);
        Map<Id, Id> contactToCampaign = new Map<Id, Id>();
        for (CampaignMember cm : [SELECT CampaignId, ContactId FROM CampaignMember WHERE ContactId IN :contactIds ORDER BY CreatedDate ASC]) 
            if (!contactToCampaign.containsKey(cm.ContactId))
            contactToCampaign.put(cm.ContactId, cm.CampaignId);
        system.debug('contactToCampaign ===> ' + contactToCampaign);

        Map<Id, Id> accountToCampaign = new Map<Id, Id>();
        for (Id accId : accountToLead.keySet()) {
            Id campId = contactToCampaign.get(accountToLead.get(accId).ConvertedContactId);
            if (campId != null) accountToCampaign.put(accId, campId);
        }

        List<Opportunity> upd = new List<Opportunity>();
        for (Opportunity o : newList) {
            Id campId = accountToCampaign.get(o.AccountId);
            if (campId != null) {
                Opportunity opp = new Opportunity();
                opp.Id = o.Id;
                opp.CampaignId = campId;
                upd.add(opp);
            }
        }
        if (!upd.isEmpty()) update upd;
        //------------------------------- Commented due to another better solution.
        // Map<Id, Opportunity> oppMap = new Map<Id, Opportunity>( 
        //     [SELECT Id, Name, Account.Document_Id__c FROM Opportunity WHERE Id IN :oppIds]
        // );

        // for (Opportunity opp : newList) {
        //     Opportunity fullOpp = oppMap.get(opp.Id);
        //     if (fullOpp != null && fullOpp.Account.Document_Id__c != null) {
        //         String folderName = 'Opportunity_' + fullOpp.Name;
        //         createFolder(folderName, fullOpp.Id, fullOpp.Account.Document_Id__c);
        //     }
        // }
    } catch (Exception e) {
        System.debug('Error in Opportunity afterInsert: ' + e.getMessage());
        System.debug('Line number: ' + e.getLineNumber());
    }
}


    
    @future(callout=true)
    public static void createFolder(String folderName, String oppId, String parentFolderId) {
        try {
            if (String.isBlank(folderName)) return;

            String folderId = folderFileManagerController.createOneDriveFolder(folderName, parentFolderId);

            Document__c doc = new Document__c(
                Name = folderName,
                Opportunity__c = oppId,
                Document_Id__c = folderId
            );
            insert doc;

        } catch (Exception e) {
            System.debug('Error in createFolder ==> ' + e.getMessage());
            System.debug('Line number ===> ' + e.getLineNumber());
        }
    }

    public static void createCase(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
        if(newList.isEmpty()) return;
        List<Case> casesToCreate = new List<Case>();
        List<Id> oppIds = new List<Id>();
        List<OpportunityTeamMember> oppTeamMembersToCreate = new List<OpportunityTeamMember>();
        try{
            List<User> users = [Select Id from User Where UserRole.Name = 'Plant SCM Logistic'];
            if(users.isEmpty()) return;
            for (Opportunity opp : newList) {
                Opportunity oldOpp = oldMap.get(opp.Id);
                if(oldOpp.StageName != opp.StageName && opp.StageName == 'Closed Won') {
                    oppIds.add(opp.Id);
                }
                System.debug('oldOpp.StageName==>'+oldOpp.StageName);
                System.debug('opp.StageName==>'+opp.StageName);
                if(oldOpp.StageName != opp.StageName && opp.StageName == 'Closed Lost') {
                    System.debug('entered..');
                    Case  cs =  new Case();
                    cs.Subject = 'Follow-up for Closed Opportunity';
                    cs.OwnerId = opp.Supervisor__c;
                    cs.Opportunity__c = opp.Id;
                    cs.Type = 'Project Supervision';
                    cs.Origin = 'Web';
                    casesToCreate.add(cs);
                }
            }
            System.debug('casesToCreate==>'+casesToCreate);
            if(!casesToCreate.isEmpty()) {
                insert casesToCreate;
            }
            if(oppIds.isEmpty()) return;
            for(Id oppId : oppIds) {
                for(User u : users) {
                    OpportunityTeamMember otm = new OpportunityTeamMember();
                    otm.OpportunityId = oppId;
                    otm.UserId = u.Id;
                    otm.TeamMemberRole = 'Plant SCM Logistic';
                    //otm.OpportunityAccessLevel = 'Read Only';
                    oppTeamMembersToCreate.add(otm);
                }
            }
            if(!oppTeamMembersToCreate.isEmpty()) {
                insert oppTeamMembersToCreate;
            }
        }catch(Exception e) {
            System.debug('Error in createCase ==> ' + e.getMessage() + ' at line number ===> ' + e.getLineNumber());
        }
    }

    // public static void createQuestionnaireTask(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
    //     List<Task> tasksToCreate = new List<Task>();
    //     if(newList.isEmpty()) return;
    //     try{
    //         for (Opportunity opp : newList) {
    //             Opportunity oldOpp = oldMap.get(opp.Id);
    //             if (oldOpp.StageName == 'New' && opp.StageName == 'Discovery') {
    //                 Task t = new Task();
    //                 t.Subject = 'Fill the Questionnaire Form';
    //                 t.WhatId = opp.Id;
    //                 t.OwnerId = opp.OwnerId;
    //                 t.Status = 'Open';
    //                 t.Priority = 'Normal';
    //                 t.ActivityDate = System.Today()+5;
    //                 tasksToCreate.add(t);
    //             }
    //         }
    //         if (!tasksToCreate.isEmpty()) {
    //             insert tasksToCreate;
    //         }
    //     } catch (Exception e) {
    //         System.debug('Error in createQuestionnaireTask ==> ' + e.getMessage() + ' at line number ===> ' + e.getLineNumber());
    //     }
    // }

    public static void createQuestionnaireTask(List<Opportunity> newList) {
        List<Task> tasksToCreate = new List<Task>();
        if(newList.isEmpty()) return;
        try{
            for (Opportunity opp : newList) {
                // if (opp.StageName == 'Discovery') {
                    Task t = new Task();
                    t.Subject = 'Fill the Questionnaire Form';
                    t.WhatId = opp.Id;
                    t.OwnerId = opp.OwnerId;
                    t.Status = 'Open';
                    t.Priority = 'Normal';
                    t.ActivityDate = System.Today()+5;
                    tasksToCreate.add(t);
                // }
            }
            if (!tasksToCreate.isEmpty()) {
                insert tasksToCreate;
            }
        } catch (Exception e) {
            System.debug('Error in createQuestionnaireTask ==> ' + e.getMessage() + ' at line number ===> ' + e.getLineNumber());
        }
    }

   public static void UpdateStage(List<Opportunity> newRecords, Map<Id, Opportunity> oldMap) {
        System.debug('BEFORE updateStage method');
        if (newRecords.isEmpty()) return;

        Id specRTId = [SELECT Id FROM RecordType WHERE SObjectType = 'Opportunity' AND DeveloperName = 'Specification' LIMIT 1].Id;
        if(specRTId == null) return;
        System.debug('specRTId: ' + specRTId);

        Set<Id> oppIdsToCheck = new Set<Id>();
        for (Opportunity opp : newRecords) {

            Opportunity oldOpp = oldMap.get(opp.Id);

            Boolean proposalUploaded = oldOpp != null && oldOpp.Proposal_Uploaded__c != true && opp.Proposal_Uploaded__c == true;
            if (!proposalUploaded) continue;

            if (opp.RecordTypeId == specRTId) {
                oppIdsToCheck.add(opp.Id);
            }
        }

        if (oppIdsToCheck.isEmpty()) return;

        Set<Id> oppsWithLineItems = new Set<Id>();

        for (AggregateResult ar : [SELECT OpportunityId oppId, COUNT(Id) cnt FROM OpportunityLineItem WHERE OpportunityId IN :oppIdsToCheck GROUP BY OpportunityId]) {
            oppsWithLineItems.add((Id)ar.get('oppId'));
        }
        for (Opportunity opp : newRecords) {
            if (oppsWithLineItems.contains(opp.Id)) {
                opp.StageName = 'Proposal Submission'; 
            }
        }
    }


    public static void validateStageChange(List<Opportunity> newRecords, Map<Id, Opportunity> oldMap) {
        if(newRecords.isEmpty()) {
            System.debug('No new records found!');
            return;
        }
        try{
            System.debug('SOQL queries used so far: ' + Limits.getQueries());
            System.debug('Total SOQL query limit: ' + Limits.getLimitQueries());
            Boolean check = false;
            for(Opportunity opp : newRecords) {
                if(opp.StageName != oldMap.get(opp.Id).StageName) {
                    check = true;
                }
            }
            if(check == true) {
                Set<String> oppIds = new Set<String>();
                Map<String, String> rtXname = new Map<String, String>();
                List<Opportunity> salesOpps = new List<Opportunity>();
                List<Opportunity> specificationOpps = new List<Opportunity>();
                List<RecordType> rts = [SELECT Id, Name, DeveloperName FROM RecordType WHERE SobjectType = 'Opportunity'];
                for( RecordType rt : rts) {
                    if(!rtXname.containsKey(rt.Id)) {
                        rtXname.put(rt.Id, rt.Name);
                    }
                }
                for(Opportunity opp : newRecords) {
                    if(rtXname.get(opp.RecordTypeId) == 'Sales') {
                        salesOpps.add(opp);
                    } else if(rtXname.get(opp.RecordTypeId) == 'Specification') {
                        specificationOpps.add(opp);
                    }
                    oppIds.add(opp.Id);
                }
                List<Sample_Demo__c> relatedSamples = [SELECT Id, Opportunity__c FROM Sample_Demo__c WHERE Opportunity__c IN :oppIds];
                List<Quote> relatedEstimates = [SELECT Id, OpportunityId FROM Quote WHERE OpportunityId IN :oppIds];
                List<OpportunityLineItem> relatedOppLineItems = [SELECT Id, OpportunityId FROM OpportunityLineItem WHERE OpportunityId IN :oppIds];
                List<Order> relatedOrders = [SELECT Id, OpportunityId FROM Order WHERE OpportunityId IN :oppIds];
                List<Lead> relatedLeads = [SELECT Id, Specification_Opportunity__c FROM Lead WHERE Specification_Opportunity__c IN :oppIds];
                List<OpportunityStage> oppStages = [SELECT MasterLabel, SortOrder FROM OpportunityStage];
                List<Sub_Document__c> relatedTenderDocs = [SELECT Id, Document__c, Document__r.Name, Document__r.Lead__c, Document__r.Opportunity__c, Document__r.Lead__r.Specification_Opportunity__c, Document__r.Opportunity__r.Opportunity__c FROM Sub_Document__c WHERE (Document__r.Lead__r.Specification_Opportunity__c IN :oppIds OR Document__r.Opportunity__r.Opportunity__c IN :oppIds) AND Document__r.Name = 'Tender Document'];
                List<Opportunity> relatedOpps = [SELECT Id, Opportunity__c, StageName FROM Opportunity WHERE Opportunity__c IN :oppIds];
                Map<String, List<Sample_Demo__c>> oppIdXsamples = new Map<String, List<Sample_Demo__c>>();
                Map<String, List<Quote>> oppIdXquotes = new Map<String, List<Quote>>();
                Map<String, List<OpportunityLineItem>> oppIdXolis = new Map<String, List<OpportunityLineItem>>();
                Map<String, List<Order>> oppIdXorders = new Map<String, List<Order>>();
                Map<String, List<Lead>> oppIdXleads = new Map<String, List<Lead>>();
                Map<String, List<Sub_Document__c>> oppIdXtenderDoc = new Map<String, List<Sub_Document__c>>();
                Map<String, List<Opportunity>> oppIdXsalesOpp = new Map<String, List<Opportunity>>();
                Map<String, Integer> stageOrder = new Map<String, Integer>();
                for (OpportunityStage os : [SELECT MasterLabel, SortOrder FROM OpportunityStage]) {
                    stageOrder.put(os.MasterLabel, os.SortOrder);
                }
                for(Sample_Demo__c sample : relatedSamples) {
                    if(sample.Opportunity__c == null) continue;
                    if(!oppIdXsamples.containsKey(sample.Opportunity__c)) {
                        oppIdXsamples.put(sample.Opportunity__c, new List<Sample_Demo__c>());
                    }
                    oppIdXsamples.get(sample.Opportunity__c).add(sample);
                }
                for(Quote qt : relatedEstimates) {
                    if(qt.OpportunityId == null) continue;
                    if(!oppIdXquotes.containsKey(qt.OpportunityId)) {
                        oppIdXquotes.put(qt.OpportunityId, new List<Quote>());
                    }
                    oppIdXquotes.get(qt.OpportunityId).add(qt);
                }
                for(OpportunityLineItem oli : relatedOppLineItems) {
                    if(oli.OpportunityId == null) continue;
                    if(!oppIdXolis.containsKey(oli.OpportunityId)) {
                        oppIdXolis.put(oli.OpportunityId, new List<OpportunityLineItem>());
                    }
                    oppIdXolis.get(oli.OpportunityId).add(oli);
                }
                for(Order ord : relatedOrders) {
                    if(ord.OpportunityId == null) continue;
                    if(!oppIdXorders.containsKey(ord.OpportunityId)) {
                        oppIdXorders.put(ord.OpportunityId, new List<Order>());
                    }
                    oppIdXorders.get(ord.OpportunityId).add(ord);
                }
                for(Lead led : relatedLeads) {
                    if(led.Specification_Opportunity__c == null) continue;
                    if(!oppIdXleads.containsKey(led.Specification_Opportunity__c)) {
                        oppIdXleads.put(led.Specification_Opportunity__c, new List<Lead>());
                    }
                    oppIdXleads.get(led.Specification_Opportunity__c).add(led);
                }
                for(Sub_Document__c doc : relatedTenderDocs) {
                    if(doc.Document__c == null || (doc.Document__r.Lead__c == null && doc.Document__r.Opportunity__c == null) || (doc.Document__r.Lead__r.Specification_Opportunity__c == null && doc.Document__r.Opportunity__r.Opportunity__c == null)) continue;
                    if(doc.Document__r.Lead__c != null) {
                        if(!oppIdXtenderDoc.containsKey(doc.Document__r.Lead__r.Specification_Opportunity__c)) {
                            oppIdXtenderDoc.put(doc.Document__r.Lead__r.Specification_Opportunity__c, new List<Sub_Document__c>());
                        }
                        oppIdXtenderDoc.get(doc.Document__r.Lead__r.Specification_Opportunity__c).add(doc);
                    } else if(doc.Document__r.Opportunity__c != null) {
                        if(!oppIdXtenderDoc.containsKey(doc.Document__r.Opportunity__r.Opportunity__c)) {
                            oppIdXtenderDoc.put(doc.Document__r.Opportunity__r.Opportunity__c, new List<Sub_Document__c>());
                        }
                        oppIdXtenderDoc.get(doc.Document__r.Opportunity__r.Opportunity__c).add(doc);
                    }
                }
                for(Opportunity opp : relatedOpps) {
                    if(opp.Opportunity__c == null) continue;
                    if(!oppIdXsalesOpp.containsKey(opp.Opportunity__c)) {
                        oppIdXsalesOpp.put(opp.Opportunity__c, new List<Opportunity>());
                    }
                    oppIdXsalesOpp.get(opp.Opportunity__c).add(opp);
                }
                for(Opportunity opp : salesOpps) {
                    // if(oppIdXsamples.get(opp.Id) != null) {System.debug('oppIdXsamples.get(opp.Id).size() ---> ' + oppIdXsamples.get(opp.Id).size());}else{System.debug('oppIdXsamples.containsKey(opp.Id) ---> ' + oppIdXsamples.containsKey(opp.Id));} 
                    // if(oppIdXolis.get(opp.Id) != null) {System.debug('oppIdXolis.get(opp.Id).size() ---> ' + oppIdXolis.get(opp.Id).size());}else{System.debug('oppIdXolis.containsKey(opp.Id) ---> ' + oppIdXolis.containsKey(opp.Id));}
                    // if(oppIdXquotes.get(opp.Id) != null) {System.debug('oppIdXquotes.get(opp.Id).size() ---> ' + oppIdXquotes.get(opp.Id).size());}else{System.debug('oppIdXquotes.containsKey(opp.Id) ---> ' + oppIdXquotes.containsKey(opp.Id));}
                    // if(oppIdXorders.get(opp.Id) != null) {System.debug('oppIdXorders.get(opp.Id).size() ---> ' + oppIdXorders.get(opp.Id).size());}else{System.debug('oppIdXorders.containsKey(opp.Id) ---> ' + oppIdXorders.containsKey(opp.Id));}
                    if(opp.Bypass_Validation__c != true && opp.StageName == 'Sampling' && oldMap.get(opp.Id).StageName != opp.StageName && !(oppIdXsamples.containsKey(opp.Id) && oppIdXsamples.get(opp.Id).size() > 0)) {
                        opp.addError('You cannot change the stage to Sampling as there are no samples created for this opportunity.');
                    }
                    if(opp.Bypass_Validation__c != true && opp.StageName == 'Pricing' && oldMap.get(opp.Id).StageName != opp.StageName && !(oppIdXolis.containsKey(opp.Id) && oppIdXolis.get(opp.Id).size() > 0)) {
                        opp.addError('You cannot change the stage to Pricing as there are no Products added for this opportunity.');
                    }
                    if(opp.Bypass_Validation__c != true && opp.StageName == 'Quote' && oldMap.get(opp.Id).StageName != opp.StageName && !(oppIdXquotes.containsKey(opp.Id) && oppIdXquotes.get(opp.Id).size() > 0)) {
                        opp.addError('You cannot change the stage to Quote as there are no estimates created for this opportunity.');
                    }
                    if(opp.Bypass_Validation__c != true && opp.StageName == 'Order' && oldMap.get(opp.Id).StageName != opp.StageName && !(oppIdXorders.containsKey(opp.Id) && oppIdXorders.get(opp.Id).size() > 0)) {
                        opp.addError('You cannot change the stage to Order as there are no orders created for this opportunity.');
                    }
                }
                for(Opportunity opp : specificationOpps) {
                    if (opp.Bypass_Validation__c != true && stageOrder.containsKey(opp.StageName) && stageOrder.containsKey(oldMap.get(opp.Id).StageName) && stageOrder.get(opp.StageName) < stageOrder.get(oldMap.get(opp.Id).StageName)) {
                        opp.addError('Stage cannot be moved backward! You cannot move from ' + oldMap.get(opp.Id).StageName + ' to ' + opp.StageName + '.');
                    }
                    if(opp.Bypass_Validation__c != true && opp.StageName == 'Proposal Submission' && oldMap.get(opp.Id).StageName != opp.StageName && !(oppIdXolis.containsKey(opp.Id) && oppIdXolis.get(opp.Id).size() > 0)) {
                        opp.addError('You cannot change the stage to Proposal Submission as there are no products associated to this opportunity! Please create some products to proceed ahead.');
                    }
                    if(opp.Bypass_Validation__c != true && opp.StageName == 'Proposal Submission' && oldMap.get(opp.Id).StageName != opp.StageName && opp.Proposal_Uploaded__c == false) {
                        opp.addError('You cannot change the stage to Proposal Submission as the proposal is yet to be uploaded!');
                    }
                    if(opp.Bypass_Validation__c != true && opp.StageName == 'Sampling' && oldMap.get(opp.Id).StageName != opp.StageName && !(oppIdXsamples.containsKey(opp.Id) && oppIdXsamples.get(opp.Id).size() > 0)) {
                        opp.addError('You cannot change the stage to Sampling as there are no sample created for this opportunity! Please create some to proceed ahead.');
                    }
                    if(opp.Bypass_Validation__c != true && opp.StageName == 'Technical Discussion' && oldMap.get(opp.Id).StageName != opp.StageName && opp.Technical_Doc_Uploaded__c == false) {
                        opp.addError('You cannot change the stage to Technical Discussion as the technical document is yet to be uploaded! Please upload technical document to proceed ahead.');
                    }
                    // if(opp.Bypass_Validation__c != true && opp.StageName == 'Technical Discussion' && oldMap.get(opp.Id).StageName == 'Sampling' && opp.Technical_Doc_Uploaded__c == false) {
                    //     opp.addError('You cannot change the stage to Technical Discussion as the technical document is yet to be uploaded! Please upload technical document to proceed ahead.');
                    // }
                    // if(opp.Bypass_Validation__c != true && opp.StageName == 'Technical Discussion' && oldMap.get(opp.Id).StageName == 'Sampling') {
                    //     opp.addError('You cannot change the stage to Technical Discussion as the sample is yet to be accepted! Please wait for Sample to be accepted to proceed ahead.');
                    // }
                    // System.debug('oppIdXleads.containsKey(opp.Id) ---> ' + oppIdXleads.containsKey(opp.Id));
                    // System.debug('(oppIdXleads.containsKey(opp.Id) && oppIdXleads.get(opp.Id).size() > 0) ===> ' + (oppIdXleads.containsKey(opp.Id) && oppIdXleads.get(opp.Id).size() > 0));
                    if(opp.Bypass_Validation__c != true && opp.StageName == 'Technical Approval' && oldMap.get(opp.Id).StageName != opp.StageName && (opp.Technical_Approved_Date__c == null || !(oppIdXleads.containsKey(opp.Id) && oppIdXleads.get(opp.Id).size() > 0)) && opp.Sub_Stage__c != 'Accepted') {
                        opp.addError('You cannot change the stage to Technical Approval as the technical document is yet to be approved! Please click on Technical Approval button to proceed ahead.');
                    }
                    // System.debug('(oppIdXtenderDoc.containsKey(opp.Id)' + oppIdXtenderDoc.containsKey(opp.Id));
                    if(opp.Bypass_Validation__c != true && opp.StageName == 'Tender Received' && oldMap.get(opp.Id).StageName != opp.StageName && !(oppIdXtenderDoc.containsKey(opp.Id) && oppIdXtenderDoc.get(opp.Id).size() > 0)) {
                        opp.addError('You cannot change the stage to Tender Received as the tender document is yet to be uploaded under the Specification lead! Please upload the Tender Document to proceed ahead.');
                    }
                    // System.debug('oppIdXsalesOpp.containsKey(opp.Id) ---> ' + oppIdXsalesOpp.containsKey(opp.Id));
                    // System.debug('(oppIdXsalesOpp.containsKey(opp.Id) && oppIdXsalesOpp.get(opp.Id).size() > 0) ===> ' + (oppIdXsalesOpp.containsKey(opp.Id) && oppIdXsalesOpp.get(opp.Id).size() > 0));
                    // System.debug('(oppIdXsalesOpp.get(opp.Id).size() > 0) ===> ' + oppIdXsalesOpp.get(opp.Id).size());
                    // System.debug('oppIdXsalesOpp.get(opp.Id)[0].StageName ===> ' + oppIdXsalesOpp.get(opp.Id)[0].StageName);
                    if(opp.Bypass_Validation__c != true && (opp.StageName == 'Closed Lost' || opp.StageName == 'Closed Won') && oldMap.get(opp.Id).StageName != opp.StageName && !(oppIdXsalesOpp.containsKey(opp.Id) && oppIdXsalesOpp.get(opp.Id).size() > 0 && (oppIdXsalesOpp.get(opp.Id)[0].StageName == 'Closed Lost' || oppIdXsalesOpp.get(opp.Id)[0].StageName == 'Closed Won'))) {
                        opp.addError('You cannot change the stage to Closed as the child Sales Opportunity is yet to be closed!');
                    }
                    if(opp.Bypass_Validation__c != true && oldMap.get(opp.Id).StageName != opp.StageName && opp.Sub_Stage__c == 'Rejected') {
                        opp.addError('You cannot change the stage as Sampling has been rejected for this opportunity!');
                    }
                }
            } else {
                System.debug('Stage is not changed.');
            }
        } catch(Exception e) {
            System.debug('Error while validating opp stage change ===> ' + e.getMessage() + ' at Line Number ===> ' + e.getLineNumber() + ' Stack trace string ===> ' + e.getStackTraceString());
            return;
        }
    }

   private static Boolean isPopulatingSpecProducts = false;

    private static final Id SALES_RT_ID = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName().get('Sales').getRecordTypeId();

    public static void populateSpecProductsAfter(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
        System.debug('Inside populateSpecProductsAfter, newList=' + newList + ', oldMap=' + oldMap);

        if (isPopulatingSpecProducts) {
            System.debug('Skipping.................');
            return;
        }

        try {
            isPopulatingSpecProducts = true;
            System.debug('SALES_RT_ID::::>>>' + SALES_RT_ID);

            Set<Id> specOppIds = new Set<Id>();      
            Set<Id> salesOppIdsToUpdate = new Set<Id>();

            for (Opportunity opp : newList) {
                
                if (opp.RecordTypeId != SALES_RT_ID) {
                    continue;
                }

                Opportunity oldOpp = oldMap != null ? oldMap.get(opp.Id) : null;
                system.debug('Processing Sales Opp Id: ' + opp.Id + ', oldOpp=' + oldOpp);
                if (opp.Opportunity__c != null) {
                    Boolean lookupChanged = (oldOpp == null) ? true : (opp.Opportunity__c != oldOpp.Opportunity__c);

                    if (lookupChanged || String.isBlank(opp.Specification_Opportunity_Products__c)) {
                        specOppIds.add(opp.Opportunity__c);
                        salesOppIdsToUpdate.add(opp.Id);
                    }
                }
                else if (oldOpp != null && oldOpp.Opportunity__c != null) {
                    salesOppIdsToUpdate.add(opp.Id);
                }
            }

            System.debug('specOppIds:: ' + specOppIds);
            System.debug('salesOppIdsToUpdate:: ' + salesOppIdsToUpdate);

            if (salesOppIdsToUpdate.isEmpty()) {
                System.debug('No sales opps to update, exiting populateSpecProductsAfter');
                return;
            }

            Map<Id, List<String>> productsBySpecOpp = new Map<Id, List<String>>();

            if (!specOppIds.isEmpty()) {
                List<OpportunityLineItem> oliList = [select OpportunityId, Product2.Name FROM OpportunityLineItem WHERE OpportunityId IN :specOppIds];
                System.debug('oliList::::>>' + oliList);

                for (OpportunityLineItem oli : oliList) {
                    if (oli.Product2 == null || String.isBlank(oli.Product2.Name)) continue;

                    List<String> names = productsBySpecOpp.get(oli.OpportunityId);
                    if (names == null) {
                        names = new List<String>();
                        productsBySpecOpp.put(oli.OpportunityId, names);
                    }
                    names.add(oli.Product2.Name);
                }
            }

            System.debug('productsBySpecOpp:: ' + productsBySpecOpp);

            List<Opportunity> oppsToUpdate = [SELECT Id, RecordTypeId, Opportunity__c, Specification_Opportunity_Products__c FROM Opportunity WHERE Id IN :salesOppIdsToUpdate];

            for (Opportunity oppToUpd : oppsToUpdate) {
                if (oppToUpd.RecordTypeId != SALES_RT_ID) {
                    continue;
                }

                if (oppToUpd.Opportunity__c == null) {
                    oppToUpd.Specification_Opportunity_Products__c = null;
                    continue;
                }

                List<String> names = productsBySpecOpp.get(oppToUpd.Opportunity__c);
                system.debug('Updating Sales Opp Id: ' + oppToUpd.Id + ' with products from Spec Opp Id: ' + oppToUpd.Opportunity__c + ', names=' + names);
                if (names == null || names.isEmpty()) {
                    oppToUpd.Specification_Opportunity_Products__c = null;
                } else {
                    oppToUpd.Specification_Opportunity_Products__c = String.join(names, ';');
                }
            }

            if (!oppsToUpdate.isEmpty()) {
                update oppsToUpdate;
            }

        } catch (Exception e) {
            System.debug(
                'Error in populateSpecProductsAfter ===> ' + e.getMessage() + ' at Line Number ===> ' + e.getLineNumber() + ' Stack trace string ===> ' + e.getStackTraceString());
        } finally {
            isPopulatingSpecProducts = false;
        }
    }

    public static void syncAccountProductCategories(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
        try {
            Set<Id> accountIds = new Set<Id>();
            Map<Id, Set<String>> addedValuesByAccount = new Map<Id, Set<String>>();
            Map<Id, Set<String>> removedValuesByAccount = new Map<Id, Set<String>>();
            Map<Id, String> latestValueByAccount = new Map<Id, String>();

            for (Opportunity opp : newList) {
                if (opp.AccountId == null) continue;

                Opportunity oldOpp = (oldMap != null) ? oldMap.get(opp.Id) : null;
                system.debug('Processing Opportunity Id: ' + opp.Id + ', AccountId: ' + opp.AccountId + ', Product_Type__c: ' + opp.Product_Type__c + ', oldOpp: ' + oldOpp);
                String newVal = opp.Product_Type__c;
                String oldVal = (oldOpp != null) ? oldOpp.Product_Type__c : null;
                system.debug('New Value: ' + newVal + ', Old Value: ' + oldVal);

                if (newVal == oldVal) continue;

                accountIds.add(opp.AccountId);

                if (String.isNotBlank(newVal)) {
                    if (!addedValuesByAccount.containsKey(opp.AccountId)) {
                        addedValuesByAccount.put(opp.AccountId, new Set<String>());
                    }
                    addedValuesByAccount.get(opp.AccountId).add(newVal);
                    latestValueByAccount.put(opp.AccountId, newVal);
                }
                if (String.isNotBlank(oldVal)) {
                    if (!removedValuesByAccount.containsKey(opp.AccountId)) {
                        removedValuesByAccount.put(opp.AccountId, new Set<String>());
                    }
                    removedValuesByAccount.get(opp.AccountId).add(oldVal);
                }
            }

            if (accountIds.isEmpty()) {
                System.debug('No Product_Type__c changes to sync to Account, exiting syncAccountProductCategories');
                return;
            }

            Map<Id, Account> accountsById = new Map<Id, Account>(
                [SELECT Id, Product_Categories__c, Latest_Product_Category__c
                 FROM Account WHERE Id IN :accountIds]
            );

            Map<Id, Set<String>> activeValuesByAccount = new Map<Id, Set<String>>();
            for (Opportunity opp : [SELECT AccountId, Product_Type__c FROM Opportunity
                                     WHERE AccountId IN :accountIds AND Product_Type__c != null]) {
                Set<String> vals = activeValuesByAccount.get(opp.AccountId);
                if (vals == null) {
                    vals = new Set<String>();
                    activeValuesByAccount.put(opp.AccountId, vals);
                }
                vals.add(opp.Product_Type__c);
            }

            List<Account> accountsToUpdate = new List<Account>();

            for (Id accId : accountIds) {
                Account acc = accountsById.get(accId);
                if (acc == null) continue;

                Set<String> currentCategories = new Set<String>();
                if (String.isNotBlank(acc.Product_Categories__c)) {
                    currentCategories.addAll(acc.Product_Categories__c.split(';'));
                }

                Boolean categoriesChanged = false;

                Set<String> toAdd = addedValuesByAccount.get(accId);
                if (toAdd != null) {
                    for (String val : toAdd) {
                        if (!currentCategories.contains(val)) {
                            currentCategories.add(val);
                            categoriesChanged = true;
                        }
                    }
                }

                Set<String> toRemove = removedValuesByAccount.get(accId);
                if (toRemove != null) {
                    Set<String> stillActive = activeValuesByAccount.get(accId);
                    for (String val : toRemove) {
                        Boolean usedElsewhere = (stillActive != null && stillActive.contains(val));
                        if (!usedElsewhere && currentCategories.contains(val)) {
                            currentCategories.remove(val);
                            categoriesChanged = true;
                        }
                    }
                }

                String latestVal = latestValueByAccount.get(accId);
                Boolean latestChanged = (latestVal != null && acc.Latest_Product_Category__c != latestVal);

                if (categoriesChanged || latestChanged) {
                    Account accToUpdate = new Account(Id = accId);
                    if (categoriesChanged) {
                        accToUpdate.Product_Categories__c = String.join(new List<String>(currentCategories), ';');
                    }
                    if (latestChanged) {
                        accToUpdate.Latest_Product_Category__c = latestVal;
                    }
                    accountsToUpdate.add(accToUpdate);
                }
            }

            if (!accountsToUpdate.isEmpty()) {
                update accountsToUpdate;
            }

        } catch (Exception e) {
            System.debug(
                'Error in syncAccountProductCategories ===> ' + e.getMessage() + ' at Line Number ===> ' + e.getLineNumber() + ' Stack trace string ===> ' + e.getStackTraceString());
        }
    }
}