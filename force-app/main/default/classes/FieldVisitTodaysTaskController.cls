public with sharing class FieldVisitTodaysTaskController {
    
    @AuraEnabled
    public static void updateVisitOutput(Visit__c visitRec) {
        try {
            update visitRec;
            if (visitRec.Output_Status__c == 'Follow-up' && visitRec.Follow_up_Date_Time__c != null) {
                Visit__c newVisit = new Visit__c(
                    Visit_Date_Time__c = visitRec.Follow_up_Date_Time__c,
                    Visit_Created_From__c = 'Automation',
                    Visit_Type__c = (visitRec.Visit_Type__c != null) ? visitRec.Visit_Type__c : null,
                    OwnerId = (visitRec.OwnerId != null) ? visitRec.OwnerId : null,
                    Visit_Address__Street__s = (visitRec.Visit_Address__Street__s != null) ? visitRec.Visit_Address__Street__s : null,
                    Visit_Address__City__s = (visitRec.Visit_Address__City__s != null) ? visitRec.Visit_Address__City__s : null,
                    Visit_Address__StateCode__s = (visitRec.Visit_Address__StateCode__s != null) ? visitRec.Visit_Address__StateCode__s : null,
                    Visit_Address__PostalCode__s = (visitRec.Visit_Address__PostalCode__s != null) ? visitRec.Visit_Address__PostalCode__s : null,
                    Visit_Address__CountryCode__s = (visitRec.Visit_Address__CountryCode__s != null) ? visitRec.Visit_Address__CountryCode__s : null,
                    Lead__c = (visitRec.Lead__c != null) ? visitRec.Lead__c : null,
                    Opportunity__c = (visitRec.Opportunity__c != null) ? visitRec.Opportunity__c : null,
                    Case__c = (visitRec.Case__c != null) ? visitRec.Case__c : null,
                    Project__c = (visitRec.Project__c != null) ? visitRec.Project__c : null,
                    Sample_Demo__c = (visitRec.Sample_Demo__c != null) ? visitRec.Sample_Demo__c : null,
                    Account__c = (visitRec.Account__c != null) ? visitRec.Account__c : null
                );
                insert newVisit;
                
                Task followUpTask = new Task(
                    WhatId = newVisit.Id,
                    OwnerId = (newVisit.OwnerId != null) ? newVisit.OwnerId : visitRec.OwnerId,
                    Subject = 'Follow-up for Visit: ' + ((visitRec.Name != null) ? visitRec.Name : ''),
                    ActivityDate = (visitRec.Follow_up_Date_Time__c != null) ? visitRec.Follow_up_Date_Time__c.date() : null
                );
                insert followUpTask;
                if(visitRec.Case__c != null){
                    List<Case> caseList=[SELECT Id,Status,RecordTypeId,RecordType.DeveloperName,AccountId,Account.Key_Account__c FROM Case WHERE Id=:visitRec.Case__c];
                    if(caseList.size()>0 && caseList[0].RecordType.DeveloperName=='Project_Supervision'){
                        if(caseList[0].AccountId!=null &&  caseList[0].Account.Key_Account__c==true){
                            Case c=new Case(Id=visitRec.Case__c,Status='Follow-up');
                            update c;
                        }
                    }
                    else if(caseList.size()>0 ){
                        Case c=new Case(Id=visitRec.Case__c,Status='Follow-up');
                        update c;
                    }
                }
            }
            else if(visitRec.Output_Status__c == 'Completed'){
                if(visitRec.Case__c != null){
                    Case c=new Case(Id=visitRec.Case__c,Status='Closed');
                    update c;
                }
            }
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
    
    @AuraEnabled
    public static void updateOppOrProjectStage(String stageValue, Id recordId){
        try {
            String objectName = recordId.getSObjectType().getDescribe().getName();
            if(objectName == 'Opportunity'){
                List<Opportunity> opp = [SELECT Id, StageName FROM Opportunity WHERE Id =: recordId LIMIT 1];
                if(!opp.isEmpty()){
                    opp[0].StageName = stageValue;
                    update opp;
                }
            }else if(objectName == 'Project'){
                List<Project__c> project = [SELECT Id, Project_Stage__c FROM Project__c WHERE Id =: recordId LIMIT 1];
                if(!project.isEmpty()){
                    project[0].Project_Stage__c = stageValue;
                    update project;
                }
            }
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
    
    @AuraEnabled
    public static void createDayVisit(Double latitude, Double longitude, String typeOfLocation) {
        System.debug('Latitude: ' + latitude);
        System.debug('Longitude: ' + longitude);
        List<Day_Visit_Plan__c> existingVisits = [SELECT Id, Start_Location__Latitude__s, Start_Location__Longitude__s, End_Location__Latitude__s,End_Location__Longitude__s, End_Date__c ,Start_Date__c FROM Day_Visit_Plan__c WHERE Start_Date__c = TODAY and OwnerId =: UserInfo.getUserId() ORDER By CreatedDate ASC LIMIT 1];
        Day_Visit_Plan__c dayVisit = existingVisits.isEmpty() ? new Day_Visit_Plan__c() : existingVisits[0];
        if(latitude != null && longitude != null){
            if(typeOfLocation == 'startDay'){
                dayVisit.Start_Location__Latitude__s = latitude;
                dayVisit.Start_Location__Longitude__s = longitude;
                dayVisit.Start_Date__c = System.now();
            }else if(typeOfLocation == 'endDay'){
                dayVisit.End_Location__Latitude__s = latitude;
                dayVisit.End_Location__Longitude__s = longitude;
                dayVisit.End_Date__c = System.now();
            }
            upsert dayVisit;
        }
    }
    
    @AuraEnabled
    public static void updateVisitDetails(Double latitude, Double longitude, String visitId, String typeOfLocation, String rejectReason, DateTime ammendDateTime){
        System.debug('visitId ===> ' + visitId + '  rejectReason ===> ' + rejectReason + ' typeOfLocation ====> ' + typeOfLocation);
        try {
            List<Day_Visit_Plan__c> todaysDayVisit = [SELECT Id from Day_Visit_Plan__c WHERE Start_Date__c = TODAY ORDER By CreatedDate ASC LIMIT 1];
            System.debug('todaysDayVisit ===> ' + todaysDayVisit);
            if(String.isNotBlank(visitId)){
                List<Visit__c> visitRec = [SELECT Id,Output_Status__c,Visit_Date_Time__c,Next_Visit_Date__c,Day_Visit_Plan__c,Check_In_Time__c,Check_Out_Time__c,Check_In_Location__Latitude__s,Reject_Reason__c,Ammend_Reason__c,Check_In_Location__Longitude__s,Check_Out_Location__Latitude__s,Check_Out_Location__Longitude__s from Visit__c WHERE Id = :visitId LIMIT 1];
                if(!visitRec.isEmpty()){
                    visitRec[0].Day_Visit_Plan__c = visitRec[0].Day_Visit_Plan__c == null && !todaysDayVisit.isEmpty() ? todaysDayVisit[0].Id : visitRec[0].Day_Visit_Plan__c;
                    if(typeOfLocation == 'Accepted' || typeOfLocation == 'Cancelled'){
                        visitRec[0].Visit_Status__c = typeOfLocation;
                        visitRec[0].Reject_Reason__c = String.isBlank(rejectReason) ? rejectReason : '';
                    }
                    if(typeOfLocation == 'Ammend'){
                        visitRec[0].Ammend_Reason__c = String.isBlank(rejectReason) ? rejectReason : '';
                        visitRec[0].Visit_Date_Time__c = ammendDateTime;
                    }
                    if(latitude != null && longitude != null && typeOfLocation != null){
                        if(typeOfLocation == 'checkIn'){
                            visitRec[0].Check_In_Time__c = System.now();
                            visitRec[0].Check_In_Location__Latitude__s = latitude;
                            visitRec[0].Check_In_Location__Longitude__s = longitude;
                        }else if(typeOfLocation == 'checkOut'){
                            visitRec[0].Check_Out_Time__c = System.now();
                            visitRec[0].Check_Out_Location__Latitude__s = latitude;
                            visitRec[0].Check_Out_Location__Longitude__s = longitude;
                            visitRec[0].Visit_Date_Time__c = visitRec[0].Output_Status__c == 'Postponed' && visitRec[0].Next_Visit_Date__c != null ? visitRec[0].Next_Visit_Date__c : visitRec[0].Visit_Date_Time__c;
                            // visitRec[0].Visit_Status__c = 'Completed';
                            visitRec[0].Visit_Status__c = visitRec[0].Output_Status__c == 'Completed' ? 'Completed' : visitRec[0].Output_Status__c == 'Postponed' ? 'Postponed' :
                                                        visitRec[0].Output_Status__c == 'Follow-up' ? 'Follow-up' : visitRec[0].Output_Status__c == 'Cancelled' ? 'Cancelled' : visitRec[0].Output_Status__c;
                        }
                    }
                    update visitRec[0];
                    System.debug('visitRec[0] ===> ' + visitRec[0]);
                }
            }
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
    
    @AuraEnabled(cacheable=false)
    public static visitWrapper getDataOnLoad(Date selectedDate) {
        System.debug('selectedDate ====>' + selectedDate);
        visitWrapper tw = new visitWrapper();
        // Create sets to hold all lookup IDs from today's visits
        Set<String> visitIds = new Set<String>();
        Set<String> accountIds = new Set<String>();
        Set<String> opportunityIds = new Set<String>();
        Set<String> projectIds = new Set<String>();
        Set<String> sampleIds = new Set<String>();
        Set<String> caseIds = new Set<String>();
        Set<String> journeyIds = new Set<String>();
        Set<String> allContentDocIds = new Set<String>();
        Map<String, List<Visit__c>> mapOfVisits = new Map<String, List<Visit__c>>();
        // Create maps of lookupId -> List<Visit__c> from allVisits
        Map<String, List<Visit__c>> accountVisitMap = new Map<String, List<Visit__c>>();
        Map<String, List<Visit__c>> opportunityVisitMap = new Map<String, List<Visit__c>>();
        Map<String, List<Visit__c>> projectVisitMap = new Map<String, List<Visit__c>>();
        Map<String, List<Visit__c>> sampleVisitMap = new Map<String, List<Visit__c>>();
        Map<String, List<Visit__c>> caseVisitMap = new Map<String, List<Visit__c>>();
        Map<String, List<Visit__c>> journeyVisitMap = new Map<String, List<Visit__c>>();
        // Create map to store Visit -> List<Content Version> for todaysVisits
        Map<String, List<String>> visitToContentDocMap = new Map<String, List<String>>();
        Map<String, List<ContentVersion>> visitToContentVersionsMap = new Map<String, List<ContentVersion>>();
        try{
            DateTime startOfDay = DateTime.newInstance(selectedDate, Time.newInstance(0, 0, 0, 0));
            DateTime endOfDay = startOfDay.addDays(1);
            List<Visit__c> todayVisits = [SELECT Id,CreatedDate,OwnerId,Night_Stay__c,Approval_Status__c, Name,Check_In_Time__c,Check_Out_Time__c, Visit_Date_Time__c,Visit_Status__c,Visit_Type__c,Account__c, Account__r.Name, Account__r.RecordType.DeveloperName,Account__r.Finance_Approval_Status__c, Opportunity__c,Opportunity__r.Project__c, Opportunity__r.Name,Opportunity__r.StageName, Project__c, Project__r.Name,Project__r.Site_Status__c, 
                                            Sample_Demo__c,Sample_Demo__r.Opportunity__r.Project__c,Lead__r.Project__c, Sample_Demo__r.Name, Case__c, Case__r.CaseNumber, Case__r.Project__c, Case__r.Opportunity__c,Case__r.Sample_Demo__c,Case__r.Sample_Demo__r.Opportunity__r.Project__c, Lead__c,Lead__r.Name,Lead__r.isConverted, 
                                            Visit_Address_GeoLocation__Longitude__s,Visit_Address_GeoLocation__Latitude__s, Outcome_Summary__c,Output_Status__c,Follow_up_Date_Time__c, Ammend_Reason__c,Visit_Created_From__c,
                                            (SELECT Id, Subject, FromName, FromAddress, ToAddress, MessageDate, RelatedToId FROM Emails), 
                                            (SELECT Id, Subject, ActivityDate, Owner.Name, Status, Priority FROM Tasks) 
                                            FROM Visit__c WHERE Visit_Date_Time__c >= :startOfDay AND Visit_Date_Time__c < :endOfDay AND OwnerId = :UserInfo.getUserId() AND Approval_Status__c != 'Sent' AND Approval_Status__c != 'Rejected'
                                            ORDER By Visit_Date_Time__c ASC];
            List<Visit__c> allVisits = [SELECT Id,CreatedDate,Night_Stay__c, Name,Check_In_Time__c,Check_Out_Time__c, Visit_Date_Time__c,Visit_Status__c,Visit_Type__c,Account__c, Account__r.Name,Account__r.Finance_Approval_Status__c, Opportunity__c, Opportunity__r.Name,Opportunity__r.StageName, Project__c, Project__r.Name,Project__r.Site_Status__c, Sample_Demo__c, Sample_Demo__r.Name, Case__c, Lead__c,Lead__r.Name, Lead__r.isConverted, 
                                            Visit_Address_GeoLocation__Longitude__s,Visit_Address_GeoLocation__Latitude__s 
                                            FROM Visit__c];
                                            System.debug('All Visits Size===>' + allVisits.size());
            for (Visit__c v : todayVisits) {
                visitIds.add(v.Id);
                if (v.Account__c != null) accountIds.add(v.Account__c);
                if (v.Opportunity__c != null) opportunityIds.add(v.Opportunity__c);
                if (v.Project__c != null) projectIds.add(v.Project__c);
                if (v.Sample_Demo__c != null) sampleIds.add(v.Sample_Demo__c);
                if (v.Case__c != null) caseIds.add((Id)v.get('Case__c'));
                if (v.Lead__c != null) journeyIds.add((Id)v.get('Lead__c'));
            }
            for (Visit__c v : allVisits) {
                if (v.Account__c != null && accountIds.contains(v.Account__c)) {
                    if(!accountVisitMap.containsKey(v.Account__c)) { accountVisitMap.put(v.Account__c, new List<Visit__c>()); }
                    accountVisitMap.get(v.Account__c).add(v);
                    
                }
                if (v.Opportunity__c != null && opportunityIds.contains(v.Opportunity__c)) {
                    if(!opportunityVisitMap.containsKey(v.Opportunity__c)) { opportunityVisitMap.put(v.Opportunity__c, new List<Visit__c>()); }
                    opportunityVisitMap.get(v.Opportunity__c).add(v);
                }
                if (v.Project__c != null && projectIds.contains(v.Project__c)) {
                    if(!projectVisitMap.containsKey(v.Project__c)) { projectVisitMap.put(v.Project__c, new List<Visit__c>()); }
                    projectVisitMap.get(v.Project__c).add(v);
                }
                if (v.Sample_Demo__c != null && sampleIds.contains(v.Sample_Demo__c)) {
                    if(!sampleVisitMap.containsKey(v.Sample_Demo__c)) { sampleVisitMap.put(v.Sample_Demo__c, new List<Visit__c>()); }
                    sampleVisitMap.get(v.Sample_Demo__c).add(v);
                }
                if (v.Case__c != null && caseIds.contains(v.Case__c)) {
                    if(!caseVisitMap.containsKey(v.Case__c)) { caseVisitMap.put(v.Case__c, new List<Visit__c>()); }
                    caseVisitMap.get(v.Case__c).add(v);
                }
                if (v.Lead__c != null && journeyIds.contains(v.Lead__c)) {
                    if(!journeyVisitMap.containsKey(v.Lead__c)) { journeyVisitMap.put(v.Lead__c, new List<Visit__c>()); }
                    journeyVisitMap.get(v.Lead__c).add(v);
                }
                System.debug('today accountVisitMap: ' + accountVisitMap);
            }
            // Now map today's visits to their related visits
            for (Visit__c tv : todayVisits) {
                Set<Visit__c> related = new Set<Visit__c>();
                if (tv.Account__c != null && accountVisitMap.containsKey(tv.Account__c)) {
                    related.addAll(accountVisitMap.get(tv.Account__c));
                }
                if (tv.Opportunity__c != null && opportunityVisitMap.containsKey(tv.Opportunity__c)) {
                    related.addAll(opportunityVisitMap.get(tv.Opportunity__c));
                }
                if (tv.Project__c != null && projectVisitMap.containsKey(tv.Project__c)) {
                    related.addAll(projectVisitMap.get(tv.Project__c));
                }
                if (tv.Sample_Demo__c != null && sampleVisitMap.containsKey(tv.Sample_Demo__c)) {
                    related.addAll(sampleVisitMap.get(tv.Sample_Demo__c));
                }
                if (tv.Case__c != null && caseVisitMap.containsKey(tv.Case__c)) {
                    related.addAll(caseVisitMap.get(tv.Case__c));
                }
                if (tv.Lead__c != null && journeyVisitMap.containsKey(tv.Lead__c)) {
                    related.addAll(journeyVisitMap.get(tv.Lead__c));
                }
                mapOfVisits.put(tv.Id, new List<Visit__c>(related));
            }
            System.debug('visitIds==>'+visitIds);
            
            Set<Id> sampleDemoIds = new Set<Id>();
            Set<Id> opportunitiesIds = new Set<Id>();
            Set<Id> projectsIds = new Set<Id>();
            Set<Id> accountsIds = new Set<Id>();
            
            Map<Id, Visit__c> visitMap = new Map<Id, Visit__c>();
            
            for (Visit__c vsd : [SELECT Id, Sample_Demo__c, Opportunity__c, Project__c, Account__c,Case__c FROM Visit__c WHERE Id IN :visitIds]) {
                visitMap.put(vsd.Id, vsd);
                if (vsd.Sample_Demo__c != null) sampleDemoIds.add(vsd.Sample_Demo__c);
                if (vsd.Opportunity__c != null) opportunitiesIds.add(vsd.Opportunity__c);
                if (vsd.Project__c != null) projectsIds.add(vsd.Project__c);
                if (vsd.Account__c != null) accountsIds.add(vsd.Account__c);
            }
            Set<Id> sampleIdSet = new Set<Id>();
            // if(!caseIds.isEmpty()){
            //     List<Case> caseList = [SELECT Id,Sample_Demo__c  FROM Case WHERE Id IN :caseIds AND Sample_Demo__c!=null];
            //     if(!caseList.isEmpty()){
            //         for(Case cs :caseList){
            //             sampleIdSet.add(cs.Sample_Demo__c);
            //         }
            //     }
            // }
            // List<Sample_Demo__c> sampleList = [ SELECT Id, Name, Invoice_Number__c, Sample_Required_Date__c, Sample_Dispatch_Date__c, Visit__c,Sample_Asignee__c 
            //                                 FROM Sample_Demo__c WHERE Visit__c IN :visitIds OR Account__c IN :accountIds OR Opportunity__c  IN :opportunityIds OR  Lead__c IN :journeyIds OR Id IN :sampleIdSet Order by CreatedDate DESC ];
            // system.debug('sampleList ==> ' + sampleList);
            // Map<String, List<Sample_Demo__c>> visitToSamples = new Map<String, List<Sample_Demo__c>>();
            // for (Sample_Demo__c s : sampleList) {
            //     String key = (String)s.Visit__c;
            //     if (!visitToSamples.containsKey(key)) visitToSamples.put(key, new List<Sample_Demo__c>());
            //     visitToSamples.get(key).add(s);
            // }
             Map<Id, Id> caseToSampleId = new Map<Id, Id>();
            if (!caseIds.isEmpty()) {
                for (Case cs : [SELECT Id, Sample_Demo__c FROM Case WHERE Id IN :caseIds AND Sample_Demo__c != null]) {
                    sampleIdSet.add(cs.Sample_Demo__c);
                    caseToSampleId.put(cs.Id, cs.Sample_Demo__c);
                }
            }
            for (Visit__c v : visitMap.values()) {
                if (v.Case__c != null && caseToSampleId.containsKey(v.Case__c)) {
                    sampleDemoIds.add(caseToSampleId.get(v.Case__c));
                }
            }
            List<Sample_Demo__c> sampleList = [
                SELECT Id, Name, Invoice_Number__c, Sample_Required_Date__c, Sample_Dispatch_Date__c,
                    Visit__c, Account__c, Opportunity__c, Lead__c, Sample_Asignee__c
                FROM Sample_Demo__c
                WHERE Visit__c IN :visitIds
                OR Account__c IN :accountIds
                OR Opportunity__c IN :opportunityIds
                OR Lead__c IN :journeyIds
                OR Id IN :sampleIdSet
                ORDER BY CreatedDate DESC
            ];

           
            Map<Id, Sample_Demo__c> sampleByIdMap = new Map<Id, Sample_Demo__c>(sampleList);

            Map<Id, List<Sample_Demo__c>> samplesByVisit = new Map<Id, List<Sample_Demo__c>>();
            Map<Id, List<Sample_Demo__c>> samplesByAccount = new Map<Id, List<Sample_Demo__c>>();
            Map<Id, List<Sample_Demo__c>> samplesByOpportunity = new Map<Id, List<Sample_Demo__c>>();
            Map<Id, List<Sample_Demo__c>> samplesByLead = new Map<Id, List<Sample_Demo__c>>();

            for (Sample_Demo__c s : sampleList) {
                if (s.Visit__c != null) {
                    if (!samplesByVisit.containsKey(s.Visit__c)) samplesByVisit.put(s.Visit__c, new List<Sample_Demo__c>());
                    samplesByVisit.get(s.Visit__c).add(s);
                }
                if (s.Account__c != null) {
                    if (!samplesByAccount.containsKey(s.Account__c)) samplesByAccount.put(s.Account__c, new List<Sample_Demo__c>());
                    samplesByAccount.get(s.Account__c).add(s);
                }
                if (s.Opportunity__c != null) {
                    if (!samplesByOpportunity.containsKey(s.Opportunity__c)) samplesByOpportunity.put(s.Opportunity__c, new List<Sample_Demo__c>());
                    samplesByOpportunity.get(s.Opportunity__c).add(s);
                }
                if (s.Lead__c != null) {
                    if (!samplesByLead.containsKey(s.Lead__c)) samplesByLead.put(s.Lead__c, new List<Sample_Demo__c>());
                    samplesByLead.get(s.Lead__c).add(s);
                }
            }

            Map<String, List<Sample_Demo__c>> visitToSamples = new Map<String, List<Sample_Demo__c>>();
            for (Visit__c v : todayVisits) {
                Set<Sample_Demo__c> related = new Set<Sample_Demo__c>(); 

                if (samplesByVisit.containsKey(v.Id)) related.addAll(samplesByVisit.get(v.Id));
                if (v.Account__c != null && samplesByAccount.containsKey(v.Account__c)) related.addAll(samplesByAccount.get(v.Account__c));
                if (v.Opportunity__c != null && samplesByOpportunity.containsKey(v.Opportunity__c)) related.addAll(samplesByOpportunity.get(v.Opportunity__c));
                if (v.Lead__c != null && samplesByLead.containsKey(v.Lead__c)) related.addAll(samplesByLead.get(v.Lead__c));
                if (v.Case__c != null && caseToSampleId.containsKey(v.Case__c)) {
                    Id sid = caseToSampleId.get(v.Case__c);
                    if (sampleByIdMap.containsKey(sid)) related.add(sampleByIdMap.get(sid));
                }

                if (!related.isEmpty()) {
                    visitToSamples.put(v.Id, new List<Sample_Demo__c>(related));
                }
            }

            tw.visitToSamples = visitToSamples;
            system.debug('visitToSamples ===> ' + visitToSamples);
            tw.visitToSamples = visitToSamples.isEmpty() ? new Map<String, List<Sample_Demo__c>>() : visitToSamples;
            
            List<Opportunity> oppList = [ SELECT Id, Name, StageName, Division_Code__c, AccountId, Account.Name, Visit__c
                                            FROM Opportunity WHERE Visit__c IN :visitIds ORDER BY CreatedDate DESC ];
            Map<String, List<Opportunity>> visitToOpportunities = new Map<String, List<Opportunity>>();
            for (Opportunity o : oppList) {
                String key = (String)o.Visit__c;
                if (!visitToOpportunities.containsKey(key)) visitToOpportunities.put(key, new List<Opportunity>());
                visitToOpportunities.get(key).add(o);
            }
            tw.visitToOpportunities = visitToOpportunities.isEmpty() ? new Map<String, List<Opportunity>>() : visitToOpportunities;
            System.debug('sampleDemoIds = ' + sampleDemoIds);
            List<Sub_Document__c> allSubDocuments = [
                SELECT Id, Name, File_Url__c, Document__c,
                    Document__r.Name, Document__r.Sample_Demo__c, 
                    Document__r.Opportunity__c, Document__r.Project__c, Document__r.Account__c,CreatedDate 
                FROM Sub_Document__c 
                WHERE Document__r.Sample_Demo__c IN :sampleDemoIds
                OR Document__r.Opportunity__c IN :opportunitiesIds
                OR Document__r.Project__c IN :projectsIds
                OR Document__r.Account__c IN :accountsIds
            ];
            
            Map<String, List<Sub_Document__c>> visitToSubDocuments = new Map<String, List<Sub_Document__c>>();
            
            for (Visit__c vsd : visitMap.values()) {
                List<Sub_Document__c> relatedDocs = new List<Sub_Document__c>();
                for (Sub_Document__c doc : allSubDocuments) {
                    if (vsd.Sample_Demo__c != null && doc.Document__r.Sample_Demo__c == vsd.Sample_Demo__c) {
                        relatedDocs.add(doc);
                    } else if (vsd.Opportunity__c != null && doc.Document__r.Opportunity__c == vsd.Opportunity__c) {
                        relatedDocs.add(doc);
                    } else if (vsd.Project__c != null && doc.Document__r.Project__c == vsd.Project__c) {
                        relatedDocs.add(doc);
                    } else if (vsd.Account__c != null && doc.Document__r.Account__c == vsd.Account__c) {
                        relatedDocs.add(doc);
                    }else if (vsd.Case__c != null && caseToSampleId.containsKey(vsd.Case__c) && doc.Document__r.Sample_Demo__c == caseToSampleId.get(vsd.Case__c)) {
                        relatedDocs.add(doc);
                    } 
                }
                visitToSubDocuments.put(vsd.Id, relatedDocs);
            }
            tw.visitToSubDocuments = visitToSubDocuments;
            System.debug('allSubDocuments = ' + allSubDocuments);
            
            
            // Filling the Visit -> List<ContentVersion> map
            List<ContentDocumentLink> cdlList = [SELECT ContentDocumentId, LinkedEntityId FROM ContentDocumentLink WHERE LinkedEntityId IN :visitIds];
            for (ContentDocumentLink cdl : cdlList) {
                if (!visitToContentDocMap.containsKey(cdl.LinkedEntityId)) {
                    visitToContentDocMap.put(cdl.LinkedEntityId, new List<String>());
                }
                visitToContentDocMap.get(cdl.LinkedEntityId).add(cdl.ContentDocumentId);
            }
            for (List<String> docIds : visitToContentDocMap.values()) {
                allContentDocIds.addAll(docIds);
            }
            List<ContentVersion> contentVersions = [SELECT Id, Title, Description, ContentDocumentId, VersionNumber, FileExtension, CreatedDate FROM ContentVersion WHERE ContentDocumentId IN :allContentDocIds AND IsLatest = TRUE ORDER BY CreatedDate DESC];
            for (ContentVersion cv : contentVersions) {
                for (String visitId : visitToContentDocMap.keySet()) {
                    if (visitToContentDocMap.get(visitId).contains(cv.ContentDocumentId)) {
                        if (!visitToContentVersionsMap.containsKey(visitId)) {
                            visitToContentVersionsMap.put(visitId, new List<ContentVersion>());
                        }
                        visitToContentVersionsMap.get(visitId).add(cv);
                    }
                }
            }
            List<Day_Visit_Plan__c> todayDayVisitRec = [SELECT Id, Start_Location__Longitude__s, Start_Location__Latitude__s, Start_Date__c,End_Date__c,OwnerId FROM Day_Visit_Plan__c WHERE Start_Date__c >= :startOfDay AND Start_Date__c < :endOfDay AND OwnerId =: UserInfo.getUserId() ORDER By CreatedDate ASC LIMIT 1];
            System.debug('todayDayVisitRec ==> ' + todayDayVisitRec);
            tw.todayDayVisitRec = todayDayVisitRec.isEmpty() ? new Day_Visit_Plan__c() : todayDayVisitRec[0];
            tw.todayVisits = todayVisits.isEmpty() ? new List<Visit__c>() : todayVisits;
            tw.mapOfVisits = mapOfVisits.isEmpty() ? new Map<String, List<Visit__c>>() : mapOfVisits;
            tw.visitToContentVersionsMap = visitToContentVersionsMap.isEmpty() ? new Map<String, List<ContentVersion>>() : visitToContentVersionsMap;

            //getting cts users--->lakshmi
            String userId = UserInfo.getUserId();
            if(String.isNotBlank(userId)){
                List<User> usersList = [SELECT Id,Profile.Name FROM User WHERE Id =:userId AND Profile.Name = 'Service Consultant'];
                tw.isCtsUser = usersList.isEmpty() ? false : true;
            }
        }catch(Exception e){
            System.debug('Error has Occured: '+e.getMessage()+' at Line: '+e.getLineNumber());
        }
        return tw;
    }
    
    @AuraEnabled
    public static void updateVisitFeedback(Id visitId, String feedback) {
        Visit__c visit = [SELECT Id, Visit_Feedback__c FROM Visit__c WHERE Id = :visitId];
        visit.Visit_Feedback__c = feedback;
        update visit;
    }
    
    public class visitWrapper {
        @AuraEnabled public List<Visit__c> todayVisits {get;set;}
        @AuraEnabled public Day_Visit_Plan__c todayDayVisitRec {get;set;}
        @AuraEnabled public Map<String, List<Visit__c>> mapOfVisits {get;set;}
        @AuraEnabled public Map<String, List<ContentVersion>> visitToContentVersionsMap {get;set;}
        @AuraEnabled public Map<String, List<Sub_Document__c>> visitToSubDocuments {get;set;}
        @AuraEnabled public Map<String, List<Sample_Demo__c>> visitToSamples {get;set;}
        @AuraEnabled public Map<String, List<Opportunity>> visitToOpportunities {get;set;}
        @AuraEnabled public Boolean isCtsUser {get;set;}
    }
    
    @AuraEnabled
    public static String createUploadSession1(String fileName, String visitId) {
        try{
            System.debug('fileName==>'+fileName);
            System.debug('visitId==>'+visitId);
            String uploadUrl;
            List<Visit__c> visitRecords = [select Id,Sample_Demo__c,Opportunity__c,Project__c,Account__c,Lead__c,Case__c,Case__r.Sample_Demo__c from Visit__c where Id =: visitId Limit 1];
            List<Document__c>documentRecords;
            if (!visitRecords.isEmpty()) {
                Visit__c visit = visitRecords[0];
                Id parentIdToUse;
                if (visit.Lead__c != null) {
                    parentIdToUse = visit.Lead__c;
                    documentRecords = [
                        SELECT Id, Name, Parent_Document__c, Document_Id__c, Sample_Demo__c, Opportunity__c, Project__c, Lead__c, Account__c 
                        FROM Document__c 
                        WHERE Lead__c =:parentIdToUse 
                        AND Name = 'Uploaded During Visit' 
                        Limit 1
                    ];
                }
                else if (visit.Sample_Demo__c != null) {
                    parentIdToUse = visit.Sample_Demo__c;
                    documentRecords = [
                        SELECT Id, Name, Parent_Document__c, Document_Id__c, Sample_Demo__c, Opportunity__c, Project__c, Lead__c, Account__c 
                        FROM Document__c 
                        WHERE Sample_Demo__c =:parentIdToUse 
                        AND Name = 'Uploaded During Visit' 
                        Limit 1
                    ];
                } else if (visit.Opportunity__c != null) {
                    parentIdToUse = visit.Opportunity__c;
                    documentRecords = [
                        SELECT Id, Name, Parent_Document__c, Document_Id__c, Sample_Demo__c, Opportunity__c, Project__c, Lead__c, Account__c 
                        FROM Document__c 
                        WHERE Opportunity__c =:parentIdToUse 
                        AND Name = 'Uploaded During Visit' 
                        Limit 1
                    ];
                } else if (visit.Project__c != null) {
                    parentIdToUse = visit.Project__c;
                    documentRecords = [
                        SELECT Id, Name, Parent_Document__c, Document_Id__c, Sample_Demo__c, Opportunity__c, Project__c, Lead__c, Account__c 
                        FROM Document__c 
                        WHERE Project__c =:parentIdToUse 
                        AND Name = 'Uploaded During Visit' 
                        Limit 1
                    ];
                }else if (visit.Account__c != null) {
                    parentIdToUse = visit.Account__c;
                    System.debug('parentIdToUse ===> ' + parentIdToUse);
                    documentRecords = [
                        SELECT Id, Name, Parent_Document__c, Document_Id__c, Sample_Demo__c, Opportunity__c, Project__c, Lead__c, Account__c 
                        FROM Document__c 
                        WHERE Account__c =:parentIdToUse 
                        AND Name = 'Uploaded During Visit'  
                        Limit 1
                    ];
                }else if (visit.Case__c != null && visit.Case__r.Sample_Demo__c!=null) {
                    parentIdToUse = visit.Case__r.Sample_Demo__c;
                    List<Case> cs = [SELECT Id, CaseNumber FROM Case WHERE Id = : visit.Case__c LIMIT 1];
                    if(cs.isEmpty()){
                        System.debug('parent case not found ===> ' + visit.Case__c);
                        return '';
                    }
                    documentRecords = [
                        SELECT Id, Name, Parent_Document__c, Document_Id__c, Sample_Demo__c, Opportunity__c, Project__c, Lead__c, Account__c 
                        FROM Document__c 
                        WHERE Sample_Demo__c =:parentIdToUse 
                        AND Name = 'Uploaded During Visit'
                        // AND Name = :cs[0].CaseNumber 
                        Limit 1
                    ];
                }
                
                
                System.debug('documentRecords==>'+documentRecords);
                if(!documentRecords.isEmpty()){
                    return documentRecords[0].Id;
                    // uploadUrl = folderFileManagerController.createUploadSession(fileName,documentRecords[0].Id);
                    // return uploadUrl;
                }
            }
            
            
        }catch(Exception e){
            System.debug('Error has Occured: '+e.getMessage()+' at Line: '+e.getLineNumber());
        }
        return null;
    }
    
    @AuraEnabled(cacheable= true)
    public static Map<String, List<String>> getAllPickListVal(Map<String, String> ObjectByField){
        Map<String, List<String>> picklistValByField = new Map<String, List<String>>();
        for(String fields : ObjectByField.keySet()){
            picklistValByField.put(fields, getPicklistValues(ObjectByField.get(fields), fields));
        }
        return picklistValByField;
    }
    
    @AuraEnabled(cacheable= true)
    public static List<String> getPicklistValues(String objName, String fieldName){
        List<String> options = new List<String>();
        Map<String, String> mapPickListValues = new Map<String, String>();
        Schema.SObjectType objSobjectType = Schema.getGlobalDescribe().get(objName);
        Schema.DescribeSObjectResult objDescribeSobject = objSobjectType.getDescribe();
        Map<String, Schema.SObjectField> mapFields = objDescribeSobject.fields.getMap();
        List<Schema.PicklistEntry> lstPickListValues = mapFields.get(fieldName).getDescribe().getPickListValues();
        for (Schema.PicklistEntry objPickList : lstPickListValues) {
            options.add(objPickList.getValue());
        }
        return options;
    }
    
}