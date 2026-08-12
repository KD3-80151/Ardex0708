trigger OrderTrigger on Order (before insert, after insert,after update) {
    if(Trigger.isBefore && Trigger.isInsert){
        OrderTriggerHandler.oneDraftOrderValidation(Trigger.new);
    }
    if(Trigger.isAfter && Trigger.isUpdate){
        List<Order> submittedOrders = new List<Order>();
        for(Order newOrd : Trigger.new){
            Order oldOrd = Trigger.oldMap.get(newOrd.Id);
            // Status changed to Submitted
            if(newOrd.Order_Status_External__c == 'Submitted' &&
               oldOrd.Order_Status_External__c != 'Submitted' &&
               String.isBlank(newOrd.SAP_Order_Id__c)){

                submittedOrders.add(newOrd);
            }
        }

        if(!submittedOrders.isEmpty()){
            OrderTriggerHandler.handleAfterInsert(submittedOrders);
        }
    }
    if(Trigger.isAfter && Trigger.isInsert){
        OrderTriggerHandler.sendEmailToLogisticUser(Trigger.newMap);
        OrderPlatformHandler.publishPlatformEvent(Trigger.newMap);
    }
}