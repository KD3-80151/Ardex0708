public with sharing class DocumentCreationHandler {
    public void CreateDocuments(List<SObject> sObjectList){
        try {
            System.debug('sObjectList==>'+sObjectList); 
            List<Document__c> documentsToInsert = new List<Document__c>();
            List<String> docIds = new List<String>();
            Map<String,List<Document_Category__c>> getAllData = new Map<String,List<Document_Category__c>>();
            List<Document_Category__c> getAllDocumentCategorys  = [SELECT Id, Name, Document_Master__r.Name, Document_Master__c, Document_Master__r.Record_Type__c from Document_Category__c ORDER BY Name];
            for(Document_Category__c docCat : getAllDocumentCategorys){
                String docMasterName = docCat.Document_Master__r.Name;
                String docMasterRecordType = docCat.Document_Master__r.Record_Type__c;
                if(docMasterRecordType != null && !getAllData.containsKey(docMasterRecordType)) {
                    getAllData.put(docMasterRecordType, new List<Document_Category__c>());
                }
                else if(docMasterRecordType == null && !getAllData.containsKey(docMasterName)) {
                    getAllData.put(docMasterName, new List<Document_Category__c>());
                }
                if(docMasterRecordType != null && getAllData.get(docMasterRecordType) != null) {
                    getAllData.get(docMasterRecordType).add(docCat);
                }
                else if(docMasterRecordType == null && getAllData.get(docMasterName) != null){
                    getAllData.get(docMasterName).add(docCat);
                }
            }
            System.debug('getAllData==>'+getAllData);
            
            for (SObject record : sObjectList){
                String recordName = record.getSObjectType().getDescribe().getLabel(); 
                System.debug('recordName==>'+recordName);
                if (getAllData.containsKey(recordName)){
                    System.debug('Inside if condition in DocumentCreationHandler');
                    List<Document_Category__c> relatedCategories = getAllData.get(recordName);          
                    for (Document_Category__c category : relatedCategories) {
                        Document__c newDoc = new Document__c();
                        newDoc.Name = category.Name;
                        if(recordName == 'Lead'){
                            List<Lead> leadList = [SELECT Id,Specification_Opportunity__c from Lead WHERE Id =: record.Id LIMIT 1];
                            newDoc.Lead__c = record.Id;  
                            
                            //creating Tender Documents only if Lead.Opportunity Specification is filled
                            if(!leadList.isEmpty() && leadList[0].Specification_Opportunity__c != null){
                                Document__c tenderDoc = new Document__c();
                                tenderDoc.Name = 'Tender Document';
                                tenderDoc.Lead__c = record.Id;
                                documentsToInsert.add(tenderDoc);
                            }
                        }
                        // else if(recordName == 'Unit'){
                        //     newDoc.Unit__c = record.Id;   
                        // }
                        // else if(recordName == 'Project'){
                        //     newDoc.Project__c = record.Id;
                        // }
                        documentsToInsert.add(newDoc);
                    }
                }
                else if(recordName == 'Account'){
                    Account acc = (Account) record;
                    Account acc1 = [SELECT Id,Name, RecordTypeId FROM Account WHERE Id = :acc.Id LIMIT 1];
                    String recordType = Schema.SObjectType.Account.getRecordTypeInfosById().get(acc1.RecordTypeId).getName();
                    System.debug('recordType==>'+recordType);
                    if (getAllData.containsKey(recordType)){
                        List<Document_Category__c> relatedCategories = getAllData.get(recordType);
                        for (Document_Category__c category : relatedCategories) {
                            Document__c newDoc = new Document__c();
                            newDoc.Name = category.Name;
                            newDoc.Account__c = record.Id;  
                            documentsToInsert.add(newDoc);
                        }
                    }
                }
                else if(recordName == 'Opportunity'){
                    Opportunity opp = (Opportunity) record;
                    Opportunity opp1 = [SELECT Id,Name, AccountId, RecordTypeId FROM Opportunity WHERE Id = :opp.Id LIMIT 1];
                    // Account acc = (Account) record;
                    // Account acc1 = [SELECT Id,Name, RecordTypeId FROM Account WHERE Id = :acc.Id LIMIT 1];
                    String recordType = Schema.SObjectType.Opportunity.getRecordTypeInfosById().get(opp1.RecordTypeId).getName();
                    System.debug('recordType==>'+recordType);
                    if (getAllData.containsKey(recordType)){
                        List<Document_Category__c> relatedCategories = getAllData.get(recordType);
                        for (Document_Category__c category : relatedCategories) {
                            Document__c newDoc = new Document__c();
                            newDoc.Name = category.Name;
                            newDoc.Account__c = opp1.AccountId;
                            newDoc.Opportunity__c = record.Id;  
                            documentsToInsert.add(newDoc);
                        }
                    }
                }
                else if(recordName == 'Project') {
                    Project__c proj = (Project__c) record;
                    Project__c proj1 = [SELECT Id,Name FROM Project__c WHERE Id = :proj.Id LIMIT 1];
                    Document__c newDoc = new Document__c();
                    newDoc.Name = proj1.Name;
                    newDoc.Project__c = record.Id;  
                    documentsToInsert.add(newDoc);
                }
                else if(recordName == 'Sample Request/Training') {
                    Sample_Demo__c sample = (Sample_Demo__c) record;
                    Sample_Demo__c sample1 = [SELECT Id, Name, Account__c, Account__r.Document_Id__c, Lead__c, Lead__r.Document_Id__c, Opportunity__c, Opportunity__r.Document_Id__c FROM Sample_Demo__c WHERE Id = :sample.Id];
                    Document__c newDoc = new Document__c();
                    newDoc.Name = sample.Name;
                    newDoc.Sample_Demo__c = record.Id;  
                    if(sample1.Account__c != null) {
                        newDoc.Account__c = sample1.Account__c;
                    } else if(sample1.Lead__c != null) {
                        newDoc.Lead__c = sample1.Lead__c;
                    } else if(sample1.Opportunity__c != null) {
                        newDoc.Opportunity__c = sample1.Opportunity__c;
                    }
                    documentsToInsert.add(newDoc);
                }
                else if(recordName == 'Case') {
                    Case cas = (Case) record;
                    Case cas1 = [SELECT Id, CaseNumber, AccountId, Account.Document_Id__c, Opportunity__c, Opportunity__r.Document_Id__c, Project__c, Project__r.Document_Id__c, Sample_Demo__c, Sample_Demo__r.Document_Id__c FROM Case WHERE Id = :cas.Id LIMIT 1];
                    Document__c newDoc = new Document__c();
                    newDoc.Name = cas1.CaseNumber;
                    newDoc.Case__c = record.Id;
                    if(cas1.AccountId != null){
                        newDoc.Account__c = cas1.AccountId;
                    } else if(cas1.Opportunity__c != null){
                        newDoc.Opportunity__c = cas1.Opportunity__c;
                    } else if(cas1.Project__c != null){
                        newDoc.Project__c = cas1.Project__c;
                    } else if(cas1.Sample_Demo__c != null){
                        newDoc.Sample_Demo__c = cas1.Sample_Demo__c;
                    }
                    documentsToInsert.add(newDoc);
                }
                // else if(recordName == 'Document'){
                //     Document__c doc = (Document__c) record;
                //     Document__c docRec = [SELECT Id,Name,Account__c,Account__r.Name, Account__r.RecordTypeId FROM Document__c WHERE Id = :doc.Id LIMIT 1];
                //     String recordType = Schema.SObjectType.Account.getRecordTypeInfosById().get(docRec.Account__r.RecordTypeId).getName();
                //     System.debug('recordType==>'+recordType);
                //     if (getAllData.containsKey(recordType)){
                //         List<Document_Category__c> relatedCategories = getAllData.get(recordType);
                //         for (Document_Category__c category : relatedCategories) {
                //             if(recordType == 'Customer'){
                //                 Document__c newDoc = new Document__c();
                //                 newDoc.Name = category.Name;
                //                 newDoc.Parent_Document__c = record.Id;
                //                 documentsToInsert.add(newDoc);
                //             }
                //         }
                //     }
                // }               
                System.debug('documentsToInsert==>'+documentsToInsert);
            }
            insert documentsToInsert;
            for(Document__c doc : documentsToInsert){
                docIds.add(doc.Id);
            }
            
            if(docIds.size() > 0){
                System.enqueueJob(new CreateOneDriveFoldersQueueable(docIds));
            }
            
        } catch (Exception e) {
            System.debug('Error in Creating Documents: ' + e.getMessage() + ' at line: ' + e.getLineNumber());
        } 
    }
}