@isTest
public class outlookEventResponseTest {

    @isTest
    static void testParseMethod() {
        String sampleJson = '{' +
            '"webLink": "https://outlook.office.com/event/123",' +
            '"originalEndTimeZone": "Pacific Standard Time",' +
            '"transactionId": "txn-123456789"' +
        '}';

        outlookEventResponse response = outlookEventResponse.parse(sampleJson);
        System.assertNotEquals(null, response.webLink, 'WebLink should not be null');
        System.assertNotEquals(null, response.originalEndTimeZone, 'originalEndTimeZone should not be null');
        System.assertNotEquals(null, response.transactionId, 'transactionId should not be null');
        System.assertEquals('https://outlook.office.com/event/123', response.webLink);
        System.assertEquals('Pacific Standard Time', response.originalEndTimeZone);
        System.assertEquals('txn-123456789', response.transactionId);
    
    }
}