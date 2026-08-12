public class OrderPlatformHandler {
    public static void publishPlatformEvent(Map<Id,Order> newOrders){
        if(!newOrders.isEmpty()){
            List<Order_Submission_Event__e> eventsList = new List<Order_Submission_Event__e>();
            List<Order> orderList = [SELECT Id,AccountId,OpportunityId,EffectiveDate,Status,Opportunity.Distributor_Channel__c,Pricebook2Id,Pricebook2.Name,Total_Quantity__c,COND_TYPE__c,COND_VALUE__c,PARTN_NUMB__c,TARGET_QTY__c,(SELECT Id,Item_Number__c,Product2Id ,Product2.StockKeepingUnit FROM OrderItems ORDER BY CreatedDate desc) FROM Order WHERE ID IN :newOrders.keySet() ];
            for(Order order : orderList){
                 if(order.AccountId==null){
                    System.debug('order '+order.Id +' does not have account,Account is required to trigger platform event');
                }
                else if(order.Status==null){
                   System.debug('order '+order.Id +' does not have Status,Status is required to trigger platform event'); 
                }
                else if(order.EffectiveDate==null){
                   System.debug('order '+order.Id +' does not have EffectiveDate,EffectiveDate is required to trigger platform event');   
                }else{
                   Order_Submission_Event__e e = new Order_Submission_Event__e();
                   e.DISTR_CHAN__c = order.OpportunityId!=null ? order.Opportunity.Distributor_Channel__c : ''; //need picklist vals
                   e.COND_TYPE__c = order.COND_TYPE__c !=null ? order.COND_TYPE__c : '';//dummy text field on order
                   e.COND_VALUE__c = order.COND_VALUE__c !=null ? order.COND_VALUE__c : '';//dummy text field on order
                   e.DIVISION__c = order.Pricebook2Id!=null ? order.Pricebook2.Name : '';
                   e.DOC_TYPE__c = 'ZOR';//FIXED value
                   e.ITM_NUMBER__c = !order.OrderItems.isEmpty() ? order.OrderItems[0].Item_Number__c : '';
                   e.MATERIAL__c = !order.OrderItems.isEmpty() ? (order.OrderItems[0].Product2Id !=null ? order.OrderItems[0].Product2.StockKeepingUnit :'' ) : '';
                   e.Order_Id__c = Order.Id;
                   e.PARTN_NUMB__c =  order.PARTN_NUMB__c !=null ? order.PARTN_NUMB__c : '';//dummy text field on order
                   e.PARTN_ROLE__c = 'AG';//FIXED value
                   e.REQ_QTY__c = order.Total_Quantity__c!=null ? String.valueOf(order.Total_Quantity__c) :'';
                   e.SALES_ORG__c = 'AE11';//FIXED value
                   e.TARGET_QTY__c = order.TARGET_QTY__c !=null ? order.TARGET_QTY__c : '';//dummy text field on order
                   e.Prefix__c = 'rfc';//FIXED value
                   e.Xmlns_Rfc__c = 'urn:sap-com:document:sap:rfc:functions';//FIXED value
                    
                   eventsList.add(e); 
                }              
            }
            if(!eventsList.isEmpty()){
                 List<Database.SaveResult> results = EventBus.publish(eventsList);
                System.debug('published Order_Submission_Event__e events count ---->'+eventsList.size());
                for (Database.SaveResult sr : results) {
        			if (!sr.isSuccess()) {
           				for (Database.Error err : sr.getErrors()) {
                			System.debug('Error publishing event: ' + err.getStatusCode() + ' - ' + err.getMessage());
           				}
       				}
    			}
            }
        }
    }
}