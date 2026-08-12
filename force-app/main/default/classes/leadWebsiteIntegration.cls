@RestResource(urlMapping='/leadWebsiteIntegration')
global without sharing class leadWebsiteIntegration {
    
    // @HttpPost
    // global static void API_CreateLeadJourney() {
    //     RestRequest req = RestContext.request;
    //     String requestString = req.requestBody.toString();
        
    //     RestResponse res = RestContext.response;
    //     IntegrationWrapper.APIResponseWrapper responseWrapper;
    //     String responseMessage;
        
    //     try {
    //         Map<String, Object> responseWrp = (Map<String, Object>) JSON.deserializeUntyped(requestString);
    //         responseMessage = processData(responseWrp);
    //         if (responseMessage.startsWith('Success')) {
    //             responseWrapper = new IntegrationWrapper.APIResponseWrapper('Success', 'Lead/Journey processed successfully.');
    //             res.statusCode = 200;
    //         } else {
    //             responseWrapper = new IntegrationWrapper.APIResponseWrapper('Error', responseMessage);
    //             res.statusCode = 400;
    //         }
    //         res.responseBody = Blob.valueOf(JSON.serialize(responseWrapper));
    //     } catch (Exception e) {
    //         System.debug('Exception: ' + e.getMessage() + ' Line: ' + e.getLineNumber());
    //         res.statusCode = 500;
    //         responseWrapper = new IntegrationWrapper.APIResponseWrapper('Error', 'Internal Server Error');
    //         res.responseBody = Blob.valueOf(JSON.serialize(responseWrapper));
    //     }
    // }
    
    // public static String processData(Map<String, Object> responseWrp) {
    //     try {
    //         String firstName = responseWrp.containsKey('firstName') ? (String) responseWrp.get('firstName') : null;
    //         String lastName = responseWrp.containsKey('lastName') ? (String) responseWrp.get('lastName') : null;
    //         String email = responseWrp.containsKey('email') ? (String) responseWrp.get('email') : null;
    //         String phone = responseWrp.containsKey('mobile') ? (String) responseWrp.get('mobile') : null;
    //         String company = responseWrp.containsKey('company') ? (String) responseWrp.get('company') : null;

    //         Map<String, Object> address = (Map<String, Object>) responseWrp.get('address');
    //         String postalCode = address != null ? (String) address.get('postalCode') : null;
            
    //         List<String> missingFields = new List<String>();
    //         if (String.isBlank(firstName)) missingFields.add('firstName');
    //         if (String.isBlank(lastName)) missingFields.add('lastName');
    //         if (String.isBlank(email)) missingFields.add('email');
    //         if (String.isBlank(phone)) missingFields.add('mobile');
    //         if (String.isBlank(company)) missingFields.add('company');
    //         if (String.isBlank(postalCode)) missingFields.add('address.postalCode');
            
    //         if (!missingFields.isEmpty()) {
    //             return 'Error: Missing required fields: ' + String.join(missingFields, ', ');
    //         }
    //         Lead leadRec = new Lead(FirstName = firstName, LastName = lastName, Email = email, Phone = phone, Company = company, LeadSource = 'Website', Status = 'New' );
    //         Journey__c journeyRec = new Journey__c(First_Name__c = firstName, Last_Name__c = lastName, Email__c = email, Mobile__c = phone, Company__c = company, Status__c = 'New', Stage__c = 'New', Classification__c = 'FTC', Source__c = 'Website',
    //                                 Address__CountryCode__s = address != null ? (String) address.get('countryCode') : null, Address__StateCode__s = address != null ? (String) address.get('stateCode') : null, Address__Street__s = address != null ? (String) address.get('street') : null,
    //                                 Address__City__s = address != null ? (String) address.get('city') : null, Address__PostalCode__s = postalCode);
    //         List<Lead> duplicateLeads = [SELECT Id FROM Lead WHERE (Email = :email OR Phone = :phone) AND IsConverted = false ORDER BY CreatedDate DESC LIMIT 1];
    //         List<Contact> duplicateContacts = [SELECT Id FROM Contact WHERE (Email = :email OR Phone = :phone) ORDER BY CreatedDate DESC LIMIT 1];
            
    //         if (!duplicateLeads.isEmpty()) {
    //             journeyRec.Lead__c = duplicateLeads[0].Id;
    //         } else if (!duplicateContacts.isEmpty()) {
    //             journeyRec.Contact__c = duplicateContacts[0].Id;
    //         } else {
    //             insert leadRec;
    //             journeyRec.Lead__c = leadRec.Id;
    //         }
    //         insert journeyRec;
            
    //         if (responseWrp.containsKey('productIds')) {
    //             List<Object> productIds = (List<Object>) responseWrp.get('productIds');
    //             List<Product_Interested_In__c> interestedProducts = new List<Product_Interested_In__c>();
    //             Set<String> productCodes = new Set<String>();
    //             for (Object codeObj : productIds) {
    //                 if (codeObj != null) {
    //                     productCodes.add((String) codeObj);
    //                 }
    //             }
    //             System.debug('Product Codes: ' + productCodes);
    //             List<Product2> prodList = [SELECT Id, ProductCode FROM Product2 WHERE ProductCode IN :productCodes];
    //             Map<String, String> codeToProductMap = new Map<String, String>();
    //             if(!prodList.isEmpty()) {
    //                 for (Product2 prod : prodList) {
    //                     codeToProductMap.put(prod.ProductCode, prod.Id);
    //                 }
    //             }
    //             System.debug('Code to Product Map: ' + codeToProductMap);
    //             for (String code : productCodes) {
    //                 if (codeToProductMap.containsKey(code)) {
    //                     interestedProducts.add(new Product_Interested_In__c(
    //                         Product__c = codeToProductMap.get(code),
    //                         Journey__c = journeyRec.Id
    //                     ));
    //                 }
    //             }
    //             if (!interestedProducts.isEmpty()) {
    //                 insert interestedProducts;
    //                 System.debug('interestedProducts inserted: ' + interestedProducts.size());
    //             }
    //         }
    //         return 'Success: Journey processed.';
    //     } catch (Exception e) {
    //         System.debug('Error in processData: ' + e.getMessage() + ' Line: ' + e.getLineNumber());
    //         return 'Error: ' + e.getMessage();
    //     }
    // }
}