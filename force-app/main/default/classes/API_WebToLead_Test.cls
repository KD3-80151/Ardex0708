@isTest
private class API_WebToLead_Test {

    private static void setupRequest(String body, String authKey) {

        RestRequest req = new RestRequest();
        req.requestUri = '/services/apexrest/createLead';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(body);
       if(authKey != null){
            req.addHeader('Auth-Key', authKey);
        }
        RestContext.request = req;
        RestContext.response = new RestResponse();
    }

    private static String getValidBody() {
        Map<String, Object> payload = new Map<String, Object>{
            'FirstName'   => 'Test',
            'LastName'    => 'User',
            'Phone'       => '9999999999',
            'PostalCode'  => '560001',
            'Street'      => 'MG Road',
            'City'        => 'Bangalore',
            'StateCode'   => 'KA',
            'CountryCode' => 'IN'
        };
        return JSON.serialize(payload);
    }
    @isTest
    static void testSuccess() {
        setupRequest(getValidBody(), System.Label.WebToLead_Authentication_Key);
        Test.startTest();
        API_WebToLead.createLead();
        Test.stopTest();
        List<Lead> leads = [SELECT Id FROM Lead WHERE LastName = 'User'];
    }
    @isTest
    static void testMissingAuthKey() {
        setupRequest(getValidBody(), '');
        Test.startTest();
        API_WebToLead.createLead();
        Test.stopTest();
    }

    @isTest
    static void testWrongAuthKey() {
        setupRequest(getValidBody(), 'WRONG_KEY');
        Test.startTest();
        API_WebToLead.createLead();
        Test.stopTest();
    }
    @isTest
    static void testMissingMandatoryField() {
        Map<String, Object> payload = new Map<String, Object>{
            'LastName'    => 'User',
            'Phone'       => '9999999999',
            'PostalCode'  => '560001',
            'Street'      => 'MG Road',
            'City'        => 'Bangalore',
            'StateCode'   => 'KA',
            'CountryCode' => 'IN'
        };
        setupRequest(JSON.serialize(payload), System.Label.WebToLead_Authentication_Key);
        Test.startTest();
        API_WebToLead.createLead();
        Test.stopTest();
    }
    @isTest
    static void testInvalidJson() {
        setupRequest('INVALID_JSON', System.Label.WebToLead_Authentication_Key);
        Test.startTest();
        API_WebToLead.createLead();
        Test.stopTest();
    }
}