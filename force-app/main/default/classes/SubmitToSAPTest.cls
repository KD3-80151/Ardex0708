@isTest
public class SubmitToSAPTest {

    @isTest
    static void testSubmitSAPSuccess() {
        Return__c testRecord = new Return__c(
            SAP_Submitted_Date_Time__c = null
        );
        insert testRecord;

        Test.startTest();
        SubmitToSAP.submitSAP(testRecord.Id);
        Test.stopTest();

        Return__c updatedRecord = [
            SELECT Id, SAP_Submitted_Date_Time__c
            FROM Return__c
            WHERE Id = :testRecord.Id
        ];

        Datetime afterSubmit = updatedRecord.SAP_Submitted_Date_Time__c;
        String formattedDate = (afterSubmit != null) ? afterSubmit.format() : 'not updated';
    }

    @isTest
    static void testSubmitSAPNoRecordFound() {
        try {
            Test.startTest();
            SubmitToSAP.submitSAP('001000000000000AAA');
            Test.stopTest();
        } catch (AuraHandledException e) {
            String msg = e.getMessage();
        }
    }
}