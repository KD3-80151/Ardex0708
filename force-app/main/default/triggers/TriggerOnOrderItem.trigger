trigger TriggerOnOrderItem on OrderItem (before insert,After delete) {
    if(Trigger.isInsert && Trigger.isBefore){
        OrderItemTriggerHandler.generateOrderItemNumber(Trigger.new);
    }
    if(Trigger.isDelete && Trigger.isAfter){
        OrderItemTriggerHandler.generateOrderItemNumberOnDel(Trigger.oldMap);
    }
}