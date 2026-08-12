@isTest
public class OutlookCreateEventControllerTest {
    // Mock for callouts in both accessToken and scheduleOutlookMeeting
    class MockHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            if(req.getEndpoint().contains('/token')) {
                // Mocked token response
                res.setStatusCode(200);
                res.setBody('{"access_token": "mockedAccessToken"}');
            } else if(req.getEndpoint().contains('/events')) {
                // Mocked event scheduling response
                res.setStatusCode(201);
                res.setBody('{"id": "event-id"}');
            } else {
                res.setStatusCode(400);
                res.setBody('{"error": "Bad request"}');
            }
            return res;
        }
    }

    // Utility: insert mock custom metadata in test context
    static void insertTestMetadata() {
        // Use SObject for custom metadata if package is unlocked or use Stub for managed package
        // This may require Metadata API usage in actual test orgs, handled differently per org setup.
       
    }

    @isTest
    static void testGetAllUsers() {
        // Insert running user and another user
        User u = new User(
            Username = 'testuser1@testorg.com',
            LastName = 'User1',
            Email = 'testuser1@testorg.com',
            Alias = 'tuser1',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = UserInfo.getProfileId(),
            LanguageLocaleKey = 'en_US'
        );
        insert u;
        // Insert time zone metadata
        

        Test.startTest();
        OutlookCreateEventController.userAndTimeZones result = OutlookCreateEventController.getAllUsers();
        Test.stopTest();

        System.assertNotEquals(null, result);
        System.assertNotEquals(null, result.users);
        System.assertNotEquals(null, result.timeZones);
        System.assertNotEquals(null, result.currentUser);
    }

    @isTest
    static void testScheduleOutlookMeeting() {
        insertTestMetadata();

        // Mock HTTP callouts for both methods
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        // Construct minimum input for eventRec
        Map<String, Object> eventRec = new Map<String, Object>{
            'userList' => new List<String>{UserInfo.getUserEmail(), 'otheruser@example.com'},
            'Subject' => 'Test Event',
            'StartDateTime' => '2025-10-23T09:00:00',
            'EndDateTime' => '2025-10-23T10:00:00',
            'TimeZone' => 'Asia/Kolkata',
            'Description' => 'Meeting test'
        };

        // Create a Lead to link event (simulate recordId usage)
        Lead l = new Lead(LastName = 'Test', Company = 'Test Company', city ='Mumbai', country ='India', countryCode='IN',postalCode='560016',state='Maharashtra',stateCode='MH',street='123 Main St');
        insert l;

        Test.startTest();
        String resp = OutlookCreateEventController.scheduleOutlookMeeting(eventRec, l.Id);
        Test.stopTest();

        System.assertEquals('Meeting scheduled successfully', resp);

        // Negative path: test with null/empty recordId
        //Test.startTest();
        //String resp2 = OutlookCreateEventController.scheduleOutlookMeeting(eventRec, null);
        //Test.stopTest();
        //System.assertEquals('Meeting scheduled successfully', resp2);
    }

    @isTest
    static void testAccessToken() {
        insertTestMetadata();
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        Test.startTest();
        String token = OutlookCreateEventController.accessToken();
        Test.stopTest();
        System.assertEquals('mockedAccessToken', token, 'Access token should be mocked');
    }

    // Optional: Add negative test for failed callouts
}