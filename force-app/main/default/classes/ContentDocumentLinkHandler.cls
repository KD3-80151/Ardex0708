public with sharing class ContentDocumentLinkHandler {
    public static void updateVisibility(List<ContentDocumentLink > newRecords){
        List<ContentDocumentLink> cdlToUpdate = new List<ContentDocumentLink>();
        if(!newRecords.isEmpty()){
            for (ContentDocumentLink cdl : newRecords) {
                if (cdl.LinkedEntityId != null && (cdl.LinkedEntityId.getSObjectType().getDescribe().getName() == 'Product2' || cdl.LinkedEntityId.getSObjectType().getDescribe().getName() == 'Blog__c')) {
                    cdl.Visibility = 'AllUsers';
                    cdlToUpdate.add(cdl);
                }
            }
        }
    }
}