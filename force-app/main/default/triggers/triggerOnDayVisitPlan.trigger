trigger triggerOnDayVisitPlan on Day_Visit_Plan__c (before insert, before update, after insert, after update) {
    
    if(trigger.isbefore && trigger.isUpdate){
        dayVisitPlanTriggerHandler.beforeUpdate(Trigger.new, Trigger.oldMap);
    }
}