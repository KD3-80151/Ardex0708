public class documentTriggerHandler {
    public static void afterInsert(List<Document__c> docList) {
        try {
            system.debug('after insert');
            List<Document__c> tenderDocs = new List<Document__c>();
            for (Document__c d : docList) {
                if (d.Name == 'Tender Document' && d.Lead__c != null) {
                    tenderDocs.add(d);
                }
            }
            Set<Id> leadIds = new Set<Id>();
            if (!tenderDocs.isEmpty()){
                for (Document__c d : tenderDocs) {
                    leadIds.add(d.Lead__c);
                }
            } 
            
            Map<Id, Lead> leadMap = new Map<Id, Lead>([
                SELECT Id, Specification_Opportunity__c,
                Specification_Opportunity__r.Id,
                (SELECT Id, Name FROM Documents__r WHERE Name = 'Tender Document')
                FROM Lead 
                WHERE Id IN :leadIds 
                AND Specification_Opportunity__c != null
            ]);
            Set<Id> oppIds = new Set<Id>();
            if (!leadMap.isEmpty()){
                for (Lead ld : leadMap.values()) {
                    if (ld.Specification_Opportunity__c != null) {
                        oppIds.add(ld.Specification_Opportunity__c);
                    }
                }
            }
            
            Map<Id, Document__c> oppDocsMap = new Map<Id, Document__c>([
                SELECT Id, Name, (SELECT Id, Name,File_Url__c,Tender_Uploaded_From__c FROM Sub_Documents__r) 
                FROM Document__c WHERE Opportunity__c IN :oppIds AND Name = 'Tender Document'
            ]);
            
            List<Sub_Document__c> newSubDocs = new List<Sub_Document__c>();
            for (Document__c insertedDoc : tenderDocs) {
                Lead ld = leadMap.get(insertedDoc.Lead__c);
                if (ld == null || ld.Specification_Opportunity__c == null) continue;
                
                for (Document__c oppDoc : oppDocsMap.values()) {
                    for (Sub_Document__c oppSubDoc : oppDoc.Sub_Documents__r) {
                        Sub_Document__c newSubDoc = oppSubDoc.clone(false, false, false, false);
                        newSubDoc.Document__c = insertedDoc.Id;
                        newSubDocs.add(newSubDoc);
                    }
                }
            }
            
            if (!newSubDocs.isEmpty()) {
                insert newSubDocs;
            }
            
            List<Document__c> salesOppTenderDocs = new List<Document__c>();
            for (Document__c d : docList) {
                if (d.Name == 'Tender Document' && d.Opportunity__c != null) {
                    salesOppTenderDocs.add(d);
                }
            }
            Set<Id> salesOppIds = new Set<Id>();
            if (!salesOppTenderDocs.isEmpty()){
                for (Document__c d : salesOppTenderDocs) {
                    salesOppIds.add(d.Opportunity__c);
                }
            }
                       
            Map<Id, Opportunity> salesOppMap = new Map<Id, Opportunity>([
                SELECT Id, Opportunity__c 
                FROM Opportunity 
                WHERE Id IN :salesOppIds 
                AND RecordType.DeveloperName = 'Sales' 
                AND Opportunity__c != null
            ]);
            Set<Id> parentOppIds = new Set<Id>();
            if (!salesOppMap.isEmpty()){
                for (Opportunity opp : salesOppMap.values()) {
                    parentOppIds.add(opp.Opportunity__c);
                }
            }
            
            Map<Id, List<Document__c>> parentOppDocsMap = new Map<Id, List<Document__c>>();
            for (Document__c doc : [
                SELECT Id, Opportunity__c,
                (SELECT Id, Name, File_Url__c, Tender_Uploaded_From__c FROM Sub_Documents__r) 
                FROM Document__c 
                WHERE Opportunity__c IN :parentOppIds 
                AND Name = 'Tender Document'
            ]) {
                if (!parentOppDocsMap.containsKey(doc.Opportunity__c)) {
                    parentOppDocsMap.put(doc.Opportunity__c, new List<Document__c>());
                }
                parentOppDocsMap.get(doc.Opportunity__c).add(doc);
            }
            
            List<Sub_Document__c> salesOppSubDocs = new List<Sub_Document__c>();
            for (Document__c insertedDoc : salesOppTenderDocs) {
                Opportunity salesOpp = salesOppMap.get(insertedDoc.Opportunity__c);
                if (salesOpp == null || salesOpp.Opportunity__c == null) continue;
                
                List<Document__c> parentDocs = parentOppDocsMap.get(salesOpp.Opportunity__c);
                if (parentDocs != null) {
                    for (Document__c parentDoc : parentDocs) {
                        for (Sub_Document__c parentSubDoc : parentDoc.Sub_Documents__r) {
                            Sub_Document__c newSubDoc = parentSubDoc.clone(false, false, false, false);
                            newSubDoc.Document__c = insertedDoc.Id;
                            salesOppSubDocs.add(newSubDoc);
                        }
                    }
                }
            }
            
            if (!salesOppSubDocs.isEmpty()) {
                insert salesOppSubDocs;
            }
            
        } catch (Exception ex) {
            System.debug('Error => ' + ex.getLineNumber() + ' :: ' + ex.getMessage());
        }
    }
}