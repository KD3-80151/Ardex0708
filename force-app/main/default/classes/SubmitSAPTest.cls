@isTest
public class SubmitSAPTest {
    
	@isTest
    static void testSubmitSAP() {
        Return__c testRecord = new Return__c(
            SAP_Submitted_Date_Time__c = null
        );
        insert testRecord;

        Test.startTest();
        SubmitSAP.SubmitSAp(testRecord.Id);
        Test.stopTest();

        Return__c updatedRecord = [
            SELECT Id, SAP_Submitted_Date_Time__c
            FROM Return__c
            WHERE Id = :testRecord.Id
        ];

        Datetime afterSubmit = updatedRecord.SAP_Submitted_Date_Time__c;
        String formattedDate = (afterSubmit != null) ? afterSubmit.format() : 'not updated';
    }
}