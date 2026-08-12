trigger MonthlyBeatPlanTrigger on Monthly_Beat_Plan__c (after insert) {
    if(Trigger.isAfter && Trigger.isInsert){
        MonthlyBeatPlanTrH.createWBPRecords(Trigger.new);
    }

}