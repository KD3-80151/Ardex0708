public with sharing class InitiateReturn_Controller {
    // chenchulakshmi 02-09-2025
    @AuraEnabled(cacheable=true)
    public static List<String> getReturnIssues() {
        String labelValues = System.Label.Return_Issues_Values;
        
        List<String> issuesList = new List<String>();
        if (!String.isBlank(labelValues)) {
            issuesList = labelValues.split(',');
        }
        return issuesList;
    }

    public class SideBarDataWrapper {
        @AuraEnabled public User loggedInUser { get; set; }
        @AuraEnabled public Account loggedInAccount { get; set; }
        @AuraEnabled public Map<String, List<String>> productXimageUrl { get; set; }
         @AuraEnabled public List<Product2> allPdts { get; set; }

        
    }
    @AuraEnabled(cacheable=true)
    public static SideBarDataWrapper getSideBarOnLoadData() {
        SideBarDataWrapper wrap = new SideBarDataWrapper();
        List<Map<String, Object>> sections = new List<Map<String, Object>>();
        List<PricebookEntry> priceBookEntries = new List<PricebookEntry>();
        Map<String, List<Map<String, Object>>> sectionMap = new Map<String, List<Map<String, Object>>>();
        Map<String, String> docIdToProductId = new Map<String, String>();
        Map<String, List<String>> productToImageUrls = new Map<String, List<String>>();
        Map<String, PricebookEntry> productXpricebookentry = new Map<String, PricebookEntry>();
        Set<String> productIds = new Set<String>();
        Set<String> allDocIds = new Set<String>();
        //String baseUrl = ''''+ '/sfc/servlet.shepherd/version/download/';

        try {
          

            List<User> user = [SELECT Id, Username, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            if(!user.isEmpty()){
            wrap.loggedInUser = user[0];
            }
           

            List<Product2> allPdts = [
                SELECT Id, Name, IsActive, ProductCode, Description, Family FROM Product2 WHERE IsActive = true
            ];
            wrap.allPdts = allPdts;

            if (!allPdts.isEmpty()) {
                for (Product2 p : allPdts) productIds.add(p.Id);
            }

            if (!productIds.isEmpty()) {
                List<ContentDocumentLink> cdLinks = [
                    SELECT LinkedEntityId, ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId IN :productIds
                ];
                for (ContentDocumentLink cdl : cdLinks) {
                    docIdToProductId.put(cdl.ContentDocumentId, cdl.LinkedEntityId);
                    allDocIds.add(cdl.ContentDocumentId);
                }
            }

            if (!allDocIds.isEmpty()) {
                List<ContentVersion> latestVersions = [
                    SELECT Id, ContentDocumentId, FileType,VersionDataUrl FROM ContentVersion 
                    WHERE ContentDocumentId IN :allDocIds AND IsLatest = true
                ];
                for (ContentVersion cv : latestVersions) {
                    if (cv.FileType == 'PNG' || cv.FileType == 'JPG' || cv.FileType == 'GIF') {
                        String productId = docIdToProductId.get(cv.ContentDocumentId);
                        if (String.isNotBlank(productId)) {
                            if (!productToImageUrls.containsKey(productId)) productToImageUrls.put(productId, new List<String>());
                            productToImageUrls.get(productId).add(cv.VersionDataUrl);
                        }
                    }
                }
            }
            wrap.productXimageUrl = productToImageUrls;

        System.debug('wrap ---> ' + wrap);
           
        } catch (Exception e) {
            System.debug('Error occurred: ' + e.getMessage() + ' at line: ' + e.getLineNumber());
            return null;
        }
        return wrap;
    }

    public class OrderWrapper {
        @AuraEnabled public List<Order> orders { get; set; }
        @AuraEnabled public Map<String, String> trackStatus { get; set; }
        @AuraEnabled public Map<String, String> cancellationReason { get; set; }
    }
    @AuraEnabled
    public static OrderWrapper getOrdersOnLoad(){
        OrderWrapper wrap = new OrderWrapper();
        try{
            List<Order> orders = [
                SELECT Id, Name, OrderNumber, OpportunityId, ShippingAddress, Status, Type, Order_Status_External__c, Total_Amount__c, BillingAddress, CreatedDate, Order_Placed_Date_Time__c, Order_Shipped_Date_Time__c, Order_Out_For_Delivery_Date_Time__c, Order_Delivered_Date_Time__c, Order_Cancelled_Date_Time__c, 
                (SELECT Id, Quantity, Product2Id, Product2.Name, Product2.Family, ListPrice, TotalPrice, Discount__c, OrderId 
                FROM 
                OrderItems) 
                FROM Order 
                WHERE Status = 'Activated' 
                ORDER BY CreatedDate DESC
            ];
            wrap.orders = orders;
            return wrap;
        }catch(Exception e) {
            System.debug('Error occured while getting the orders. Error message ---> ' + e.getMessage() + 'at Line Number ---> ' + e.getLineNumber());
            return wrap;
        }
    }
}