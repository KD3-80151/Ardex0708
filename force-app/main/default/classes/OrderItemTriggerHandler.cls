public class OrderItemTriggerHandler {
    public static void generateOrderItemNumber(List<OrderItem> newOrdItems){
        if(!newOrdItems.isEmpty()){
            Set<Id> orderIdSet = new Set<Id>();
            Map<Id,Integer> orderIdByItemNum = new Map<Id,Integer>();
            for(OrderItem item : newOrdItems){
                if(item.OrderId!=null){
                    orderIdSet.add(item.OrderId);
                }
            }
            if(!orderIdSet.isEmpty()){
                for(Order order : [SELECT Id , (SELECT Id FROM OrderItems) FROM Order WHERE Id IN :orderIdSet]){
                    if((!order.OrderItems.isEmpty()) && order.OrderItems.size()>0){
                       System.debug('order line items size-----> '+order.Id +' ---> '+order.OrderItems.size());
                       orderIdByItemNum.put(order.Id,order.OrderItems.size());
                    }
                }
            }
            for(OrderItem item : newOrdItems){
                if(item.OrderId!=null){
                    Integer num = orderIdByItemNum.get(item.OrderId);
                    if(num==null || num<=0){
                        num=0;
                    }
                    num++;
                    item.Item_Number__c = '0000'+String.valueOf(num*10);
                    // item.Item_Number__c = String.valueOf(num * 10).leftPad(6, '0');if we need 6 digits then we can uncomment it.
                    orderIdByItemNum.put(item.OrderId,num);
                }
            }
        }
    }
    public static void generateOrderItemNumberOnDel(Map<Id,OrderItem> orderItems){
        if(orderItems !=null && !orderItems.isEmpty()){
            Set<Id> orderIdSet = new Set<Id>();
            for(OrderItem itm : orderItems.values()){
                if(itm.OrderId!=null){
                    orderIdSet.add(itm.OrderId);
                }
            }
            List<OrderItem> itemsList = [SELECT Id,OrderId,Item_Number__c FROM OrderItem WHERE Id NOT IN :orderItems.keySet() AND OrderId IN : orderIdSet];
            map<Id,Integer> orderIdByItmNum = new Map<Id,Integer>();
            if(!itemsList.isEmpty()){
                for(OrderItem item : itemsList){
                    Integer num  = orderIdByItmNum.get(item.OrderId) !=null ? orderIdByItmNum.get(item.OrderId) : 0 ;
                    orderIdByItmNum.put(item.OrderId , num +1);
                    item.Item_Number__c = '0000'+String.valueOf((num+1)*10);
                }
                System.debug('ItemsList----------->'+itemsList);
                //update itemsList;
                SObjectAccessDecision securityDecision = Security.stripInaccessible(AccessType.UPDATABLE, itemsList);
				Database.update(securityDecision.getRecords());
            }
        }
    }
}