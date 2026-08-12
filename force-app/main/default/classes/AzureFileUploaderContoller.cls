/**
* @File Name : AzureFileUploaderContoller.cls
* @Description :
* @Author : Vamsi
* @Last Modified By :
* @Last Modified On : May 23, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | May 23, 2025 |   | Initial Version
**/

public class AzureFileUploaderContoller {


	@AuraEnabled
    public static String uploadFileToAzure(String fileName, String base64Data, String contentType) {
        try {
			System.debug('fileName==>'+fileName);

			Datetime now = Datetime.now();
			String timestamp = now.format('yyyyMMdd_HHmmss');
			 fileName = 'Salesforce_Azure_File_Upload_Guide_' + timestamp + '.pdf';

            // Azure Blob URL + SAS token

            // Decode base64 to Blob
            Blob fileBody = EncodingUtil.base64Decode(base64Data);

            HttpRequest req = new HttpRequest();
            req.setEndpoint(azureBlobUrl);
            req.setMethod('PUT');
            req.setHeader('x-ms-blob-type', 'BlockBlob');
            req.setHeader('Content-Type', contentType);
            req.setHeader('x-ms-version', '2021-08-06');
            req.setBodyAsBlob(fileBody);

            Http http = new Http();
            HttpResponse res = http.send(req);
			System.debug('res==>'+res);

            if (res.getStatusCode() == 201 || res.getStatusCode() == 200) {
                return 'SUCCESS';
            } else {
                return 'FAILURE: ' + res.getBody();
            }
        } catch (Exception ex) {
            return 'ERROR: ' + ex.getMessage();
        }
    }


      @AuraEnabled(cacheable=true)
    public static String getAzureToken() {
        HttpRequest req = new HttpRequest();
        req.setEndpoint('https://login.microsoftonline.com/9d94cb2f-05ce-4ac3-96a0-8a8a97437d2a/oauth2/v2.0/token');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/x-www-form-urlencoded');

        req.setBody(body);

        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() == 200) {
            Map<String, Object> result = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
            return (String) result.get('access_token');
        } else {
            throw new AuraHandledException('Failed to fetch Azure token: ' + res.getBody());
        }
    }






}