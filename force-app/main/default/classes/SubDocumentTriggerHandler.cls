public without sharing class SubDocumentTriggerHandler {

    private static SubDocumentTriggerHandler instance;
    private SubDocumentTriggerHandler() {}

    public static SubDocumentTriggerHandler getInstance() {
        if (instance == null) {
            instance = new SubDocumentTriggerHandler();
        }
        return instance;
    }

    public void updateParentAccount (List<Sub_Document__c> newRecords) {
        if(newRecords.isEmpty()) {
            System.debug('There are no records inserted.');
            return;
        }
        try{
            System.debug('newRecords ==> ' + newRecords);
            Set<String> subDocIds = new Set<String>();
            List<Account> accToUpdate = new List<Account>();
            for(Sub_Document__c eachSubDoc : newRecords) {
                if(eachSubDoc.Document__c != null) {
                    subDocIds.add(eachSubDoc.Id);
                }
            }
            List<Sub_Document__c> detailedSubDocList = [SELECT Id, Document__c, Document__r.Account__c, Document__r.Name FROM Sub_Document__c WHERE Id IN :subDocIds];
            for(Sub_Document__c eachSubDoc : detailedSubDocList) {
                if(eachSubDoc.Document__r.Account__c != null) {
                    Account acc = new Account(Id = eachSubDoc.Document__r.Account__c);
                    if(eachSubDoc.Document__r.Name == 'PAN') {
                        acc.PAN_Uploaded__c = true;
                    }
                    if(eachSubDoc.Document__r.Name == 'GST') {
                        acc.GST_Uploaded__c = true;
                    }
                    if(eachSubDoc.Document__r.Name == 'Cheque') {
                        acc.Cheque_Uploaded__c = true;
                    }
                    if(eachSubDoc.Document__r.Name == 'Ownership Deed') {
                        acc.Ownership_deed__c = true;
                    }
                    if(eachSubDoc.Document__r.Name == 'Partnership Deed') {
                        acc.Partnership_Deed_Upload__c = true;
                    }
                    if(eachSubDoc.Document__r.Name == 'Signed Dealership Agreement') {
                        acc.Dealership_Agreement_Uploaded__c = true;
                    }
                    if(acc.PAN_Uploaded__c || acc.GST_Uploaded__c || acc.Cheque_Uploaded__c || acc.Ownership_deed__c || acc.Partnership_Deed_Upload__c || acc.Dealership_Agreement_Uploaded__c) {
                        accToUpdate.add(acc);
                    }
                }
            }
            if(!accToUpdate.isEmpty()) {
                System.debug('accToUpdate ===> ' + accToUpdate);
                update accToUpdate;
            }
        } catch(Exception e) {
            System.debug('Error in updateParentAccount of TriggerOnSubDocument ===> ' + e.getMessage() + ' at Line ===> ' + e.getLineNumber() + ' stack trace ===> ' + e.getStackTraceString());
        }
    }
    
    public void tenderDocumentUpload(List<Sub_Document__c> subDocs){
        try{
            List<Id> subDocIds = new List<Id>();
            if(!subDocs.isEmpty()){ 
                for(Sub_Document__c sub : subDocs){
                    subDocIds.add(sub.Id);
                }
            }
            List<Sub_Document__c> newSubDocs = [SELECT Id,Name,Document__r.Name FROM Sub_Document__c WHERE Id IN: subDocIds AND Document__r.Name = 'Tender Document' AND Tender_Uploaded_From__c = 'Lead'];
        }catch(Exception e){
            system.debug('Error => ' + e.getLineNumber() + e.getMessage());
        }
    }
}