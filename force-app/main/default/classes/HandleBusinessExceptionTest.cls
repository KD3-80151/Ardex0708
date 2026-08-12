@isTest
public class HandleBusinessExceptionTest {

    @isTest
    static void testCaptureError() {
       
        try {
        
            Integer x = 1 / 0;
        } catch (Exception ex) {
            Test.startTest();
            HandleBusinessException.captureError('TestClass', 'testCaptureError', ex);
            Test.stopTest();
        }

    }

    @isTest
    static void testCaptureCalloutError() {
        String requestBody = '{"input":"data"}';
        String responseBody = '{"error":"Invalid request"}';
        Integer statusCode = 400;

        Test.startTest();
        HandleBusinessException.captureCalloutError('TestCalloutClass', 'calloutMethod', requestBody, statusCode, responseBody);
        Test.stopTest();


    }
}