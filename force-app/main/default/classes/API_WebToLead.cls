@RestResource(urlMapping='/createLead')
global without sharing class API_WebToLead {
    @HttpPost
    global static void createLead() {
        Restrequest request            = RestContext.request;
        Blob body                      = request.requestBody;
        String requestString           = body.toString();
        String responseBody;
        System.debug('request ===> ' + RestContext.request);

        try {
            Map<String, Object> requestWrp = (Map<String, Object>) JSON.deserializeUntyped(requestString);
            System.debug('requestWrp'+requestWrp);
            System.debug('requestString'+requestString);
            If(requestWrp != null) {
                String response = createLeadRec(requestWrp, request);
                if(response.startsWith('Success')){
                    RestContext.response.statusCode = 201; 
                    responseBody = JSON.serialize(new IntegrationWrapper.APIResponseWrapper('Success', response));
                    // HTTPUtility.getInstance().createServiceLogger(requestString, responseBody, '/web_lead', 'POST', 200, currentDateTime, currentDateTime, null);
                }else{
                    RestContext.response.statusCode = 400; 
                    responseBody = JSON.serialize(new IntegrationWrapper.APIResponseWrapper('Error', response));
                    // HTTPUtility.getInstance().createServiceLogger(requestString, responseBody, '/web_lead', 'POST', 400, currentDateTime, currentDateTime, null);
                }
                RestContext.response.responseBody = Blob.valueOf(responseBody);
            }
        } catch(Exception e) {
            System.debug('Error while creating lead for Web to lead form ===> ' + e.getMessage() + ' at line number ===> ' + e.getLineNumber() + ' Stack Trace String ===> ' + e.getStackTraceString());
            responseBody = JSON.serialize(new IntegrationWrapper.APIResponseWrapper('Error', 'Error while creating lead for Web to lead form ===> ' + e.getMessage()));
            RestContext.response.responseBody = Blob.valueOf(responseBody);
        }
    }

    private static String createLeadRec(Map<String,Object> requestWrp, Restrequest request) {
        try {
            
            String authKey = request.headers.get('x-auth-key') != null ? (String) request.headers.get('x-auth-key') : '';
            System.debug('authkey ==> ' + authkey);
            
            if(authkey == null || authkey == ''){
                return 'Error : Auth-Key is a mandatory field.';
            }
            if(authkey != System.Label.WebToLead_Authentication_Key){
                return 'Error : Auth-Key is incorrect.';
            }
            String firstName = requestWrp.containsKey('FirstName') != null ? (String) requestWrp.get('FirstName') : '';
            if(firstName == null || firstName == ''){
                return 'Error : FirstName is a mandatory field.';
            }
            String lastName = requestWrp.containsKey('LastName') != null ? (String) requestWrp.get('LastName') : '';
            if(lastName == null || lastName == ''){
                return 'Error : LastName is a mandatory field.';
            }
            String phone = requestWrp.containsKey('Phone') != null ? (String) requestWrp.get('Phone') : '';
            if(phone == null || phone == ''){
                return 'Error : Phone is a mandatory field.';
            }
            String zip = requestWrp.containsKey('PostalCode') != null ? (String) requestWrp.get('PostalCode') : '';
            if(zip == null || zip == ''){
                return 'Error : PostalCode is a mandatory field.';
            }
            String street = requestWrp.containsKey('Street') != null ? (String) requestWrp.get('Street') : '';
            if(street == null || street == ''){
                return 'Error : Street is a mandatory field.';
            }
            String city = requestWrp.containsKey('City') != null ? (String) requestWrp.get('City') : '';
            if(city == null || city == ''){
                return 'Error : City is a mandatory field.';
            }
            String state = requestWrp.containsKey('StateCode') != null ? (String) requestWrp.get('StateCode') : '';
            if(state == null || state == ''){
                return 'Error : State is a mandatory field.';
            }
            String country = requestWrp.containsKey('CountryCode') != null ? (String) requestWrp.get('CountryCode') : '';
            if(country == null || country == ''){
                return 'Error : Country is a mandatory field.';
            }
            Lead newLead = new Lead();
            newLead.Company = lastName;
            for(String key : requestWrp.keySet()) {
                if(key != 'x-auth-key') {
                    newLead.put(key, requestWrp.get(key));
                }
                if(key == 'StateCode') {
                    newLead.put('StateCode', UtilityClass.getCode((String)requestWrp.get(key), Address__c.Shipping_Address__StateCode__s));
                }
                if(key == 'CountryCode') {
                    newLead.put('CountryCode', UtilityClass.getCode((String)requestWrp.get(key), Address__c.Shipping_Address__CountryCode__s));
                }
            }
            System.debug('newLead ===> ' + newLead);
            insert newLead;
            return 'Success : Lead created successfully.';
        }catch(Exception e) {
            System.debug('Error while creating lead for Web to lead form ===> ' + e.getMessage() + ' at line number ===> ' + e.getLineNumber() + ' Stack Trace String ===> ' + e.getStackTraceString());
            return 'Error : ' + e.getMessage();
        }
    }
}