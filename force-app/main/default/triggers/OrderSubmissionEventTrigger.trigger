trigger OrderSubmissionEventTrigger on Order_Submission_Event__e (after insert) {

    for(Order_Submission_Event__e evt : Trigger.New){
        System.debug('Received Order Id : ' + evt.Order_Id__c);
        // Callout / SAP Integration Logic
    }
}