public class projectHandler {
    
    public static void afterInsert(List<Project__c> newList) {
    try {
        List<Id> projIds = new List<Id>();
        for (Project__c proj : newList) {
            // if (proj.Account__c != null) {
                projIds.add(proj.Id);
            // }
        }
        System.enqueueJob(new CreateOneDriveFoldersQueueable(projIds));
        // Map<Id, Project__c> projMap = new Map<Id, Project__c>(
        //     [SELECT Id, Name, Account__r.Document_Id__c,Account__c,Account__r.Name  FROM Project__c WHERE Id IN :projIds]
        // );

        // for (Project__c proj : newList) {
        //     Project__c fullproj = projMap.get(proj.Id);
        //     if (fullproj != null && fullproj.Account__r.Document_Id__c != null) {
        //         String folderName = 'project_' + fullproj.Name;
        //         createFolder(folderName, fullproj.Id, fullproj.Account__r.Document_Id__c);
        //     }
        // }
    } catch (Exception e) {
        System.debug('Error in Project Project afterInsert: ' + e.getMessage());
        System.debug('Line number: ' + e.getLineNumber());
    }
}


    
   @future(callout=true)
public static void createFolder(String folderName, String projId, String parentFolderId) {
    try {
        if (String.isBlank(folderName)) return;

        String folderId = folderFileManagerController.createOneDriveFolder(folderName, parentFolderId);

        Document__c doc = new Document__c(
            Name = folderName,
            Project__c = projId,
            Document_Id__c = folderId
        );
        insert doc;

    } catch (Exception e) {
        System.debug('Error in createFolder ==> ' + e.getMessage());
        System.debug('Line number ===> ' + e.getLineNumber());
    }
}

}