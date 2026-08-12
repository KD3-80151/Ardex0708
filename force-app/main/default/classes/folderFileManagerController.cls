/**
* @Vamsi Krishna
**/

public without sharing class folderFileManagerController {

	@AuraEnabled(cacheable=false)
    public static List<Document__c> getDocuments(Id accId){
        try {
            System.debug('accId ===> ' + accId);
            List<Document__c> documentList = [SELECT Id, Name, Account__c, (SELECT Id, Name, Parent_Document__c, Document_Id__c, (SELECT Id, Document__c, File_URL__c, Name FROM Sub_Documents__r) FROM Documents__r), (SELECT Id, Document__c, File_Url__c, Name FROM Sub_Documents__r) FROM Document__c Where Account__c =:accId];
            System.debug('size ==> ' + documentList.size());
            if(!documentList.isEmpty()){
                return documentList;
            }
            return null;
        } catch (Exception e) {
            system.debug('Error ===> ' + e.getMessage());
            system.debug('line ===> ' + e.getLineNumber());
            return null;
        }
    }

    @AuraEnabled(cacheable=false)
    public static List<Document__c> getDocumentsOnOpp(Id oppId){
        try {
            System.debug('oppId ===> ' + oppId);
            List<Document__c> documentList = [SELECT Id, Name, Account__c, Opportunity__c, (SELECT Id, Name, Parent_Document__c, Document_Id__c,Opportunity__c, (SELECT Id, Document__c, File_URL__c, Name FROM Sub_Documents__r) FROM Documents__r), (SELECT Id, Document__c, File_Url__c, Name FROM Sub_Documents__r) FROM Document__c Where Opportunity__c =:oppId];
            System.debug('size ==> ' + documentList.size());
            if(!documentList.isEmpty()){
                return documentList;
            }
            return null;
        } catch (Exception e) {
            system.debug('Error ===> ' + e.getMessage());
            system.debug('line ===> ' + e.getLineNumber());
            return null;
        }
    }
    
    // Added By Indu
    @AuraEnabled(cacheable=false)
    public static List<Document__c> getDocumentsOnLead(Id leadId){
        try {
            System.debug('leadId ===> ' + leadId);
            List<Document__c> documentList = [
                SELECT Id, Name, Lead__c, Document_Id__c,
                       (SELECT Id, Name, Parent_Document__c, Document_Id__c, (SELECT Id, Document__c, File_URL__c, Name FROM Sub_Documents__r) FROM Documents__r),
                       (SELECT Id, Document__c, File_Url__c, Name FROM Sub_Documents__r)
                FROM Document__c 
                WHERE Lead__c = :leadId
            ];
            if(!documentList.isEmpty()){
                return documentList;
            }
            return null;
        } catch (Exception e) {
            system.debug('Error ===> ' + e.getMessage());
            system.debug('Line ===> ' + e.getLineNumber());
            return null;
        }
    }

    @AuraEnabled
	public static Boolean createFolder(String folderName, String accId) {
        try {
            if (String.isBlank(folderName)) {
                return false;
            }
            List<Account> getAccountRec = [select Id,Document_Id__c from Account Where Id =: accId];
          String parentfolderId = createOneDriveFolder(folderName,getAccountRec[0].Document_Id__c);
            Document__c doc = new Document__c(
                Name = folderName,
                Account__c = accId,
                Document_Id__c = parentfolderId
            );
            insert doc;
            return true;
        } catch (Exception e) {
            System.debug('Error in createFolder ==> ' + e.getMessage());
            System.debug('Line number ===> ' + e.getLineNumber());
            return false;
        }
    }
    
    // Added By Indu
    @AuraEnabled
    public static Boolean createLeadFolder(String folderName, Id leadId) {
            try {
            if (String.isBlank(folderName) || leadId == null) {
                return false;
            }
    
            String topLevelParentId = null; 
    
            String parentfolderId = folderFileManagerController.createOneDriveFolder(folderName, topLevelParentId); 
    
            if (String.isBlank(parentfolderId)) {
                throw new AuraHandledException('Failed to get OneDrive folder ID after creation.');
            }
    
            Document__c doc = new Document__c(
                Name = folderName, 
                Lead__c = leadId, 
                Document_Id__c = parentfolderId 
            );
            insert doc; 
            return true;
        } catch (Exception e) {
            System.debug('Error in createLeadFolder ==> ' + e.getMessage());
            System.debug('Line number ===> ' + e.getLineNumber());
            return false;
        }
    }

    @AuraEnabled
    public static String createOneDriveFolder(String folderName,String parentfolderId) {

        OneDriveService svc = new OneDriveService();
        String token = svc.getAccessToken();
        System.debug('token==>'+token);
        if (String.isBlank(token)) {
            throw new AuraHandledException('Failed to authenticate with OneDrive.');
        }

        HttpRequest req = new HttpRequest();
        req.setMethod('POST');
        String endpointUrl;
        String userId = 'data.salesforce@ardexendura.com'; //'vamsi.krishna@utilitarianlabs.com';
        if (String.isBlank(parentfolderId)) {
        
       	 endpointUrl = 'https://graph.microsoft.com/v1.0/users/' + userId + '/drive/root/children';
        } else {
            // Parent folderId provided - create inside it
            endpointUrl = 'https://graph.microsoft.com/v1.0/users/' + userId + '/drive/items/' + parentfolderId + '/children';
        }
          


      //   String driveId = '9d94cb2f-05ce-4ac3-96a0-8a8a97437d2a'; 

    //String endpointUrl = 'https://graph.microsoft.com/v1.0/drives/' + driveId + '/root/children';

        req.setEndpoint(endpointUrl);
        req.setHeader('Authorization', 'Bearer ' + token);
        req.setHeader('Content-Type', 'application/json');

        String body = JSON.serialize(new Map<String, Object>{
            'name' => folderName,
            'folder' => new Map<String, Object>(),
            '@microsoft.graph.conflictBehavior' => 'rename'
        });

        req.setBody(body);
        req.setTimeout(60000);

        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() >= 200 && res.getStatusCode() < 300) {
            Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
            String folderId = String.valueOf(result.get('id'));
            System.debug('Created folder ID: ' + folderId);
            return folderId;
        } else {
            throw new AuraHandledException('Failed to create folder: ' + res.getBody());
        }
    }

    @AuraEnabled
    public static String createUploadSession(String fileName,String folderId) {
        OneDriveService svc = new OneDriveService();
        String token = svc.getAccessToken();
        if (String.isBlank(token)) {
            throw new AuraHandledException('Failed to authenticate with OneDrive.');
        }
        List<Document__c> getDocument;
        String parentFolderId;
        if(folderId != null){
            getDocument = [SELECT Id, Name, Account__c,Document_Id__c, (SELECT Id, Name, Parent_Document__c, Document_Id__c, (SELECT Id, Document__c, File_URL__c, Name FROM Sub_Documents__r) FROM Documents__r), (SELECT Id, Document__c, File_Url__c, Name FROM Sub_Documents__r) FROM Document__c Where Id =: folderId Limit 1];
            parentFolderId = getDocument[0].Document_Id__c;
        }

        HttpRequest req = new HttpRequest();
        req.setMethod('POST');

        String userId =  'data.salesforce@ardexendura.com'; //'vamsi.krishna@utilitarianlabs.com';
        String endpointUrl = 'https://graph.microsoft.com/v1.0/users/'+ userId + '/drive/items/' + parentFolderId + ':/' + EncodingUtil.urlEncode(fileName, 'UTF-8') + ':/createUploadSession';
        req.setEndpoint(endpointUrl);
        req.setHeader('Authorization', 'Bearer ' + token);
        req.setHeader('Content-Type', 'application/json');
        req.setBody('{"item": {"@microsoft.graph.conflictBehavior": "rename"}}');
        req.setTimeout(60000);

        // Send request
        Http http = new Http();
        HttpResponse res = http.send(req);
        if (res.getStatusCode() >= 200 && res.getStatusCode() < 300) {
            Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
            System.debug('result==>'+result);
            return String.valueOf(result.get('uploadUrl'));
        } else {
            throw new AuraHandledException('Failed to create upload session: ' + res.getBody());
        }
    }

     @AuraEnabled
    public static String uploadChunk(String uploadUrl, String base64Chunk, Integer startByte, Integer endByte, Integer totalSize) {
        System.debug('uploadUrl==>'+uploadUrl);
        System.debug('base64Chunk==>'+base64Chunk);
        System.debug('startByte==>'+startByte);
        System.debug('endByte==>'+endByte);
        System.debug('totalSize==>'+totalSize);
        Blob chunkBlob = EncodingUtil.base64Decode(base64Chunk);
        HttpRequest req = new HttpRequest();
        req.setMethod('PUT');
        req.setEndpoint(uploadUrl);
        req.setHeader('Content-Range', 'bytes ' + startByte + '-' + (endByte - 1) + '/' + totalSize);
        req.setHeader('Content-Length', String.valueOf(chunkBlob.size()));
        req.setBodyAsBlob(chunkBlob);
        req.setTimeout(120000);

        Http http = new Http();
        HttpResponse res = http.send(req);
        
        if (res.getStatusCode() == 200 || res.getStatusCode() == 201 || res.getStatusCode() == 202) {
            return res.getBody();
        } else {
            System.debug('entered..');
            throw new AuraHandledException('Failed chunk upload: ' + res.getBody());
        }
    }

	@AuraEnabled
    public static String createSubDocumentWithPublicLink(String itemId, String parentDocumentId, String fileName, String tenderDocFrom) {
        System.debug('itemId==>'+itemId);
        System.debug('parentDocumentId==>'+parentDocumentId);
        OneDriveService svc = new OneDriveService();
        String token = svc.getAccessToken();
        if (String.isBlank(token)) {
            throw new AuraHandledException('Failed to authenticate with OneDrive.');
        }
        String userId = 'data.salesforce@ardexendura.com';   //vamsi.krishna@utilitarianlabs.com
        HttpRequest req = new HttpRequest();
        req.setEndpoint('https://graph.microsoft.com/v1.0/users/' + userId + '/drive/items/' + itemId + '/createLink');
        req.setMethod('POST');
        req.setHeader('Authorization', 'Bearer ' + token);
        req.setHeader('Content-Type', 'application/json');
        req.setBody('{"type":"view","scope":"anonymous"}');
        req.setTimeout(60000);

        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() < 200 || res.getStatusCode() >= 300) {
              System.debug('Graph Response: ' + res.getBody());
            throw new AuraHandledException('Failed to create sharing link: ' + res.getBody());
        }

        Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        Map<String, Object> link = (Map<String, Object>) result.get('link');
        String webUrl = String.valueOf(link.get('webUrl'));
        System.debug('webUrl==>'+webUrl);

        Sub_Document__c subDoc = new Sub_Document__c();
        subDoc.Name = fileName;
        subDoc.Document__c = parentDocumentId;
        subDoc.File_Url__c = webUrl;
        subDoc.Tender_Uploaded_From__c = tenderDocFrom != null ? tenderDocFrom : '';
        insert subDoc;

        return subDoc.Id;
    }

