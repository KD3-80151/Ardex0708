public with sharing class VerifyGstPartnershipDocsOnAccCOntroller {
    @AuraEnabled
    public static Boolean accountContainsGstParspSubDocs(String quoteId){
        try {
            System.debug('quoteId --->'+quoteId);
            if(String.isBlank(quoteId)){
                throw new AuraHandledException('Please enter the quote Id');
            }
            List<Quote> quotes = [SELECT Id,AccountId  FROM Quote WHERE Id =:quoteId AND GST_Certificate__c=true AND Partnership_document__c =true LIMIT 1];
            // List<Quote> quotes = [SELECT Id,AccountId  FROM Quote WHERE Id =:quoteId LIMIT 1];
            if(!quotes.isEmpty() && quotes[0].AccountId != null){
                return true;
            }else{
                return false;
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage()+e.getLineNumber());
            throw new AuraHandledException(e.getMessage());
        }
    }
    @AuraEnabled
    public static void captureVerifyDate(String quoteId){
        try {
            System.debug('quoteId --->'+quoteId);
            if(String.isBlank(quoteId)){
                throw new AuraHandledException('Please enter the quote Id');
            }
            List<Quote> quotes = [SELECT Id,GST_Certificate__c,Partnership_document__c,Verification_Status__c,Logistic_Verication_Response_Date__c,Documents_Reject_Reason__c FROM Quote WHERE Id=:quoteId];
            if(!quotes.isEmpty()){
                quotes[0].Verification_Status__c = 'Accepted';
                quotes[0].Logistic_Verication_Response_Date__c = System.today();
                update quotes[0];

                List<Purchase_Order__c> poList = [SELECT Id,Verification_Status__c FROM Purchase_Order__c WHERE QuoteId__c =:quotes[0].Id AND Verification_Status__c = 'Pending' LIMIT 1];
                if(!poList.isEmpty()){
                    poList[0].Verification_Status__c = 'Accepted';
                    update poList[0];
                }
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage()+e.getLineNumber());
            throw new AuraHandledException(e.getMessage());
        }
    }
    @AuraEnabled
    public static void captureRejectReason(String quoteId,String rejectReason){
        try {
            System.debug('quoteId --->'+quoteId);
            System.debug('rejectReason --->'+rejectReason);
            if(String.isBlank(rejectReason) || String.isBlank(quoteId)){
                throw new AuraHandledException('Please enter the reason for rejection');
            }
            List<Quote> quotes = [SELECT Id,GST_Certificate__c,Partnership_document__c,Verification_Status__c,Logistic_Verication_Response_Date__c,Documents_Reject_Reason__c FROM Quote WHERE Id=:quoteId];
            if(!quotes.isEmpty()){
                quotes[0].Verification_Status__c = 'Rejected';
                quotes[0].Logistic_Verication_Response_Date__c = System.today();
                quotes[0].Documents_Reject_Reason__c = rejectReason;
                update quotes[0];

                List<Purchase_Order__c> poList = [SELECT Id,Verification_Status__c FROM Purchase_Order__c WHERE QuoteId__c =:quotes[0].Id AND Verification_Status__c = 'Pending' LIMIT 1];
                if(!poList.isEmpty()){
                    poList[0].Verification_Status__c = 'Rejected';
                    update poList[0];
                }
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage()+e.getLineNumber());
            throw new AuraHandledException(e.getMessage());
        }
    }
    public class DocumentWrapper {
        @AuraEnabled public Id documentId;
        @AuraEnabled public String documentName;
        @AuraEnabled public List<SubDocumentWrapper> subDocuments = new List<SubDocumentWrapper>();
    }

    public class SubDocumentWrapper {
        @AuraEnabled public Id subDocumentId;
        @AuraEnabled public String subDocumentName;
        @AuraEnabled public String fileUrl;
    }
    @AuraEnabled(cacheable=true)
    public static List<DocumentWrapper> getVerificationDocuments(Id quoteId){

        List<DocumentWrapper> result = new List<DocumentWrapper>();

        if(quoteId == null){
            return result;
        }

        Quote qt = [
            SELECT Id, AccountId
            FROM Quote
            WHERE Id=:quoteId
            LIMIT 1
        ];

        if(qt.AccountId == null){
            return result;
        }

        List<Document__c> docs = [
            SELECT Id,
                Name
            FROM Document__c
            WHERE Account__c = :qt.AccountId
            AND Name IN ('GST','Partnership Deed')
            ORDER BY Name
        ];

        if(docs.isEmpty()){
            return result;
        }

        Map<Id,DocumentWrapper> wrapperMap = new Map<Id,DocumentWrapper>();

        for(Document__c d : docs){

            DocumentWrapper dw = new DocumentWrapper();
            dw.documentId = d.Id;
            dw.documentName = d.Name;

            wrapperMap.put(d.Id,dw);
        }

        List<Sub_Document__c> subDocs = [

            SELECT Id,
                Name,
                File_Url__c,
                Document__c

            FROM Sub_Document__c

            WHERE Document__c IN :wrapperMap.keySet()

            ORDER BY CreatedDate DESC
        ];

        for(Sub_Document__c sd : subDocs){

            SubDocumentWrapper sw = new SubDocumentWrapper();

            sw.subDocumentId = sd.Id;
            sw.subDocumentName = sd.Name;
            sw.fileUrl = sd.File_Url__c;

            wrapperMap.get(sd.Document__c).subDocuments.add(sw);
        }

        result.addAll(wrapperMap.values());

        return result;
    }
    
}