@isTest
public class VisitControllerTest {
	
    @istest
    static void testVisitsSuccess(){
        Visit__c testVisit = new Visit__c(
            Visit_Date_Time__c = DateTime.now(),
            Visit_Status__c = 'Requested',
            Visit_Description__c = 'Test Description',
            Visit_Type__c = 'Sampling',
            Night_Stay__c = false
        );
        insert testVisit;
        
        Test.startTest();
        List<Visit__c> result = VisitController.getVisits();
        Test.stopTest();
    }
}