@AuraEnabled
public static String createSubDocumentEmbedUrl(String itemId, String parentDocumentId, String fileName) {
    OneDriveService svc = new OneDriveService();
    String token = svc.getAccessToken();
    if (String.isBlank(token)) {
        throw new AuraHandledException('Failed to authenticate with OneDrive.');
    }

    String userId = 'data.salesforce@ardexendura.com';
    Http http = new Http();

    // Step 1: Create anonymous view link to set permissions
    HttpRequest shareReq = new HttpRequest();
    shareReq.setEndpoint('https://graph.microsoft.com/v1.0/users/' + userId + '/drive/items/' + itemId + '/createLink');
    shareReq.setMethod('POST');
    shareReq.setHeader('Authorization', 'Bearer ' + token);
    shareReq.setHeader('Content-Type', 'application/json');
    shareReq.setBody('{"type":"view","scope":"anonymous"}');

    HttpResponse shareRes = http.send(shareReq);
    System.debug('shareRes==>'+shareRes.getStatusCode());
    if (shareRes.getStatusCode() < 200 || shareRes.getStatusCode() >= 300) {
        System.debug('Share Link Response: ' + shareRes.getBody());
        throw new AuraHandledException('Failed to create sharing link: ' + shareRes.getBody());
    }

    // Step 2: Get metadata to retrieve UniqueId
    HttpRequest metadataReq = new HttpRequest();
    metadataReq.setEndpoint('https://graph.microsoft.com/v1.0/users/' + userId + '/drive/items/' + itemId);
    metadataReq.setMethod('GET');
    metadataReq.setHeader('Authorization', 'Bearer ' + token);

    HttpResponse metadataRes = http.send(metadataReq);

    if (metadataRes.getStatusCode() != 200) {
        System.debug('Metadata Response: ' + metadataRes.getBody());
        throw new AuraHandledException('Failed to get item metadata: ' + metadataRes.getBody());
    }

    Map<String, Object> meta = (Map<String, Object>) JSON.deserializeUntyped(metadataRes.getBody());
    System.debug('meta-->'+meta);

    // Extract UniqueId from downloadUrl
    String downloadUrl = (String)meta.get('@microsoft.graph.downloadUrl');
    String uniqueId;
    Integer idx = downloadUrl.indexOf('UniqueId=');
    if (idx > 0) {
        Integer endIdx = downloadUrl.indexOf('&', idx);
        if (endIdx > 0) {
            uniqueId = downloadUrl.substring(idx + 9, endIdx);
        } else {
            uniqueId = downloadUrl.substring(idx + 9);
        }
    }
    if (String.isBlank(uniqueId)) {
        throw new AuraHandledException('UniqueId not found.');
    }

    // Step 3: Build embed URL
    String embedUrl = 'https://ardexindia-my.sharepoint.com/personal/data_salesforce_ardexendura_com/_layouts/15/embed.aspx?UniqueId=' + uniqueId;

    // Store in Salesforce
    Sub_Document__c subDoc = new Sub_Document__c();
    subDoc.Name = fileName;
    subDoc.Document__c = parentDocumentId;
    subDoc.File_Url__c = embedUrl;
    insert subDoc;

    return subDoc.Id;
}

    @AuraEnabled
    public static Boolean updateTechnicalDocFlag(Id oppId) {
        try {
            if (String.isBlank(oppId)) {
                return false;
            }
            
            Opportunity opp = new Opportunity(
                Id = oppId,
                Technical_Doc_Uploaded__c = true,
                StageName = 'Technical Discussion'
            );
            
            update opp;
            
            System.debug('Technical_Doc_Uploaded__c flag updated successfully for Opportunity: ' + oppId);
            return true;
            
        } catch (Exception e) {
            System.debug('Error in updateTechnicalDocFlag ==> ' + e.getMessage());
            System.debug('Line number ===> ' + e.getLineNumber());
            throw new AuraHandledException('Failed to update Technical Doc flag: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static Boolean createOppFolder(String folderName, Id oppId) {
        try {
            if (String.isBlank(folderName) || oppId == null) {
                return false;
            }

            String parentFolderId = folderFileManagerController.createOneDriveFolder(folderName, null);

            if (String.isBlank(parentFolderId)) {
                throw new AuraHandledException('Failed to create folder in OneDrive.');
            }

            Document__c doc = new Document__c(
                Name = folderName,
                Opportunity__c = oppId,
                Document_Id__c = parentFolderId
            );
            insert doc;

            return true;

        } catch (Exception e) {
            System.debug('Error in createOppFolder ==> ' + e.getMessage());
            System.debug('Line number ===> ' + e.getLineNumber());
            return false;
        }
    }
        
   @AuraEnabled(cacheable=true)
public static List<Sub_Document__c> getSubDocsForOpportunity(Id oppId) {
    system.debug('oppId==>'+oppId);
    if (oppId == null) {
        return new List<Sub_Document__c>();
    }
    try {
        Id resolvedOppId = oppId;
        system.debug('resolvedOppId1==>'+resolvedOppId);

        if (oppId.getSObjectType() == Lead.SObjectType) {
            Lead ld = [SELECT Id, Specification_Opportunity__c FROM Lead WHERE Id = :oppId LIMIT 1];
            resolvedOppId = ld.Specification_Opportunity__c;
            if (resolvedOppId == null) {
                return new List<Sub_Document__c>();
            }
        }
        system.debug('resolvedOppId2==>'+resolvedOppId);


        List<Document__c> docs = [
            SELECT Id, Name,
                (SELECT Id, Name, File_Url__c FROM Sub_Documents__r)
            FROM Document__c
            WHERE Opportunity__c = :resolvedOppId and Name = 'Tender Document'
        ];

        List<Sub_Document__c> allSubDocs = new List<Sub_Document__c>();
        for (Document__c doc : docs) {
            allSubDocs.addAll(doc.Sub_Documents__r);
        }

        return allSubDocs;

    } catch (Exception e) {
        throw new AuraHandledException('Error fetching sub docs: ' + e.getMessage());
    }
}

  

}