public with sharing class ProductsOrdersController {
  public  class ProductOrderWarpper{
       @AuraEnabled public List<Product2> prodsList {get; set;}
        @AuraEnabled public List<Order> ordsList {get; set;}
   }
    @AuraEnabled(cacheable=true)
    public static ProductOrderWarpper getProductsOrdersList(String accountId){
        try {
            ProductOrderWarpper wrap=new ProductOrderWarpper();

            List<Product2> productsList=[SELECT Id, Name FROM Product2];
            List<Order> ordersList=[SELECT Id,Name,Total_Amount__c,OrderNumber from Order WHERE AccountId=:accountId];
            
            System.debug('Products ===>'+productsList);
            System.debug('Orders ===>'+ordersList);
            wrap.prodsList=productsList;
            wrap.ordsList=ordersList;

            System.debug('wrap ===>'+wrap);
            
            return wrap;
            
        } catch (Exception e) {
            throw new AuraHandledException('Error occured ===> Line Number===>'+e.getLineNumber()+' '+e.getMessage());
        }
    }
    
}