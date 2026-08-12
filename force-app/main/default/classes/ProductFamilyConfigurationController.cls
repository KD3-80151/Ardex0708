public with sharing class ProductFamilyConfigurationController {

    @AuraEnabled(cacheable=true)
    public static List<Product_Families__c> getProductFamilies() {
        return [SELECT Id, Name, Image_URL__c FROM Product_Families__c];
    }

    @AuraEnabled
    public static void createProductFamilies(List<String> familyNames) {
        List<Product_Families__c> newFamilies = new List<Product_Families__c>();
        for (String name : familyNames) {
            newFamilies.add(new Product_Families__c(Name = name));
        }
        insert newFamilies;
    }

    @AuraEnabled
    public static void uploadImageAndUpdateRecord(String recordName, String ImageName, String base64Data) {
   
        ContentVersion version = new ContentVersion();
        version.Title = ImageName;
        version.PathOnClient = '/' + ImageName;
        version.VersionData = EncodingUtil.base64Decode(base64Data);
        insert version;
        
        ContentDocumentLink cdl = new ContentDocumentLink();
        cdl.ContentDocumentId = [Select ContentDocumentId FROM ContentVersion WHERE Id = :version.Id].ContentDocumentId;
        cdl.LinkedEntityId = [Select Id From Product_Families__c Where Name=:recordName].Id;
        cdl.ShareType = 'V';
        cdl.Visibility = 'AllUsers';
        insert cdl;

        String baseUrl = URL.getOrgDomainUrl().toExternalForm().replace('salesforce', 'site');
        String Url = baseUrl + '/sfc/servlet.shepherd/version/download/' + version.Id;

        Product_Families__c family = [SELECT Id FROM Product_Families__c WHERE Name = :recordName LIMIT 1];
        family.Image_URL__c = Url;
        update family;
    }
}