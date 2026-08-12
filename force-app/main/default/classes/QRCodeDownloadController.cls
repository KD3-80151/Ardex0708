public with sharing class QRCodeDownloadController {

    public class QRCodeWrapper {
        @AuraEnabled public String title;
        @AuraEnabled public String fileExtension;
        @AuraEnabled public String versionData;        // used for desktop blob download
        @AuraEnabled public Id contentVersionId;
        @AuraEnabled public Id contentDocumentId;       // used for mobile native file preview/download
    }

    @AuraEnabled
    public static QRCodeWrapper getQRCode(Id recordId) {
        String qrCodeId = getQrCodeIdFromRecord(recordId);

        if (String.isBlank(qrCodeId)) {
            throw new AuraHandledException('No QR Code found on this record.');
        }

        List<ContentVersion> cvList = [
            SELECT Id, Title, FileExtension, VersionData, ContentDocumentId
            FROM ContentVersion
            WHERE Id = :qrCodeId
            LIMIT 1
        ];

        if (cvList.isEmpty()) {
            throw new AuraHandledException('QR Code file not found.');
        }

        ContentVersion cv = cvList[0];

        QRCodeWrapper wrapper = new QRCodeWrapper();
        wrapper.title = cv.Title;
        wrapper.fileExtension = cv.FileExtension;
        wrapper.versionData = EncodingUtil.base64Encode(cv.VersionData);
        wrapper.contentVersionId = cv.Id;
        wrapper.contentDocumentId = cv.ContentDocumentId;

        return wrapper;
    }

    private static String getQrCodeIdFromRecord(Id recordId) {
        Campaign rec = [
            SELECT QR_Code_Id__c
            FROM Campaign
            WHERE Id = :recordId
            LIMIT 1
        ];
        return rec.QR_Code_Id__c;
    }
}