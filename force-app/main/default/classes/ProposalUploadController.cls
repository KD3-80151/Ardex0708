public with sharing class ProposalUploadController {

    @AuraEnabled
    public static Id saveToNotesAndAttachments(Id opportunityId, String fileName, String base64Data, String contentType, String description) {
        Attachment att = buildAttachment(opportunityId, fileName, base64Data, contentType, description);
        System.debug('att===>'+att);
       
        if(att != null){ insert att; } 
        
        return att.Id;
    }

    public class FileParam {
        @AuraEnabled public String fileName;
        @AuraEnabled public String base64Data;
        @AuraEnabled public String contentType;
        @AuraEnabled public String description;
    }

    //todo -- never called --- used later 
    @AuraEnabled
    public static List<Id> saveMultipleToNotesAndAttachments(Id opportunityId, List<FileParam> files) {
        if (opportunityId == null) {
            throw new AuraHandledException('Opportunity Id is required.');
        }
        if (files == null || files.isEmpty()) {
            throw new AuraHandledException('No files received.');
        }

        List<Attachment> toInsert = new List<Attachment>();
        System.debug('files===>'+files);
        for (FileParam f : files) {
            if (f == null) continue;
            if (String.isBlank(f.fileName))   throw new AuraHandledException('File name is required.');
            if (String.isBlank(f.base64Data)) throw new AuraHandledException('File content is empty.');
            toInsert.add(buildAttachment(opportunityId, f.fileName, f.base64Data, f.contentType, f.description));
        }
        insert toInsert;
        return new List<Id>(new Map<Id, Attachment>(toInsert).keySet());
    }

    private static Attachment buildAttachment(Id parentId, String fileName, String base64Data, String contentType, String description) {
        if (parentId == null)        throw new AuraHandledException('Opportunity Id is required.');
        if (String.isBlank(fileName)) throw new AuraHandledException('File name is required.');
        if (String.isBlank(base64Data)) throw new AuraHandledException('File content is empty.');

        Attachment att = new Attachment();
        att.ParentId    = parentId;
        att.Name        = fileName;
        att.ContentType = String.isBlank(contentType) ? 'application/octet-stream' : contentType;
        att.Body        = EncodingUtil.base64Decode(base64Data);
        if (!String.isBlank(description)) { att.Description = description;}
        return att;
    }
}