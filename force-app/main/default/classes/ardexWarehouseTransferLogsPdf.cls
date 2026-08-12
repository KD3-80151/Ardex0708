public with sharing class ardexWarehouseTransferLogsPdf {
    @AuraEnabled
    public static string generatePdfAndSave(String recordId){
        try {
            PageReference pdfPage=Page.ArdexWarehouseTransferLogsPdf;
            pdfPage.getParameters().put('id',recordId);

            Blob pdfBlob=pdfPage.getContentAsPDF();

            System.debug('pdfBlob===>'+pdfBlob);

            List<ContentDocumentLink> cdlList=[SELECT Id,ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId=:recordId];

 
            ContentVersion cv=new ContentVersion();
            cv.Title=cdlList.size()!=null?'STO Indent Pdf('+(cdlList.size()+1)+')':'STO Indent Pdf';
            cv.PathOnClient='ArdexWarehouseTransferLogsPdf.pdf';
            cv.VersionData=pdfBlob;

            insert cv;
            Id contentDocumentId=[SELECT ContentDocumentId FROM ContentVersion WHERE Id=:cv.Id LIMIT 1].ContentDocumentId;
            System.debug('contentDocumentId===>'+contentDocumentId);
            ContentDocumentLink cdl=new ContentDocumentLink();
            cdl.ContentDocumentId=contentDocumentId;
            cdl.LinkedEntityId=recordId;
            cdl.ShareType='V';
            cdl.Visibility='AllUsers';
            insert cdl;
            System.debug('cdl===>'+cdl);

            return contentDocumentId;
            
        } catch (Exception e) {
            
            System.debug('Error at Line ' + e.getLineNumber() + ': ' + e.getMessage());
            throw new AuraHandledException(e.getMessage());
        }
    }
}