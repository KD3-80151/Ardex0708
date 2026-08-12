@isTest
public class OutlookeventCreatingWrapperTest {
    @isTest
    static void testParseMethod() {
        // Provide a representative sample JSON payload matching the wrapper structure
        String sampleJson = 
        '{' +
            '"start": {"timeZone": "Pacific Standard Time", "dateTimes": "2023-05-23T09:00:00"},' +
            '"ends": {"timeZone": "Pacific Standard Time", "dateTimes": "2023-05-23T10:00:00"},' +
            '"location": {"displayName": "Conference Room A"},' +
            '"body": {"content": "Meeting agenda text", "contentType": "HTML"},' +
            '"attendees": [' +
                '{ "emailAddress": {"address": "john@example.com", "name": "John Doe"}, "type": "required" },' +
                '{ "emailAddress": {"address": "jane@example.com", "name": "Jane Smith"}, "type": "optional" }' +
            '],' +
            '"transactionId": "txn-987654",'+
            '"subject": "Project Discussion Meeting",'+
            '"allowNewTimeProposals": true,' +
            '"isOnlineMeeting": true,' +
            '"onlineMeetingProvider": "Teams"' +
        '}';

        OutlookeventCreatingWrapper wrapperObj = OutlookeventCreatingWrapper.parse(sampleJson);

        // Assert top-level fields
        System.assertEquals('txn-987654', wrapperObj.transactionId);
        System.assertEquals('Project Discussion Meeting', wrapperObj.subject);
        System.assertEquals(true, wrapperObj.allowNewTimeProposals);
        System.assertEquals(true, wrapperObj.isOnlineMeeting);
        System.assertEquals('Teams', wrapperObj.onlineMeetingProvider);

        // Assert nested object fields
        System.assertEquals('Pacific Standard Time', wrapperObj.start.timeZone);
        System.assertEquals('2023-05-23T09:00:00', wrapperObj.start.dateTimes);
        System.assertEquals('Pacific Standard Time', wrapperObj.ends.timeZone);
        System.assertEquals('2023-05-23T10:00:00', wrapperObj.ends.dateTimes);
        System.assertEquals('Conference Room A', wrapperObj.location.displayName);

        // Assert body
        System.assertEquals('Meeting agenda text', wrapperObj.body.content);
        System.assertEquals('HTML', wrapperObj.body.contentType);

        // Assert attendees list
        System.assertEquals(2, wrapperObj.attendees.size());
        System.assertEquals('john@example.com', wrapperObj.attendees[0].emailAddress.address);
        System.assertEquals('John Doe', wrapperObj.attendees[0].emailAddress.name);
        System.assertEquals('required', wrapperObj.attendees[0].type);
        System.assertEquals('jane@example.com', wrapperObj.attendees[1].emailAddress.address);
        System.assertEquals('Jane Smith', wrapperObj.attendees[1].emailAddress.name);
        System.assertEquals('optional', wrapperObj.attendees[1].type);
    }

    @isTest
    static void testParseWithInvalidJson() {
        String invalidJson = '{"subject": "Test Meeting"'; // Missing closing brace
        Boolean exceptionThrown = false;

        try {
            OutlookeventCreatingWrapper result = OutlookeventCreatingWrapper.parse(invalidJson);
            System.assert(false, 'Parse should throw an exception with invalid JSON');
        } catch (Exception e) {
            exceptionThrown = true;
            System.assertNotEquals(null, e, 'An exception should be thrown on invalid JSON');
        }
        System.assertEquals(true, exceptionThrown, 'Exception should be thrown when JSON is malformed');
    }
}