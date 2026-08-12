public without sharing class DmsPortal_Controller {

    // ---------------------------------------SIDEBAR METHODS---------------------------------------------

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 10/05/2025
    * @last modified by    : 
    * @last modified on    : 14/07/2025
    */
    public class SideBarDataWrapper {
        @AuraEnabled public List<Map<String, Object>> sidebarSections { get; set; }
        @AuraEnabled public User loggedInUser { get; set; }
        @AuraEnabled public Account loggedInAccount { get; set; }
        @AuraEnabled public Contact loggedInContact { get; set; }
        @AuraEnabled public List<CurrencyType> currencyConversionList { get; set; }
        @AuraEnabled public List<Product2> allPdts { get; set; }
        @AuraEnabled public Map<String, List<String>> productXimageUrl { get; set; }
        @AuraEnabled public List<Order> orders { get; set; }
        @AuraEnabled public Map<String, PricebookEntry> productXpricebookentry { get; set; }
        @AuraEnabled public List<Invoice__c> invoicesList { get; set; }
    }

    @AuraEnabled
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
        String baseUrl = URL.getOrgDomainUrl().toExternalForm().replace('salesforce','site') + '/sfc/servlet.shepherd/version/download/';

        try {
            List<CurrencyType> currencyConversionList = [SELECT Id, IsoCode, ConversionRate, IsActive FROM CurrencyType WHERE IsActive = true];
            wrap.currencyConversionList = currencyConversionList;

            List<Side_Bar_Item__mdt> records = [
                SELECT Id, SL_No__c, Section__c, MasterLabel, Value__c, Icon__c, Logout__c, Component__c, Inactive_Icon__c
                FROM Side_Bar_Item__mdt WHERE Active__c =true ORDER BY SL_No__c
            ];

            if (!records.isEmpty()) {
                for (Side_Bar_Item__mdt item : records) {
                    String sectionName = String.isNotBlank(item.Section__c) ? item.Section__c : ' ';
                    if (!sectionMap.containsKey(sectionName)) sectionMap.put(sectionName, new List<Map<String, Object>>());
                    sectionMap.get(sectionName).add(new Map<String, Object>{
                        'label' => item.MasterLabel,
                        'value' => item.Value__c,
                        'activeIcon' => item.Icon__c,
                        'logout' => item.Logout__c,
                        'component' => item.Component__c,
                        'key' => item.Id,
                        'inactiveIcon' => item.Inactive_Icon__c
                    });
                }
                if(!sectionMap.isEmpty()) {
                    for (String section : sectionMap.keySet()) {
                        sections.add(new Map<String, Object>{
                            'title' => section,
                            'items' => sectionMap.get(section),
                            'key' => String.valueOf(Math.abs(Crypto.getRandomInteger()))
                        });
                    }
                }
            }
            wrap.sidebarSections = sections;

            List<User> user = [SELECT Id, ContactId, Username, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            if (!user.isEmpty()) wrap.loggedInUser = user[0];

            if (user[0].ContactId != null) {
                List<Contact> con = [SELECT Id, FirstName, LastName, Email, AccountId, Profile_Pic__c, Profile_Pic_Attachment_Id__c FROM Contact WHERE Id = :user[0].ContactId LIMIT 1];
                if (!con.isEmpty()) wrap.loggedInContact = con[0];

                if (con[0].AccountId != null) {
                    List<Account> acc = [
                        SELECT Id, Name, CurrencyIsoCode, Division_Code__c, BillingAddress, ShippingAddress, Credit_Limit__c, Available_Limit__c 
                        FROM Account WHERE Id = :con[0].AccountId LIMIT 1
                    ];
                    if (!acc.isEmpty()) wrap.loggedInAccount = acc[0];
                }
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
                    SELECT Id, ContentDocumentId, FileType FROM ContentVersion 
                    WHERE ContentDocumentId IN :allDocIds AND IsLatest = true
                ];
                for (ContentVersion cv : latestVersions) {
                    if (cv.FileType == 'PNG' || cv.FileType == 'JPG' || cv.FileType == 'GIF') {
                        String productId = docIdToProductId.get(cv.ContentDocumentId);
                        if (String.isNotBlank(productId)) {
                            if (!productToImageUrls.containsKey(productId)) productToImageUrls.put(productId, new List<String>());
                            productToImageUrls.get(productId).add(baseUrl + cv.Id);
                        }
                    }
                }
            }
            wrap.productXimageUrl = productToImageUrls;

            if (wrap.loggedInAccount != null && wrap.loggedInAccount.Id != null) {
                wrap.orders = [
                    SELECT Id, Name, OrderNumber, ShippingAddress, Status, Type, Order_Status_External__c, Total_Amount__c,
                        BillingAddress, CreatedDate, Order_Placed_Date_Time__c, Order_Shipped_Date_Time__c,
                        Order_Out_For_Delivery_Date_Time__c, Order_Delivered_Date_Time__c, Order_Cancelled_Date_Time__c,
                        (SELECT Id, Quantity, Product2Id, Product2.Name, Product2.Family, ListPrice, TotalPrice, Discount__c, OrderId FROM OrderItems)
                    FROM Order WHERE AccountId = :wrap.loggedInAccount.Id
                ];
            }

            String divisionCode = '';
            if (wrap.loggedInAccount != null && String.isNotBlank(wrap.loggedInAccount.Division_Code__c)) {
                List<String> divisionCodes = wrap.loggedInAccount.Division_Code__c.split(';');
                divisionCode = divisionCodes[0];
            }

            if (!productIds.isEmpty()) {
                if (String.isNotBlank(divisionCode)) {
                    List<Pricebook2> pbList = [SELECT Id FROM Pricebook2 WHERE Name = :divisionCode AND IsActive = true LIMIT 1];
                    if (!pbList.isEmpty()) {
                        priceBookEntries = [
                            SELECT Id, UnitPrice, Product2Id FROM PricebookEntry 
                            WHERE Pricebook2Id = :pbList[0].Id AND Product2Id IN :productIds AND IsActive = true 
                            AND CurrencyIsoCode = :wrap.loggedInUser.DefaultCurrencyIsoCode
                        ];
                    }
                } else {
                    priceBookEntries = [
                        SELECT Id, UnitPrice, Product2Id 
                        FROM PricebookEntry 
                        WHERE Pricebook2.IsStandard = true 
                        AND Product2Id IN :productIds 
                        AND IsActive = true 
                        AND CurrencyIsoCode = :wrap.loggedInUser.DefaultCurrencyIsoCode
                    ];
                }

                for (PricebookEntry pbe : priceBookEntries) {
                    if (pbe.Product2Id != null && !productXpricebookentry.containsKey(pbe.Product2Id)) {
                        productXpricebookentry.put(pbe.Product2Id, pbe);
                    }
                }
            }
            wrap.productXpricebookentry = productXpricebookentry;

            List<Invoice__c> invoicesList=new List<Invoice__c>();
            invoicesList= [SELECT Id,Name,Inv_Date__c,Amount__c,Payment_method__c,Status__c FROM Invoice__c WHERE Order__r.AccountId =: wrap.loggedInAccount.Id];
            wrap.invoicesList = invoicesList;

        } catch (Exception e) {
            System.debug('Error occurred: ' + e.getMessage() + ' at line: ' + e.getLineNumber());
            return null;
        }
        return wrap;
    }

    // -----------------------------------------DASHBOARD-------------------------------------------------

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 5/08/2025
    * @last modified by    : 
    * @last modified on    : 
    */ 
    public class MyWrapper implements Comparable {
        @AuraEnabled public String key;
        @AuraEnabled public Decimal value;

        public MyWrapper(String k, Decimal v) {
            this.key = k;
            this.value = v;
        }

        public Integer compareTo(Object other) {
            MyWrapper otherWrapper = (MyWrapper)other;
            // Sort in ascending order of value
            if (this.value > otherWrapper.value) {
                return -1;
            } else if (this.value < otherWrapper.value) {
                return 1;
            } else {
                return 0;
            }
        }
    }

    @AuraEnabled
    public static List<MyWrapper> topPdts() {
        Set<String> productIdSet = new Set<String>();
        Map<String, Decimal> pdtQuantityMap = new Map<String,Decimal>();
        try{
            List<OrderItem> ois = [SELECT Id, Quantity, Product2Id, Product2.Name FROM OrderItem];
            for(OrderItem oi : ois) {
                String name = oi.Product2.Name;
                Decimal current = pdtQuantityMap.containsKey(name) ? pdtQuantityMap.get(name) : 0;
                pdtQuantityMap.put(name, current + oi.Quantity);
            }
            List<MyWrapper> sortedData = new List<MyWrapper>();
            for (String k : pdtQuantityMap.keySet()) {
                sortedData.add(new MyWrapper(k, pdtQuantityMap.get(k)));
            }
            sortedData.sort();
            // System.debug('Sorted by Values:');
            for (MyWrapper mw : sortedData) {
                System.debug('Key: ' + mw.key + ', Value: ' + mw.value);
            }
            return sortedData;
        } catch(Exception e) {
            System.debug('Error while querying top selling products ---> ' + e.getMessage() + ' at Line ---> ' + e.getLineNumber());
            return null;
        }
    }

    // -------------------------------------------ORDERS--------------------------------------------------
    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 30/06/2025
    * @last modified by    : 
    * @last modified on    : 14/07/2025
    */
    public class OrderWrapper {
        @AuraEnabled public List<Order> orders { get; set; }
        @AuraEnabled public Map<String, String> trackStatus { get; set; }
        @AuraEnabled public Map<String, String> cancellationReason { get; set; }
        @AuraEnabled public List<PriceBook2> priceBooks { get; set; }
        @AuraEnabled public List<Quote> estimateList { get; set; }
        @AuraEnabled public Order draftOrder {get;set;}       
    }
    @AuraEnabled
    public static OrderWrapper getOrdersOnLoad(Account acc){
        System.debug('acc ---> ' + acc);
        OrderWrapper wrap = new OrderWrapper();
        Set<Id> quoteIds = new Set<Id>();
        try{
            List<Order> orders = [
                SELECT Id, Name, OrderNumber, OpportunityId, ShippingAddress,ShippingCity,ShippingStreet,ShippingPostalCode,ShippingState,ShippingCountry, Status, Type, Order_Status_External__c, Total_Amount__c, CGST_Amount__c, SGST_Amount__c, IGST_Amount__c, TotalAmount, Sales_Indent_Total_Discount__c, Pricebook2Id,Pricebook2.Name,Project__c,Quote.QuoteNumber,Quote.Total_Remaining_Quantity__c,
                BillingAddress, CreatedDate, Order_Placed_Date_Time__c, Order_Shipped_Date_Time__c, Order_Out_For_Delivery_Date_Time__c, Order_Delivered_Date_Time__c, Order_Cancelled_Date_Time__c, QuoteId, Quote.ExpirationDate, Submitted_Date_Time__c, 
                (SELECT Id, Quantity, Product2Id, Product2.Name, Product2.Family, ListPrice, TotalPrice, Discount__c, OrderId, Total_Price__c, Scheme__c, CGST__c, CGST_Amount__c, SGST__c, SGST_Amount__c, IGST__c, IGST_Amount__c 
                FROM OrderItems) 
                FROM Order WHERE Status = 'Activated' AND AccountId = :acc.Id ORDER BY CreatedDate DESC];
            if(!orders.isEmpty()){
                for(Order o : orders) {
                    if(o.QuoteId != null) {
                        quoteIds.add(o.QuoteId);
                    }
                }
            }
            List<Order> draftOrd = [SELECT Id, Name, OrderNumber, OpportunityId, ShippingAddress,ShippingCity,ShippingStreet,ShippingPostalCode,ShippingState,ShippingCountry, Status, Type, Order_Status_External__c, Total_Amount__c, CGST_Amount__c, SGST_Amount__c, IGST_Amount__c, TotalAmount, Sales_Indent_Total_Discount__c, Pricebook2Id,Pricebook2.Name,Project__c,Quote.QuoteNumber,Quote.Total_Remaining_Quantity__c,
                                           BillingAddress, CreatedDate, Order_Placed_Date_Time__c, Order_Shipped_Date_Time__c, Order_Out_For_Delivery_Date_Time__c, Order_Delivered_Date_Time__c, Order_Cancelled_Date_Time__c, QuoteId, Quote.ExpirationDate, Submitted_Date_Time__c,
                                           (SELECT Id, Quantity, Product2Id, Product2.Name, Product2.Family, ListPrice, TotalPrice, Discount__c, OrderId, Total_Price__c, Scheme__c, CGST__c, CGST_Amount__c, SGST__c, SGST_Amount__c, IGST__c, IGST_Amount__c 
                                           FROM OrderItems)
                                           FROM Order WHERE Status = 'Draft' AND AccountId = :acc.Id 
                                           ORDER BY CreatedDate DESC LIMIT 1];
            List<Quote> estimateList = [SELECT Id,QuoteNumber,Total_Remaining_Quantity__c ,ExpirationDate,(SELECT Id, Quantity,Quote.QuoteNumber, UnitPrice, TotalPrice,Consumed_Quantity__c,Product2.Name,Product2Id,Product2.ProductCode,Remaining_Quantity__c FROM QuoteLineItems) FROM Quote WHERE Id IN :quoteIds];
            List<PriceBook2> priceBooks = [SELECT Id, Name FROM PriceBook2 WHERE IsActive = true ORDER BY Name ASC];
            wrap.priceBooks = priceBooks.isEmpty() ? new List<PriceBook2>() : priceBooks;
            wrap.estimateList = estimateList.isEmpty() ? new List<Quote>() : estimateList;
            wrap.orders = orders;
            wrap.trackStatus = getPicklistValue('Order', 'Order_Status_External__c');
            wrap.cancellationReason = getPicklistValue('Order', 'Cancellation_Reason__c');
            wrap.draftOrder = !draftOrd.isEmpty()?draftOrd[0]:null;
            return wrap;
        }catch(Exception e) {
            System.debug('Error occured while getting the orders. Error message ---> ' + e.getMessage() + 'at Line Number ---> ' + e.getLineNumber());
            return wrap;
        }
    }

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 30/06/2025
    * @last modified by    : 
    * @last modified on    :  
    */
    @AuraEnabled
    public static String cancelOrder(String orderId, String cancellationReason) {
        System.debug('orderId ---> ' + orderId);
        try{
            Order o = new Order(
                Id = orderId,
                Order_Status_External__c = 'Order Cancelled',
                Cancellation_Reason__c = cancellationReason
            );
            update o;
            return 'Success';
        }catch(Exception e){
            System.debug('Error while cancelling order ---> ' + e.getMessage() + ' at Line Number ---> ' + e.getLineNumber());
            return 'Error';
        }
    }

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 30/06/2025
    * @last modified by    : 
    * @last modified on    :  
    */
    @AuraEnabled
    public static String editOrder(Order order, List<OrderItem> orderItem) {
        System.debug('order ---> ' + order);
        System.debug('orderItem ---> ' + orderItem);
        try{
            Map<String, Decimal> pdtIdXquantity = new Map<String, Decimal>();
            Set<Id> oliIdSet = new Set<Id>();
            for(OrderItem oi : orderItem) {
                if(!pdtIdXquantity.containsKey(oi.Product2Id)){
                    pdtIdXquantity.put(oi.Product2Id, oi.Quantity);
                }
                oliIdSet.add(oi.Id);
            }
            List<Opportunity> oppList = [SELECT Id, Name, (SELECT Id, Product2Id, Quantity FROM OpportunityLineItems) FROM Opportunity WHERE Id = :order.OpportunityId LIMIT 1];
            List<OpportunityLineItem> oliToUpdate = new List<OpportunityLineItem>();
            if(!oppList.isEmpty()){
                for(OpportunityLineItem oli : oppList[0].OpportunityLineItems) {
                    if(pdtIdXquantity.containsKey(oli.Product2Id)) {
                        oli.Quantity = pdtIdXquantity.get(oli.Product2Id);
                        oliToUpdate.add(oli);
                    }
                }
            }
            if(!oliToUpdate.isEmpty()){
                update oliToUpdate;
            }
            if(!orderItem.isEmpty()){
                update orderItem;
            }
            if(order.Status !='Draft'){
                Order o =new Order(Id=order.Id,Status='Draft');
                update o;
                order = o;
                System.debug('draft order'+o);
            }
            if(order.Status =='Draft' && !oliIdSet.isEmpty()){
                delete [SELECT Id FROM OrderItem WHERE Id NOT IN :oliIdSet AND OrderId = :order.Id];
                Order o1 =new Order(Id=order.Id,Status='Activated');
                update o1;
                System.debug('Activated Order'+o1);
            }
            return 'Success';
        }catch(Exception e){
            System.debug('Error while cancelling order ---> ' + e.getMessage() + ' at Line Number ---> ' + e.getLineNumber());
            return 'Error';
        }
    }

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 24/06/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    public class OrderWrap {
        @AuraEnabled public String Id { get; set; }
        @AuraEnabled public String issue { get; set; }
        @AuraEnabled public List<OrderItemWrapper> OrderItems { get; set; }
    }
    public class OrderItemWrapper {
        @AuraEnabled public String Id { get; set; }
        @AuraEnabled public Integer returnQty { get; set; }
    }
    @AuraEnabled
    public static String createReturn(OrderWrap order) {
        // OrderWrap order = (OrderWrap)JSON.deserialize(orderJSON, OrderWrap.class);
        System.debug('order ---> ' + order);
        try {
            Return__c ret = new Return__c(
                Order__c = order.Id,
                Return_Status__c = 'Return Placed',
                Return_Issue__c = order.issue
            );
            insert ret;
            List<Return_Line_Item__c> rliToInsert = new List<Return_Line_Item__c>();
            for(OrderItemWrapper oi : order.OrderItems) {
                Return_Line_Item__c rli = new Return_Line_Item__c(
                    Return__c = ret.Id,
                    Order_Product__c = oi.Id,
                    Return_Quantity__c = oi.returnQty
                );
                rliToInsert.add(rli);
            }
            if(!rliToInsert.isEmpty()) {
                insert rliToInsert;
            }
            Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
            req.setComments('Submitting return approval.');
            req.setObjectId(ret.Id);
            req.setProcessDefinitionNameOrId('Return_Approval');
            req.setSubmitterId(UserInfo.getUserId());
            req.setNextApproverIds(new Id[] { UserInfo.getUserId() });
            Approval.ProcessResult result = Approval.process(req);
            if (result.isSuccess()) {
                System.debug('Approval Process Submitted Successfully.');
                return 'Success';
            }else {
                System.debug('Approval Process Submission Failed.');
                return 'Error Submitting Approval';
            }
        } catch(Exception e) {
            System.debug('Error occurred while creating the return. Error message ---> ' + e.getMessage() + ' at Line ---> ' + e.getLineNumber());
            return 'Error occurred while creating the return. Error message ---> ' + e.getMessage() + ' at Line ---> ' + e.getLineNumber();
        }
    }

    // ----------------------------------------ALL PRODUCTS----------------------------------------------

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 24/06/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    public class oemInventoryWrapper {
        @AuraEnabled public Map<String,String> prodFamiliesPickValues {get; set;}
        @AuraEnabled public Map<String, PricebookEntry> productXpricebookentry { get; set; }
        @AuraEnabled public List<Product2> allPdts { get; set; }
        @AuraEnabled public Integer numberItemsInCart { get; set; }
        @AuraEnabled public String endUserId { get; set; }
        @AuraEnabled public Map<String, List<String>> productXimageUrl { get; set; }
        @AuraEnabled public List<Project__c> allProjects { get; set; }
        @AuraEnabled public List<Project__c> notAvailableProj { get; set; }
        @AuraEnabled public Boolean hasQuote {get;set;}
        @AuraEnabled public Boolean hasProductFamily {get;set;}
        @AuraEnabled public String productFamily {get;set;}
    }
    @AuraEnabled
    public static oemInventoryWrapper getOEMInventoryData( Integer offset, Integer pageSize, String divisionCode, String currCode, String loggedAccId, String filter ){
        System.debug('offset ===> ' + offset);
        System.debug('limit ===> ' + pageSize);
        System.debug('divisonCode ===> ' + divisionCode);
        System.debug('currCode ===> ' + currCode);
        System.debug('loggedAccId ===> ' + loggedAccId);
        System.debug('filter ===> ' + filter);
        oemInventoryWrapper wrap = new oemInventoryWrapper();
        List<PricebookEntry> priceBookEntries = new List<PricebookEntry>();
        List<Product2> allPdts = new List<Product2>();
        Map<String, String> docIdToProductId = new Map<String, String>();
        Map<String, List<String>> productToImageUrls = new Map<String, List<String>>();
        Map<String, PricebookEntry> productXpricebookentry = new Map<String, PricebookEntry>();
        Set<String> productIds = new Set<String>();
        Set<String> allDocIds = new Set<String>();
        String baseUrl = URL.getOrgDomainUrl().toExternalForm().replace('salesforce','site') + '/sfc/servlet.shepherd/version/download/';
        try {
            wrap.numberItemsInCart = [SELECT Id, OrderId, Order.AccountId, Order.Status FROM OrderItem WHERE Order.AccountId = :loggedAccId AND Order.Status = 'Draft'].size();
            List<Order> draftOrder = [SELECT Id, AccountId, Status, End_User__c,QuoteId,Product_Family__c FROM Order WHERE AccountId = :loggedAccId AND Status = 'Draft'];
            if(!draftOrder.isEmpty()) {
                wrap.endUserId = draftOrder[0].End_User__c;
                wrap.hasQuote = draftOrder[0].QuoteId!=null;
                wrap.hasProductFamily = draftOrder[0].Product_Family__c!=null && String.isNotBlank(draftOrder[0].Product_Family__c);
                wrap.productFamily = draftOrder[0].Product_Family__c;
            }
            wrap.prodFamiliesPickValues = new Map<String,String>();           
            for(Schema.PicklistEntry p:Product2.Family.getDescribe().getPicklistValues()){
                wrap.prodFamiliesPickValues.put(p.getLabel(),p.getValue());
            }
            if(offset != null) {
                if(filter == '-') {
                    allPdts = [
                        SELECT Id, Name, IsActive, ProductCode, Description, Family, CreatedDate,Weight_per_Unit__c 
                        FROM Product2 
                        WHERE IsActive = true 
                        ORDER BY CreatedDate 
                        LIMIT 0 
                        OFFSET :offset
                    ];
                } else {
                    allPdts = [
                        SELECT Id, Name, IsActive, ProductCode, Description, Family, CreatedDate ,Weight_per_Unit__c
                        FROM Product2 
                        WHERE IsActive = true 
                        AND Family = :filter
                        ORDER BY CreatedDate 
                        LIMIT :pageSize 
                        OFFSET :offset
                    ];
                    System.debug('All prods=======>'+allPdts);
                }
                 if(!draftOrder.isEmpty() && draftOrder[0].Product_Family__c!=null){
                    allPdts = [
                            SELECT Id, Name, IsActive, ProductCode, Description, Family, CreatedDate,Weight_per_Unit__c 
                            FROM Product2 
                            WHERE IsActive = true 
                            AND Family = :draftOrder[0].Product_Family__c
                            ORDER BY CreatedDate
                            LIMIT :pageSize 
                            OFFSET :offset
                        ];
                }
            }else {
                if(filter == '-') {
                    allPdts = [
                        SELECT Id, Name, IsActive, ProductCode, Description, Family, CreatedDate,Weight_per_Unit__c 
                        FROM Product2 
                        WHERE IsActive = true 
                        ORDER BY CreatedDate
                        LIMIT 0

                    ];
                } else {
                    allPdts = [
                        SELECT Id, Name, IsActive, ProductCode, Description, Family, CreatedDate,Weight_per_Unit__c 
                        FROM Product2 
                        WHERE IsActive = true 
                        AND Family = :filter
                        ORDER BY CreatedDate
                    ];
                }
                 if(!draftOrder.isEmpty() && draftOrder[0].Product_Family__c!=null){
                    allPdts = [
                            SELECT Id, Name, IsActive, ProductCode, Description, Family, CreatedDate,Weight_per_Unit__c 
                            FROM Product2 
                            WHERE IsActive = true 
                            AND Family = :draftOrder[0].Product_Family__c
                            ORDER BY CreatedDate
                            LIMIT :pageSize 
                        ];
                }
            }
           
            wrap.allPdts = allPdts;
            System.debug('All products============>'+wrap.allPdts);

            if (!allPdts.isEmpty()) {
                for (Product2 p : allPdts) productIds.add(p.Id);
            }

            if (!productIds.isEmpty()) {
                List<ContentDocumentLink> cdLinks = [
                    SELECT LinkedEntityId, ContentDocumentId 
                    FROM ContentDocumentLink 
                    WHERE LinkedEntityId 
                    IN :productIds
                ];
                for (ContentDocumentLink cdl : cdLinks) {
                    docIdToProductId.put(cdl.ContentDocumentId, cdl.LinkedEntityId);
                    allDocIds.add(cdl.ContentDocumentId);
                }
            }

            if (!allDocIds.isEmpty()) {
                List<ContentVersion> latestVersions = [
                    SELECT Id, ContentDocumentId, FileType 
                    FROM ContentVersion 
                    WHERE ContentDocumentId IN :allDocIds 
                    AND IsLatest = true
                ];
                for (ContentVersion cv : latestVersions) {
                    if (cv.FileType == 'PNG' || cv.FileType == 'JPG' || cv.FileType == 'GIF') {
                        String productId = docIdToProductId.get(cv.ContentDocumentId);
                        if (String.isNotBlank(productId)) {
                            if (!productToImageUrls.containsKey(productId)) productToImageUrls.put(productId, new List<String>());
                            productToImageUrls.get(productId).add(baseUrl + cv.Id);
                        }
                    }
                }
            }
            wrap.productXimageUrl = productToImageUrls;
            if (!productIds.isEmpty()) {
                if (String.isNotBlank(divisionCode)) {
                    List<Pricebook2> pbList = [SELECT Id FROM Pricebook2 WHERE Name = :divisionCode AND IsActive = true LIMIT 1];
                    if (!pbList.isEmpty()) {
                        priceBookEntries = [
                            SELECT Id, UnitPrice, Product2Id 
                            FROM PricebookEntry 
                            WHERE Pricebook2Id = :pbList[0].Id 
                            AND Product2Id IN :productIds 
                            AND IsActive = true 
                            AND CurrencyIsoCode = :currCode
                        ];
                    }
                } else {
                    priceBookEntries = [
                        SELECT Id, UnitPrice, Product2Id 
                        FROM PricebookEntry 
                        WHERE Pricebook2.IsStandard = true 
                        AND Product2Id IN :productIds 
                        AND IsActive = true 
                        AND CurrencyIsoCode = :currCode
                    ];
                }

                for (PricebookEntry pbe : priceBookEntries) {
                    if (pbe.Product2Id != null && !productXpricebookentry.containsKey(pbe.Product2Id)) {
                        productXpricebookentry.put(pbe.Product2Id, pbe);
                    }
                }
            }
            wrap.productXpricebookentry = productXpricebookentry;
            wrap.allProjects = getProjectsRelatedToAcc(loggedAccId);
            wrap.notAvailableProj = [SELECT Id, Name FROM Project__c WHERE Name = :'Not Available' LIMIT 1];
            return wrap;
        } catch (Exception e) {
            System.debug('Error occured while getting the OEM Inventory. Error message: ' + e.getMessage() + 'at Line Number: ' + e.getLineNumber());
            return wrap;
        }
    }

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 24/06/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    public class CartWrapper {
        @AuraEnabled public String Id { get; set; }
        @AuraEnabled public Decimal Quantity { get; set; }
        @AuraEnabled public Decimal unitprice {get; set; }
    }

    @AuraEnabled 
    public static Order getDraftOrder(Account acc,User user){
        List<Order> orders = [SELECT Id, Status, Project__c, AccountId, Pricebook2Id, Pricebook2.Name, CurrencyIsoCode, (SELECT Id, Quantity, Product2Id, Product2.Name, Product2.Family, FORMAT(ListPrice), FORMAT(TotalPrice) FROM OrderItems)
                            FROM Order
                            WHERE AccountId = :acc.Id
                            AND CurrencyIsoCode =: user.DefaultCurrencyIsoCode
                            // AND Pricebook2Id =: priceBooks[0].Id
                            AND Status = 'Draft'
                            LIMIT 1];
        return orders.isEmpty() ? null : orders[0];
    }

    @AuraEnabled
    public static String addToCart (Account acc, List<CartWrapper> productList, User user,Object billAddrs, Object shipAddrs,String divisionCode,String estimate, String endUser, String projectId, String draftOrderId,String productFamily) {
        System.debug('acc ---> ' + acc);
        System.debug('productList ---> ' + productList);
        System.debug('user ---> ' + user);
        System.debug('divisionCode ---> ' + divisionCode);
        System.debug('estimate ---> ' + estimate);
        System.debug('projectId ---> ' + projectId);
        System.debug('Product Family----> '+ productFamily);
        if(String.isNotBlank(draftOrderId)){
            delete [select id from order where id=:draftOrderId];
        }

        String shipCountry;
        String shipPostalCode;
        String shipState;
        String shipCity;
        String shipStreet;
        String billCountry;
        String billPostalCode;
        String billState;
        String billCity;
        String billStreet;
        if(shipAddrs!=null){
            System.debug('Ship Address to insert on Order ===> '+shipAddrs);
            Map<String, Object> selectedAddress = (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(shipAddrs));
            Map<String, Object> addrMap = new Map<String, Object>();
            if(selectedAddress.get('id') != null) {
                addrMap = (Map<String, Object>) selectedAddress.get('address');
            } else {
                addrMap = selectedAddress;
            }

            shipStreet     = (String) addrMap.get('street') != null ? (String) addrMap.get('street') : null;
            shipCity       = (String) addrMap.get('city') != null ? (String) addrMap.get('city') : null;
            shipState      = (String) addrMap.get('state') != null ? (String) addrMap.get('state') : null;
            shipPostalCode = (String) addrMap.get('postalCode') != null ? (String) addrMap.get('postalCode') : null;
            shipCountry    = (String) addrMap.get('country') != null ? (String) addrMap.get('country') : null;

            System.debug('acc ---> ' + acc);
            System.debug('productList ---> ' + productList);
        }
        if(billAddrs!=null){
            System.debug('Bill Address to insert on Order ===> '+billAddrs);
            Map<String, Object> selectedAddress = (Map<String, Object>) JSON.deserializeUntyped(JSON.serialize(billAddrs));
            Map<String, Object> addrMap = new Map<String, Object>();
            if(selectedAddress.get('id') != null) {
                addrMap = (Map<String, Object>) selectedAddress.get('address');
            } else {
                addrMap = selectedAddress;
            }
            System.debug('Bill Address to insert on Order ===> '+addrMap);

            billStreet     = (String) addrMap.get('street') != null ? (String) addrMap.get('street') : null;
            billCity       = (String) addrMap.get('city') != null ? (String) addrMap.get('city') : null;
            billState      = (String) addrMap.get('state') != null ? (String) addrMap.get('state') : null;
            billPostalCode = (String) addrMap.get('postalCode') != null ? (String) addrMap.get('postalCode') : null;
            billCountry    = (String) addrMap.get('country') != null ? (String) addrMap.get('country') : null;

            System.debug('acc ---> ' + acc);
            System.debug('productList ---> ' + productList);
        }
        // String divisionCode = '05A';
        List<Pricebook2> priceBooks = new List<PriceBook2>();
        List<PricebookEntry> priceBookEntries = new List<PricebookEntry>();
        List<Order> orders = new List<Order>();
        List<OrderItem> orderItemsToUpdate = new List<OrderItem>();
        Set<String> productIdSet = new Set<String>();
        Map<String, PricebookEntry> pdtIdXpbe = new Map<String, PricebookEntry>();
        Map<String, OrderItem> pdtIdXOrderItem = new Map<String, OrderItem>();
        try{
            List<Quote> estimateList=new List<Quote>();
            System.debug('User Estimate=============>'+estimate);
            if(estimate!=null && estimate!=''){
                estimateList=[SELECT Id,Name,QuoteNumber,ShippingAddress FROM Quote WHERE QuoteNumber =:estimate LIMIT 1];
            }
            System.debug('Estimate ================>'+(estimateList.size()>0?estimateList[0].Id:null));
            if(acc != null && productList != null){
                Map<Id, Product2> pdtIdXpdt = new Map<Id, Product2>([SELECT Id, Weight_per_Unit__c FROM Product2]);
                for(CartWrapper product : productList){
                    productIdSet.add(product.Id);
                }
                // if(acc.Division_Code__c != null){
                //     System.debug('acc.Division_Code__c ---> ' + acc.Division_Code__c);
                //     List<String> divsionCodes = acc.Division_Code__c.split(';');
                //     divisionCode = divsionCodes[0];
                //     priceBooks = [SELECT Id FROM Pricebook2 WHERE Name  =: divisionCode AND IsActive = true LIMIT 1];
                //     if(!priceBooks.isEmpty()){
                //         priceBookEntries = [SELECT Id, UnitPrice, Product2Id FROM PricebookEntry WHERE Pricebook2Id =: priceBooks[0].Id AND Product2Id IN: productIdSet AND IsActive = true AND CurrencyIsoCode =: user.DefaultCurrencyIsoCode];
                //     }else {
                //         priceBookEntries = [SELECT Id, UnitPrice, Product2Id FROM PricebookEntry WHERE Pricebook2.IsStandard = true AND Product2Id IN: productIdSet AND IsActive = true AND CurrencyIsoCode =: user.DefaultCurrencyIsoCode];
                //     }
                // }
                System.debug('acc ===> ' + acc);
                System.debug('user ===> ' + user);
                orders = [SELECT Id, Status, Project__c, AccountId, Pricebook2Id, Pricebook2.Name, CurrencyIsoCode, (SELECT Id, Quantity, Product2Id, Product2.Name, Product2.Family, FORMAT(ListPrice), FORMAT(TotalPrice) FROM OrderItems WHERE Product2Id IN: productIdSet)
                            FROM Order
                            WHERE AccountId = :acc.Id
                            AND CurrencyIsoCode =: user.DefaultCurrencyIsoCode
                            // AND Pricebook2Id =: priceBooks[0].Id
                            AND Status = 'Draft'
                            LIMIT 1];
                System.debug('orders ---> ' + orders);
                if(!orders.isEmpty() && String.isNotBlank(projectId)){
                    Order orderToUpdate = new Order();
                    orderToUpdate.Id=orders[0].Id;
                    orderToUpdate.Project__c = orderToUpdate.Project__c != null ? orderToUpdate.Project__c : projectId;
                    update orderToUpdate;
                }
                if(divisionCode !=null && divisionCode!='-'){
                    priceBooks = [SELECT Id FROM Pricebook2 WHERE Name  =: divisionCode AND IsActive = true LIMIT 1];
                    if(!priceBooks.isEmpty()){
                        priceBookEntries = [SELECT Id, UnitPrice, Product2Id FROM PricebookEntry WHERE Pricebook2Id =: priceBooks[0].Id AND Product2Id IN: productIdSet AND IsActive = true AND CurrencyIsoCode =: user.DefaultCurrencyIsoCode];
                    }else {
                        priceBookEntries = [SELECT Id, UnitPrice, Product2Id FROM PricebookEntry WHERE Pricebook2.IsStandard = true AND Product2Id IN: productIdSet AND IsActive = true AND CurrencyIsoCode =: user.DefaultCurrencyIsoCode];
                    }
                }
                else {
                    if(!orders.isEmpty()){
                        System.debug('productIdSet ---> ' + productIdSet + ' orders[0].Pricebook2Id ---> ' + orders[0].Pricebook2Id + ' user.DefaultCurrencyIsoCode ---> ' + user.DefaultCurrencyIsoCode);
                        priceBookEntries = [SELECT Id, UnitPrice, Product2Id FROM PricebookEntry WHERE Pricebook2Id = :orders[0].Pricebook2Id AND Product2Id IN: productIdSet AND IsActive = true AND CurrencyIsoCode =: user.DefaultCurrencyIsoCode];
                        // priceBooks = [SELECT Id FROM Pricebook2 WHERE Name  =: divisionCode AND IsActive = true LIMIT 1];
                        // priceBookEntries = [SELECT Id, UnitPrice, Product2Id FROM PricebookEntry WHERE Pricebook2Id =: priceBooks[0].Id AND Product2Id IN: productIdSet AND IsActive = true AND CurrencyIsoCode =: user.DefaultCurrencyIsoCode];
                    }
                }
                if(!priceBookEntries.isEmpty()){    
                    for(PricebookEntry pbe : priceBookEntries){
                        if(!pdtIdXpbe.containsKey(pbe.Product2Id)){
                            pdtIdXpbe.put(pbe.Product2Id, pbe);
                        }
                    }
                }
                System.debug('priceBookEntries ---> ' + priceBookEntries);
                System.debug('pdtIdXpbe ---> ' + pdtIdXpbe);
                if(priceBookEntries.isEmpty()){
                    System.debug('No preicebook entry found');
                    return 'No pricebook entry found';
                }
                System.debug('divisionCode ---> ' + divisionCode);
                
            Map<Id,List<Id>> pdtIdXwaIvId = new Map<Id,List<Id>>();
            List<Warehouse_Inventory__c> waIvList=[SELECT Id,Product__c,Warehouse_Master__c FROM Warehouse_Inventory__c WHERE Product__c IN :productIdSet AND Warehouse_Master__r.Address__StateCode__s ='KA'];
            for(Warehouse_Inventory__c wi:waIvList){
                if(!pdtIdXwaIvId.containsKey(wi.Product__c)){
                    pdtIdXwaIvId.put(wi.Product__c, new List<Id>());
                }
                pdtIdXwaIvId.get(wi.Product__c).add(wi.Warehouse_Master__c);
            }
                if(!orders.isEmpty()){
                    
                    if(!orders[0].OrderItems.isEmpty()){
                        for(OrderItem oi : orders[0].OrderItems){
                            if(!pdtIdXOrderItem.containsKey(oi.Product2Id)){
                                pdtIdXOrderItem.put(oi.Product2Id, oi);
                            }
                        }
                    }
                    else{
                        Order orderToUpdate=new Order();
                        orderToUpdate.QuoteId=estimateList.size()>0?estimateList[0].Id:null;
                        if(divisionCode != '-'){
                        orderToUpdate.Pricebook2Id = divisionCode == '-' ? null : priceBooks[0].Id;
                        }
                        orderToUpdate.Id=orders[0].Id;
                        if(String.isNotBlank(productFamily) && productFamily!='all' && productFamily!='none' ){
                            orderToUpdate.Product_Family__c = productFamily;
                        }
                        System.debug('productFamily===>'+productFamily);
                        if(shipAddrs!=null){
                            orderToUpdate.ShippingStreet=shipStreet;
                            orderToUpdate.ShippingCity=shipCity;
                            orderToUpdate.ShippingPostalCode=shipPostalCode;
                            orderToUpdate.ShippingState=shipState;
                            orderToUpdate.ShippingCountry=shipCountry;
                        }
                        if(billAddrs!=null){
                            orderToUpdate.BillingStreet=billStreet;
                            orderToUpdate.BillingCity=billCity;
                            orderToUpdate.BillingPostalCode=billPostalCode;
                            orderToUpdate.BillingState=billState;
                            orderToUpdate.BillingCountry=billCountry;
                        }

                        update orderToUpdate;

                    }
                    for(CartWrapper product : productList){
                        if(pdtIdXOrderItem.containsKey(product.Id)){
                            System.debug('pdtIdXOrderItem.get(product.Id).Quantity ---> ' + pdtIdXOrderItem.get(product.Id).Quantity);
                            System.debug('product.Quantity ---> ' + product.Quantity);
                            pdtIdXOrderItem.get(product.Id).Quantity = pdtIdXOrderItem.get(product.Id).Quantity + product.Quantity;
                            orderItemsToUpdate.add(pdtIdXOrderItem.get(product.Id));
                        }else {
                            OrderItem oi = new OrderItem();
                            oi.OrderId = orders[0].Id;
                            oi.Product2Id = product.Id;
                            oi.Total_Weight_kg__c = (pdtIdXpdt.get(product.Id).Weight_per_Unit__c != null ? pdtIdXpdt.get(product.Id).Weight_per_Unit__c : 0) * product.Quantity;
                            oi.Quantity = product.Quantity;
                            oi.PricebookEntryId  = pdtIdXpbe.get(product.Id).Id;
                            oi.UnitPrice = product.unitprice != null ? product.unitprice : pdtIdXpbe.get(product.Id).UnitPrice;
                            oi.Source_Warehouse__c  = pdtIdXwaIvId.get(product.Id)!=null ?pdtIdXwaIvId.get(product.Id)[0]:null;                          
                            orderItemsToUpdate.add(oi);
                        }
                    }
                                       
                }else{
                    Order o = new Order();
                    o.AccountId = acc.Id;
                    o.Status = 'Draft';
                    o.DMS_Order__c = true;
                    o.Project__c = (projectId != null && projectId != '') ? projectId : null;
                    o.EffectiveDate  = System.today();
                    o.End_User__c = endUser;
                    if(divisionCode !='-'){
                       o.Pricebook2Id = divisionCode=='-'?null:priceBooks[0].Id;
                    }
                    if(String.isNotBlank(productFamily)){
                        o.Product_Family__c = productFamily;
                    }
                    o.QuoteId=estimateList.size()>0?estimateList[0].Id:null;
                    o.CurrencyIsoCode = user.DefaultCurrencyIsoCode;
                    if(shipAddrs!=null){
                        o.ShippingStreet=shipStreet;
                        o.ShippingCity=shipCity;
                        o.ShippingPostalCode=shipPostalCode;
                        o.ShippingState=shipState;
                        o.ShippingCountry=shipCountry;
                    }
                    if(billAddrs!=null){
                        o.BillingStreet=billStreet;
                        o.BillingCity=billCity;
                        o.BillingPostalCode=billPostalCode;
                        o.BillingState=billState;
                        o.BillingCountry=billCountry;
                    }
                    insert o;
                    for(CartWrapper product : productList){
                        OrderItem oi = new OrderItem();
                        //oi.OrderId = orders[0].Id;
                        oi.OrderId=o.Id;
                        oi.Product2Id = product.Id;
                        oi.Total_Weight_kg__c = (pdtIdXpdt.get(product.Id).Weight_per_Unit__c != null ? pdtIdXpdt.get(product.Id).Weight_per_Unit__c : 0) * product.Quantity;
                        oi.Quantity = product.Quantity;
                        oi.PricebookEntryId  = pdtIdXpbe.get(product.Id).Id;
                        oi.UnitPrice = product.unitprice != null ? product.unitprice : pdtIdXpbe.get(product.Id).UnitPrice;
                        oi.Source_Warehouse__c  = pdtIdXwaIvId.get(product.Id)!=null ?pdtIdXwaIvId.get(product.Id)[0]:null;
                        orderItemsToUpdate.add(oi);
                    }
                }
                if(!orderItemsToUpdate.isEmpty()){
                    upsert orderItemsToUpdate;
                    return 'Success';
                }
                return 'No orderItemms to create.';
            }else{
                return 'Account Id or Product is null';
            }
        }catch (Exception e) {
            System.debug('Error while adding to cart ---> ' + e.getMessage() + ' at Line Number: ' + e.getLineNumber());
            return 'Error while adding to cart'+e.getMessage() + ' at Line Number: ' + e.getLineNumber();
        }
    }

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 20/10/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    @AuraEnabled
    public static String clearCart(String accId) {
        System.debug('accId ===> accId');
        try{
            if(accId != null || accId != '') {
                List<Order> draftOrder = [SELECT Id, AccountId, Status, End_User__c FROM Order WHERE AccountId = :accId AND Status = 'Draft' LIMIT 1];
                if(!draftOrder.isEmpty()) {
                    delete draftOrder;
                }else {
                    System.debug('No draft Orders found');
                    return 'No draft Orders found';
                }
            }
            return 'Success';
        }catch(Exception e) {
            System.debug('Error while clearing cart ===> ' + e.getMessage() + ' at Line Number ===> ' + e.getLineNumber());
            return 'Error while clearing cart ===> ' + e.getMessage() + ' at Line Number ===> ' + e.getLineNumber();
        }
    }

    // ----------------------------------------Dealer INVENTORY----------------------------------------------

    /*
    * @author              : Chenchu Lakshmi B
    * @created on          : 21/07/2025
    * @last modified by    : 
    * @last modified on    : 
    */


    public class DealerInventoryWrapper {
        @AuraEnabled public Map<String,Decimal> productsIdXquantity {get; set;}
        @AuraEnabled public Map<String,String> prodFamiliesPickValues {get; set;}
        @AuraEnabled public List<Project__c> allProjects { get; set; }
        @AuraEnabled public Map<String, PricebookEntry> productXpricebookentry { get; set; }
        @AuraEnabled public List<Product2> allPdts { get; set; }
        @AuraEnabled public Integer numberItemsInCart { get; set; }
        @AuraEnabled public String endUserId { get; set; }
        @AuraEnabled public Map<String, List<String>> productXimageUrl { get; set; }
        @AuraEnabled public Boolean hasQuote {get;set;}
        @AuraEnabled public List<Project__c> notAvailableProj { get; set; }
        @AuraEnabled public Boolean hasProductFamily {get;set;}
        @AuraEnabled public String productFamily {get;set;}
    }

    @AuraEnabled
    public static DealerInventoryWrapper getDealerInventoryProducts(Integer offset,Integer pageSize,String divisionCode,String currCode, String loggedAccId, String filter){
        System.debug('offset ===> ' + offset);
        System.debug('limit ===> ' + pageSize);
        System.debug('divisonCode ===> ' + divisionCode);
        System.debug('currCode ===> ' + currCode);
        System.debug('loggedAccId ===> ' + loggedAccId);
        System.debug('filter ===> ' + filter);
        DealerInventoryWrapper wrap=new DealerInventoryWrapper();
        List<PricebookEntry> priceBookEntries = new List<PricebookEntry>();
        List<Product2> allPdts = new List<Product2>();
        Map<String, String> docIdToProductId = new Map<String, String>();
        Map<String, List<String>> productToImageUrls = new Map<String, List<String>>();
        Map<String, PricebookEntry> productXpricebookentry = new Map<String, PricebookEntry>();
        Set<String> productIds = new Set<String>();
        Set<String> allDocIds = new Set<String>();
        Map<String,Decimal> productsIdXquantity=new Map<String,Decimal>();
        String baseUrl = URL.getOrgDomainUrl().toExternalForm().replace('salesforce','site') + '/sfc/servlet.shepherd/version/download/';
        try{

            wrap.numberItemsInCart = [SELECT Id, OrderId, Order.AccountId, Order.Status FROM OrderItem WHERE Order.AccountId = :loggedAccId AND Order.Status = 'Draft'].size();
            List<Order> draftOrder = [SELECT Id, AccountId, Status, End_User__c,QuoteId,Product_Family__c FROM Order WHERE AccountId = :loggedAccId AND Status = 'Draft'];
            if(!draftOrder.isEmpty()) {
                wrap.endUserId = draftOrder[0].End_User__c;
                wrap.hasQuote = draftOrder[0].QuoteId!=null;
                wrap.hasProductFamily = draftOrder[0].Product_Family__c!=null && String.isNotBlank(draftOrder[0].Product_Family__c);
                wrap.productFamily = draftOrder[0].Product_Family__c;
            }
            wrap.prodFamiliesPickValues = new Map<String,String>();           
            for(Schema.PicklistEntry p:Product2.Family.getDescribe().getPicklistValues()){
                wrap.prodFamiliesPickValues.put(p.getLabel(),p.getValue());
            }
            for(Dealer_Inventory_Line_Item__c item :[select Id,Product__c,Quantity__c from Dealer_Inventory_Line_Item__c where Dealer_Inventory__r.Account__c =:loggedAccId]){
                productIds.add(item.Product__c);  
                productsIdXquantity.put(item.Product__c,item.Quantity__c);  
            }
            if(offset != null) {
                if(filter == '-') {
                    allPdts = [
                        SELECT Id, Name, IsActive, ProductCode, Description, Family, CreatedDate,Weight_per_Unit__c 
                        FROM Product2 
                        WHERE IsActive = true AND Id IN:productIds
                        ORDER BY CreatedDate 
                        LIMIT 0 
                        OFFSET :offset
                    ];
                } else {
                    allPdts = [
                        SELECT Id, Name, IsActive, ProductCode, Description, Family, CreatedDate ,Weight_per_Unit__c
                        FROM Product2 
                        WHERE IsActive = true AND Id IN:productIds
                        AND Family = :filter
                        ORDER BY CreatedDate 
                        LIMIT :pageSize 
                        OFFSET :offset
                    ];
                    System.debug('All prods=======>'+allPdts);
                }
                if(!draftOrder.isEmpty() && draftOrder[0].Product_Family__c!=null){
                    allPdts = [
                            SELECT Id, Name, IsActive, ProductCode, Description, Family, CreatedDate,Weight_per_Unit__c 
                            FROM Product2 
                            WHERE IsActive = true 
                            AND Family = :draftOrder[0].Product_Family__c
                            AND Id IN:productIds
                            ORDER BY CreatedDate
                            LIMIT :pageSize 
                            OFFSET :offset
                        ];
                }
            }else {
                if(filter == '-') {
                    allPdts = [
                        SELECT Id, Name, IsActive, ProductCode, Description, Family, CreatedDate,Weight_per_Unit__c 
                        FROM Product2 
                        WHERE IsActive = true AND Id IN:productIds
                        ORDER BY CreatedDate
                        LIMIT 0
                    ];
                } else {
                    allPdts = [
                        SELECT Id, Name, IsActive, ProductCode, Description, Family, CreatedDate,Weight_per_Unit__c 
                        FROM Product2 
                        WHERE IsActive = true AND Id IN:productIds
                        AND Family = :filter
                        ORDER BY CreatedDate
                    ];
                }
                if(!draftOrder.isEmpty() && draftOrder[0].Product_Family__c!=null){
                    allPdts = [
                            SELECT Id, Name, IsActive, ProductCode, Description, Family, CreatedDate,Weight_per_Unit__c 
                            FROM Product2 
                            WHERE IsActive = true 
                            AND Family = :draftOrder[0].Product_Family__c
                            AND Id IN:productIds
                            ORDER BY CreatedDate
                            LIMIT :pageSize 
                        ];
                }
            }
            
            wrap.allPdts = allPdts;
            System.debug('All products============>'+wrap.allPdts);

            // if (!allPdts.isEmpty()) {
            //     for (Product2 p : allPdts) productIds.add(p.Id);
            // }

            if (!productIds.isEmpty()) {
                List<ContentDocumentLink> cdLinks = [
                    SELECT LinkedEntityId, ContentDocumentId 
                    FROM ContentDocumentLink 
                    WHERE LinkedEntityId 
                    IN :productIds
                ];
                for (ContentDocumentLink cdl : cdLinks) {
                    docIdToProductId.put(cdl.ContentDocumentId, cdl.LinkedEntityId);
                    allDocIds.add(cdl.ContentDocumentId);
                }
            }

            if (!allDocIds.isEmpty()) {
                List<ContentVersion> latestVersions = [
                    SELECT Id, ContentDocumentId, FileType 
                    FROM ContentVersion 
                    WHERE ContentDocumentId IN :allDocIds 
                    AND IsLatest = true
                ];
                for (ContentVersion cv : latestVersions) {
                    if (cv.FileType == 'PNG' || cv.FileType == 'JPG' || cv.FileType == 'GIF') {
                        String productId = docIdToProductId.get(cv.ContentDocumentId);
                        if (String.isNotBlank(productId)) {
                            if (!productToImageUrls.containsKey(productId)) productToImageUrls.put(productId, new List<String>());
                            productToImageUrls.get(productId).add(baseUrl + cv.Id);
                        }
                    }
                }
            }
            wrap.productXimageUrl = productToImageUrls;
            wrap.productsIdXquantity=productsIdXquantity;
            if (!productIds.isEmpty()) {
                if (String.isNotBlank(divisionCode)) {
                    List<Pricebook2> pbList = [SELECT Id FROM Pricebook2 WHERE Name = :divisionCode AND IsActive = true LIMIT 1];
                    if (!pbList.isEmpty()) {
                        priceBookEntries = [
                            SELECT Id, UnitPrice, Product2Id 
                            FROM PricebookEntry 
                            WHERE Pricebook2Id = :pbList[0].Id 
                            AND Product2Id IN :productIds 
                            AND IsActive = true 
                            AND CurrencyIsoCode = :currCode
                        ];
                    }
                } else {
                    priceBookEntries = [
                        SELECT Id, UnitPrice, Product2Id 
                        FROM PricebookEntry 
                        WHERE Pricebook2.IsStandard = true 
                        AND Product2Id IN :productIds 
                        AND IsActive = true 
                        AND CurrencyIsoCode = :currCode
                    ];
                }

                for (PricebookEntry pbe : priceBookEntries) {
                    if (pbe.Product2Id != null && !productXpricebookentry.containsKey(pbe.Product2Id)) {
                        productXpricebookentry.put(pbe.Product2Id, pbe);
                    }
                }
            }
            wrap.productXpricebookentry = productXpricebookentry;
            wrap.allProjects = getProjectsRelatedToAcc(loggedAccId);
            wrap.notAvailableProj = [SELECT Id, Name FROM Project__c WHERE Name = :'Not Available' LIMIT 1];
            return wrap;
                // for(Dealer_Inventory_Line_Item__c item :[select Id,Product__c,Quantity__c from Dealer_Inventory_Line_Item__c where Dealer_Inventory__r.Account__c =:accountId])
                // {
                //     wrap.productsIdXquantity.put(item.Product__c,item.Quantity__c);   
                // }
                // for(Schema.PicklistEntry p:Product2.Family.getDescribe().getPicklistValues()){
                //     wrap.prodFamiliesPickValues.put(p.getLabel(),p.getValue());
                // }
                // wrap.allProjects = getProjectsRelatedToAcc(accountId);
            }catch(Exception e){
                System.debug('Error occured while getting Dealer Inventory Products line number====>'+e.getLineNumber()+'Error====>'+e.getMessage());
            }
        return wrap;
    }

    /*
    * @author              : Chenchu Lakshmi B
    * @created on          : 22/07/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    @AuraEnabled
    public static List<Invoice__c> getInvoices(String accountId){
        List<Invoice__c> invoicesList=new List<Invoice__c>();
        try {
             invoicesList= [select Id,Name,Inv_Date__c,Amount__c,Payment_method__c,Status__c from Invoice__c where Order__r.AccountId =: accountId];
        } catch (Exception e) {
            System.debug('Error Occured at the line number ======>'+e.getLineNumber()+'Error ======>'+e.getMessage());
        }
        return invoicesList;
       
    }
     /*
    * @author              : Chenchu Lakshmi B
    * @created on          : 25/07/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    @AuraEnabled
     public static Map<String,Decimal> getDraftOrderProductsWithQuantity(Account account){
        String accId=account.Id;
        List<OrderItem> orderItems=[SELECT Id,OrderItemNumber,Quantity,Product2Id FROM OrderItem WHERE Order.AccountId=:accId AND Order.Status ='Draft'];
        Map<String,Decimal> productQuantityMap=new Map<String,Decimal>();
         for(OrderItem item:orderItems){
             productQuantityMap.put(item.Product2Id,item.Quantity);
         }
         return productQuantityMap;

     }


    // ------------------------------------SHOPPING CART METHODS------------------------------------------

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 23/05/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    public class ShoppingCartWrapper {
        @AuraEnabled public List<Order> previousOrders {get; set;}
        @AuraEnabled public Order draftOrder {get; set;}
        @AuraEnabled public List<OrderItem> orderItems {get; set;}
        @AuraEnabled public List<Scheme__c> schemes {get; set;}
        @AuraEnabled public Set<Address> address {get; set;}
        @AuraEnabled public Map<String, String> stateCodeMap {get; set;}
        @AuraEnabled public Map<Id,Decimal> quoteItems {get;set;}
        
    }
    @AuraEnabled
    public static ShoppingCartWrapper getShoppingCartOnLoadData(String accId) {
        System.debug('accId ====> ' + accId);
        if(accid == null || accId == ''){
            System.debug('Account not found for the User');
            return null;
        }
        Set<String> productFamilies = new Set<String>();
        Date checkDate = System.today();
        Set<Address> addressSet = new Set<Address>();
        ShoppingCartWrapper wrap  = new ShoppingCartWrapper();
        Map<String, String> stateCodeMap = new Map<String, String>();
        Map<Id,Decimal> quoteItems =new Map<Id,Decimal>();
        try{
            List<Order> previousOrders = [
                                            SELECT Id, Name, Status, CurrencyIsoCode, ShippingState, QuoteId, AccountId, TotalAmount, Total_Amount__c, Sales_Indent_Total_Discount__c, ActivatedDate, Total_Order_Weight_kg__c, ShippingStateCode, ShippingCountryCode, 
                                            (
                                                SELECT Id, OrderId, Order.OrderNumber, UnitPrice, Quantity, Scheme__c, Scheme__r.Discount__c, Discount__c, CGST__c, SGST__c, IGST__c, Total_Weight_kg__c, TotalPrice, Total_Price__c, Product2Id, Product2.Family, Extra_Discounts_Info__c, Total_Discount_Percent__c 
                                                FROM OrderItems
                                            ) 
                                            FROM Order 
                                            WHERE Status = 'Activated' 
                                            AND AccountId = :accId
                                            AND QuoteId = null 
                                            AND ActivatedDate = LAST_N_DAYS:150 
                                            ORDER BY ActivatedDate 
                                            DESC];
            System.debug('previousOrders ===> ' + previousOrders);
            wrap.previousOrders = !previousOrders.isEmpty() ? previousOrders : new List<Order>();
            List<Account> acc = [SELECT Id, BillingAddress, ShippingAddress FROM Account WHERE Id =: accId LIMIT 1];
            // List<Address__c> addressList = [SELECT Id, Shipping_Address__c, Account__c, CreatedDate FROM Address__c WHERE Account__c =: accId ORDER BY CreatedDate];
            // if(!acc.isEmpty()){
            //     if(acc[0].BillingAddress != null){
            //         addressSet.add(acc[0].BillingAddress);
            //     }
            //     if(acc[0].ShippingAddress != null){
            //         addressSet.add(acc[0].ShippingAddress);
            //     }
            //     if(!addressList.isEmpty()){
            //         for(Address__c addr : addressList){
            //             if(addr.Shipping_Address__c != null){
            //                 addressSet.add(addr.Shipping_Address__c);
            //             }
            //         }
            //     }
            // }
            Schema.DescribeFieldResult F2 = Address__c.Shipping_Address__StateCode__s.getDescribe();
            List<Schema.PicklistEntry> P2 = F2.getPicklistValues();
            System.debug('P2 ---> ' + P2);
            for(Schema.PicklistEntry p: P2) {
                if(!stateCodeMap.containsKey(p.getLabel())) {
                    stateCodeMap.put(p.getLabel(), p.getValue());
                }
            }
            System.debug('stateCodeMap ---> ' + stateCodeMap);
            wrap.stateCodeMap = stateCodeMap;
            wrap.address = addressSet;
            List<Order> orders = [SELECT Id, OrderNumber, Status, CurrencyIsoCode, ShippingState, ShippingAddress, QuoteId, Quote.ExpirationDate,AccountId,End_User__c ,Account.OTP__c,End_User__r.OTP__c,Account.Email__c,End_User__r.Email__c, 
                                (SELECT Id, Source_Warehouse__c,Source_Warehouse__r.Address__StateCode__s, Quantity, Product2.Name, Product2.Family, Product2.Tax__c, Product2.QuantityUnitOfMeasure, Product2.Weight_per_Unit__c, ListPrice, UnitPrice, TotalPrice, Total_Price__c, Discount__c, OrderId, Total_Weight_kg__c 
                                FROM OrderItems)
                                FROM Order
                                WHERE AccountId = :accId
                                AND Status = 'Draft'
                                LIMIT 1];
            If(!orders.isEmpty() && !orders[0].OrderItems.isEmpty()){
                addressSet.add(orders[0].ShippingAddress);
                wrap.draftOrder = orders[0];
                System.debug('draftOrder--------->'+orders[0]);
                wrap.orderItems = orders[0].OrderItems;
            } else {
                System.debug('No Products found in Cart Found');
            }
            for(OrderItem oi : wrap.orderItems){
                productFamilies.add(oi.Product2.Family);
            }
            // Querying all active schemes valid for the given date and current order items
            List<Scheme__c> schemes = [SELECT Id, Name, Scheme_Type__c, Title__c, Application_Type__c, Product_Group__c, Minimum_Value__c, Maximum_Value__c, Minimum_Quantity__c, Maximum_Quantity__c, Minimum_Weight__c, Maximum_Weight__c, Discount__c, Effective_From__c, Effective_To__c, Region__c, Region__StateCode__s, Region__CountryCode__s, Is_Active__c, UOM__c, Notes__c
                                        FROM Scheme__c
                                        WHERE Is_Active__c = true
                                        AND Effective_From__c <= :checkDate
                                        AND Effective_To__c >= :checkDate
                                        AND Product_Group__c IN :productFamilies
                                        ORDER BY Effective_From__c ASC
                                    ];
            wrap.schemes = schemes;
            // } else {
            //     System.debug('No Products found in Cart Found');
            // }
            if(orders[0].QuoteId!=null && String.isNotBlank(orders[0].QuoteId)){
                List<QuoteLineItem> qlis = [SELECT Id,Remaining_Quantity__c,Product2Id FROM QuoteLineItem WHERE QuoteId =:orders[0].QuoteId];
                if(!qlis.isEmpty()){
                    for(QuoteLineItem ql:qlis){
                        quoteItems.put(ql.Product2Id,ql.Remaining_Quantity__c);
                    }
                    wrap.quoteItems = quoteItems;
                }
            }
            return wrap;
        } catch (Exception e) {
            System.debug('Error occured while getting the cart order. Error message: ' + e.getMessage() + 'at Line Number: ' + e.getLineNumber());
            return null;
        }
    }


    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 26/05/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    @AuraEnabled
    public static String deleteOrderItems(List<Id> orderItemIds) {
        System.debug('OrderItem IDs to delete ===> ' + orderItemIds);
        if (orderItemIds == null || orderItemIds.isEmpty()) {
            System.debug('No OrderItem IDs provided for deletion');
            return 'No OrderItem IDs provided for deletion';
        }
        try {
            List<OrderItem> orderItemsToDelete = [
                SELECT Id, OrderId, Order.Pricebook2Id
                FROM OrderItem
                WHERE Id IN :orderItemIds
            ];
            Map<Id, List<OrderItem>> orderIdToItems = new Map<Id, List<OrderItem>>();
            for (OrderItem oi : orderItemsToDelete) {
                if (!orderIdToItems.containsKey(oi.OrderId)) {
                    orderIdToItems.put(oi.OrderId, new List<OrderItem>());
                }
                orderIdToItems.get(oi.OrderId).add(oi);
            }
            List<Order> relatedOrders = [
                SELECT Id, Status, Pricebook2Id, QuoteId,CurrencyIsoCode,
                    (SELECT Id FROM OrderItems)
                FROM Order
                WHERE Id IN :orderIdToItems.keySet()
            ];
            delete orderItemsToDelete;
            List<Order> ordersToUpdate = new List<Order>();
            for (Order ord : relatedOrders) {
                // Remaining OrderItems = all - those being deleted
                Integer remainingCount = ord.OrderItems.size() -
                    (orderIdToItems.containsKey(ord.Id) ? orderIdToItems.get(ord.Id).size() : 0);
                if (remainingCount <= 0) {
                    ord.Pricebook2Id = null;
                    ord.QuoteId = null;
                    ord.End_User__c = null;
                    ord.Product_Family__c = null;
                    ordersToUpdate.add(ord);
                }
            }
            if (!ordersToUpdate.isEmpty()) {
                update ordersToUpdate;
            }
            System.debug('Successfully deleted OrderItems and updated related Orders');
            return 'Success';
        } catch (Exception e) {
            System.debug('Error occurred while deleting OrderItems: ' + e.getMessage() + ' at line ' + e.getLineNumber());
            return 'Error occurred while deleting OrderItems: ' + e.getMessage() + ' at line ' + e.getLineNumber();
        }
}

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 27/05/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    @AuraEnabled
    public static string updateCart(List<OrderItem> updatedOrderItems){
        System.debug('OrderItems to update ===> ' + updatedOrderItems);
        if(updatedOrderItems == null || updatedOrderItems.isEmpty()){
            return 'No OrderItems to update';
        }
        try {
            update updatedOrderItems;
            return 'Success';
        } catch (Exception e) {
            System.debug('Error occured while updating the cart. Error message: ' + e.getMessage() + 'at Line Number: ' + e.getLineNumber());
            return 'Error occured while updating the cart. Error message: ' + e.getMessage() + 'at Line Number: ' + e.getLineNumber();
        }
    }

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 30/05/2025
    * @last modified by    : Lakshmi
    * @last modified on    : 
    */
    @AuraEnabled
    public static String placeOrder(List<OrderItem> orderLineItems, String orderAddr, String leadId, String discountInfo, List<OrderItem> oiToUpdate){
        System.debug('OrderItems to update ---> ' + orderLineItems);
        System.debug('leadId ---> ' + leadId);
        if(orderLineItems == null || orderLineItems.isEmpty()){
            System.debug('Order Line Items are null');
            return 'Error';
        }
        //new comment
        List<Lead> leadList;
        List<Account> accList;
        String selectedAccId = '';
        try {
            if(String.isNotBlank(leadId)){
                leadList = [SELECT Id, IsConverted, Company, Domain_Name__c FROM Lead WHERE Id = :leadId LIMIT 1];
                String companyName = '%'+leadList[0].Company+'%';
                String domainName = '%'+leadList[0].Domain_Name__c+'%';
                if(String.isNotBlank(domainName) || String.isNotBlank(companyName)){
                    accList = [SELECT Id, Name FROM Account WHERE (Name LIKE: companyName OR Name LIKE: domainName) AND Finance_Approval_Status__c != 'Rejected'];
                    System.debug('accList ===> ' + accList);
                    selectedAccId = !accList.isEmpty() ? accList[0].Id : '';
                }
                if(!leadList.isEmpty() && !leadList[0].IsConverted){
                    Database.LeadConvert lc = new Database.LeadConvert();
                    lc.setLeadId(leadList[0].Id);
                    lc.setDoNotCreateOpportunity(true);
                    lc.setConvertedStatus('Convert');
                    if(String.isNotBlank(selectedAccId)){
                        lc.setAccountId(selectedAccId);
                    }
                    Database.LeadConvertResult lcr = Database.convertLead(lc);
                    if(lcr.isSuccess()){
                        selectedAccId = lcr.getAccountId();
                    }
                }
            }
            Boolean createOpp = Ardex_Org_Wide_Settings__c.getInstance().Create_Opportunity_for_DMS_Order__c;
            System.debug('createOpp ---> ' + createOpp);
            List<Project__c> projList= [SELECT Id, Name FROM Project__c WHERE Name = :'Not Available' LIMIT 1];
            List<Order> orderList = [SELECT Id, OrderNumber,Project__c,QuoteId,Quote.Name,AccountId,Account.Name,Account.Project__c,(SELECT Id,Quantity,PricebookEntryId,TotalPrice,Product2Id,Discount__c,UnitPrice FROM OrderItems) FROM Order WHERE Id = :orderLineItems[0].OrderId LIMIT 1];
            System.debug('orderList --->' + orderList);
            System.debug('AccountId======>' + orderList[0].AccountId);
            System.debug('Account Name -========>' + orderList[0].OrderNumber);
            String salesOppId = Schema.SObjectType.Opportunity.getRecordTypeInfosByName().get('Sales').getRecordTypeId();
            if(String.isNotBlank(orderList[0].AccountId) && createOpp){
                Opportunity opportunity=new Opportunity();
                opportunity.Name = orderList[0].Account.Name+' - '+orderList[0].OrderNumber;      
                opportunity.StageName = 'Closed Won';
                opportunity.RecordTypeId = salesOppId;
                opportunity.AccountId = orderList[0].AccountId;
                opportunity.CloseDate = system.today();
                opportunity.Bypass_Validation__c = true;
                opportunity.Project__c = orderList[0].Project__c!=null?orderList[0].Project__c: projList[0].Id;
                insert opportunity;
                System.debug('Opportunity Id'+opportunity.Id);

                List<OpportunityLineItem> opportunityLineItems=new List<OpportunityLineItem>();
                for(OrderItem orderItem:orderList[0].OrderItems){
                    OpportunityLineItem oppLineItem=new OpportunityLineItem();
                    oppLineItem.OpportunityId=opportunity.Id;
                    oppLineItem.Quantity=orderItem.Quantity;
                    oppLineItem.Product2Id=orderItem.Product2Id;
                    oppLineItem.PricebookEntryId=orderItem.PriceBookEntryId;
                    oppLineItem.UnitPrice=orderItem.UnitPrice!=null?orderItem.UnitPrice:0.0;
                    oppLineItem.Discount__c=orderItem.Discount__c;

                    opportunityLineItems.add(oppLineItem);
                }
                insert opportunityLineItems;

                System.debug('OpportunityLineItems to insert'+opportunityLineItems);
                Map<String, Object> addr = (Map<String, Object>) JSON.deserializeUntyped(orderAddr);
                System.debug('addr ---> ' + addr);
                Order order = new Order(Id = orderLineItems[0].OrderId,
                                        Status = 'Activated',
                                        ShippingStreet = addr.containsKey('street') ? (String)addr.get('street') : null,
                                        ShippingCity = addr.containsKey('city') ? (String)addr.get('city') : null,
                                        ShippingState = addr.containsKey('state') ? (String)addr.get('state') : null,
                                        ShippingPostalCode = addr.containsKey('postalCode') ? (String)addr.get('postalCode') : null,
                                        ShippingCountry = addr.containsKey('country') ? (String)addr.get('country') : null,
                                        Order_Status_External__c = 'Order Placed',
                                        End_User__c = selectedAccId != '' ? selectedAccId : null,
                                        OpportunityId = opportunity.Id,
                                        Extra_Discounts_Info__c = discountInfo);
                update order;
                update orderLineItems;
            }else {
                Map<String, Object> addr = (Map<String, Object>) JSON.deserializeUntyped(orderAddr);
                System.debug('addr ---> ' + addr);
                Order order = new Order(Id = orderLineItems[0].OrderId,
                                        Status = 'Activated',
                                        ShippingStreet = addr.containsKey('street') ? (String)addr.get('street') : null,
                                        ShippingCity = addr.containsKey('city') ? (String)addr.get('city') : null,
                                        ShippingState = addr.containsKey('state') ? (String)addr.get('state') : null,
                                        ShippingPostalCode = addr.containsKey('postalCode') ? (String)addr.get('postalCode') : null,
                                        ShippingCountry = addr.containsKey('country') ? (String)addr.get('country') : null,
                                        End_User__c = selectedAccId != '' ? selectedAccId : null,
                                        Order_Status_External__c = 'Order Placed');
                update order;
                update orderLineItems;
            }
            //Create PO and lline items
            if(!orderList.isEmpty() && String.isNotBlank(orderList[0].QuoteId)){
                Purchase_Order__c po=new Purchase_Order__c();
                po.Name = orderList[0].Quote.Name+' - '+orderList[0].OrderNumber;      
                po.Date__c = System.today();
                po.QuoteId__c = orderList[0].QuoteId;
                
                insert po;

                System.debug('po Id'+po.Id);
                if(!orderList[0].OrderItems.isEmpty()){
                    Map<String,QuoteLineItem> pdtIdByQli = new Map<String,QuoteLineItem>();
                    List<QuoteLineItem> qliToUpdate = new List<QuoteLineItem>();
                    for(QuoteLineItem  qli:[SELECT Id,Product2Id,Quantity,Consumed_Quantity__c,Remaining_Quantity__c FROM QuoteLineItem WHERE QuoteId =:orderList[0].QuoteId AND Remaining_Quantity__c >0]){
                        pdtIdByQli.put(qli.Product2Id,qli);
                    }
                    List<Purchase_Order_Line_Item__c> poLineItems=new List<Purchase_Order_Line_Item__c>();
                    for(OrderItem orderItem:orderList[0].OrderItems){
                        Purchase_Order_Line_Item__c poLineItem=new Purchase_Order_Line_Item__c();
                        poLineItem.Purchase_Order__c=po.Id;
                        poLineItem.ProductId__c=orderItem.Product2Id;
                        poLineItem.PO_Quantity__c=orderItem.Quantity;
                        poLineItem.Price__c=(orderItem.UnitPrice!=null &&orderItem.Quantity!=null)?(orderItem.UnitPrice*orderItem.Quantity):0.0;                        
                        poLineItems.add(poLineItem);

                        if(pdtIdByQli.containsKey(orderItem.Product2Id)){
                            QuoteLineItem ql =new QuoteLineItem();
                            QuoteLineItem q = pdtIdByQli.get(orderItem.Product2Id);
                            ql.Id = q.Id;
                            ql.Consumed_Quantity__c = q.Consumed_Quantity__c!=null?q.Consumed_Quantity__c+orderItem.Quantity:orderItem.Quantity;

                            qliToUpdate.add(ql);
                        }
                    }
                    insert poLineItems;
                    if(!qliToUpdate.isEmpty()){
                        update qliToUpdate;
                    }
                }
            }

            if(!oiToUpdate.isEmpty()) {
                update oiToUpdate;
            }

            return 'Success';
        }catch(Exception e) {
            System.debug('Error occured while placing the order. Error message: ' + e.getMessage() + 'at Line Number: ' + e.getLineNumber());
            return 'Error';
        }
    }

    // @AuraEnabled
    // public static String getDraftOrderAddressonLoad(String accId){
    //     try{
    //         List<Order> ordList=[SELECT Id,ShippingCity,ShippingStreet,ShippingState,ShippingPostalCode,ShippingCountry from Order WHERE Status ='Draft' AND AccountId =:accId LIMIT 1];
    //         if(!ordList.isEmpty()){
    //             String street=ordList[0].ShippingStreet!=null?ordList[0].ShippingStreet:'';
    //             String city=ordList[0].ShippingStreet!=null?','+ordList[0].ShippingCity:ordList[0].ShippingCity!=null?ordList[0].ShippingCity:'';
    //             String state=ordList[0].ShippingCity!=null?','+ordList[0].ShippingState:ordList[0].ShippingState!=null?ordList[0].ShippingState:'';
    //             String postalCode=ordList[0].ShippingState!=null?','+ordList[0].ShippingPostalCode:ordList[0].ShippingPostalCode!=null?ordList[0].ShippingPostalCode:'';
    //             String country=ordList[0].ShippingPostalCode!=null?','+ordList[0].ShippingCountry:ordList[0].ShippingCountry!=null?ordList[0].ShippingCountry:'';
    //             return street+city+state+postalCode+country;
    //         }
    //         return '';
    //     }catch(Exception e){
    //         System.debug('Error while fetching the draft order address');
    //         return '';
    //     }
    // }

    // ----------------------------------------RETURN ITEMS-----------------------------------------------

    public class ReturnItemWrapper{
        @AuraEnabled public List<Return__c> returns { get; set; }
        @AuraEnabled public Map<String, String> returnStatus { get; set; }
    }
    @AuraEnabled
    public static ReturnItemWrapper getReturnItem(String accId){
        ReturnItemWrapper wrap = new ReturnItemWrapper();
        System.debug('accId ---> ' + accId);
        try {
            List<Return__c> returnList = [SELECT Id, Name,CreatedDate,Approval_Status__c,Return_Status__c ,	Return_Issue__c,Order__r.OrderNumber,Order__r.ShippingAddress,Order__r.Total_Amount__c,Return_Placed_Date_Time__c,Return_Processing_Date_Time__c,Return_PickedUp_Date_Time__c,Return_Completed_Date_Time__c,
                                        (Select Id, Order_Product__r.Product2.Family,Order_Product__r.Product2.Name,Order_Product__r.Product2Id,Order_Product__r.Total_Price__c,Order_Product__r.Discount__c, Return_Quantity__c FROM Return_Line_Items__r)
                                        FROM Return__c 
                                        WHERE Approval_Status__c !=null 
                                        AND Order__r.AccountId =: accId];
            wrap.returns = returnList;
            wrap.returnStatus = getPicklistValue('Return__c', 'Return_Status__c');
            System.debug('wrap ---> ' + wrap);
            return wrap;
        } catch (Exception e) {
            System.debug('Error while fetching Return records ====> ' + e.getMessage() + 'Line Number ===> ' + e.getLineNumber());
            throw new AuraHandledException(e.getMessage());
        }
    }
    // ------------------------------------SCHEMES AND DISCOUNTS------------------------------------------

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 26/05/2025
    * @last modified by    : 27/05/2025
    * @last modified on    : 
    */ 
    @AuraEnabled
    public static List<Scheme__c> getValidSchemes() {
        try {
            Date checkDate = System.today();
            // Querying all active schemes valid for the given date
            List<Scheme__c> schemes = [SELECT Id, Name, Scheme_Type__c, Title__c, Application_Type__c, Product_Group__c, Minimum_Value__c, Maximum_Value__c, Minimum_Quantity__c, Maximum_Quantity__c, Discount__c, Effective_From__c, Effective_To__c, Region__c, Is_Active__c, Notes__c
                                        FROM Scheme__c
                                        WHERE Is_Active__c = true
                                        AND Effective_From__c <= :checkDate
                                        AND Effective_To__c >= :checkDate
                                        ORDER BY Effective_From__c ASC
                                    ];
            return schemes;
        } catch(Exception e) {
            System.debug('Error fetching schemes: ' + e.getMessage() + ' at Line Number ===> ' + e.getLineNumber());
            return null;
        }
    }

    // ---------------------------------------TICKETS METHODS---------------------------------------------

    /*
    * @author              : Sagar Kumar
    * @created on          : 13/05/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    @AuraEnabled
    public static List<Case> getCases(String accId) {
        try {
            return [SELECT Id, CaseNumber, Subject, Description, Status, CreatedDate FROM Case WHERE AccountId =: accId ORDER BY CreatedDate DESC];
        } catch (Exception e) {
            System.debug('Error fetching cases: ' + e.getMessage());
            throw new AuraHandledException('Unable to fetch ticket records.');
        }
    }

    /*
    * @author              : Sagar Kumar
    * @created on          : 13/05/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    @AuraEnabled
    public static void createCaseRecord(Case cs) {
        // if (!Schema.sObjectType.Case.isCreateable()) {
        //     throw new AuraHandledException('You do not have permission to create a Case.');
        // }
        try {
            // Case c = new Case(
            //     Order__c = orderId,
            //     Subject = subject,
            //     Description = description,
            //     Status = 'New', // required field, need to ask
            //     CurrencyIsoCode = 'INR', // required field
            //     Origin = 'Email' // required field
            // );
            // Database.SaveResult result = Database.insert(c, false); 
            // if (!result.isSuccess()) {
            //     throw new AuraHandledException('Error creating case: ' + result.getErrors()[0].getMessage());
            // }
            cs.Origin = 'Dealer Portal';
            insert cs;
        } catch (Exception e) {
            throw new AuraHandledException('Error creating case: ' + e.getMessage());
        }
    }

    /*
    * @author              : Sagar Kumar
    * @created on          : 15/05/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    //15/05 - record picker removed from DmsPortalTicketRaise and used this
    @AuraEnabled
    public static List<Order> getRecentOrders(String searchTerm){
        System.debug('searchTerm ===> ' + searchTerm);
        try {
            String query = 'select Id, OrderNumber from Order where';
            if(String.isNotBlank(searchTerm)){
                searchTerm = '%' + searchTerm + '%';
                query += ' OrderNumber LIKE :searchTerm';
            }
            query += ' ORDER BY CreatedDate DESC LIMIT 20';
            System.debug('queery::==>>' + query);
            return Database.query(query);
            
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    // ------------------------------------------FEEDBACK-------------------------------------------------

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 26/05/2025
    * @last modified by    : 27/05/2025
    * @last modified on    : 
    */
    public class FeedbackWrapper {
        @AuraEnabled public List<Feedback__c> feedbacks {get; set;}
        @AuraEnabled public Map<String, String> feedbackCategories {get; set;}
    }
    @AuraEnabled(cacheable=true)
    public static FeedbackWrapper getFeedbackOnLoadData(String accId) {
        System.debug('accId ====> ' + accId);
        FeedbackWrapper wrap = new FeedbackWrapper();
        try {
            wrap.feedbackCategories = getPicklistValue('Feedback__c', 'Feedback_Category__c');
            if(accid == null || accId == ''){
                return wrap;
            }
            List<Feedback__c> feedbacks =  [SELECT Id, Name, Comments__c, Feedback_Category__c, Account__c, Suggestion_for_Improvement__c, CreatedDate FROM Feedback__c WHERE Account__c =: accId ORDER BY CreatedDate DESC];
            wrap.feedbacks = feedbacks;
            return wrap;
        } catch (Exception e) {
            System.debug('Error fetching feedbacks===> ' + e.getMessage() + ' at Line Number ===> ' + e.getLineNumber());
            return wrap;
        }
    }

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 27/05/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    @AuraEnabled
    public static String saveFeedback(Feedback__c feedback, String accId) {
        System.debug('feedback ===> ' + feedback);
        if(String.isBlank(accId) || accId =='' || feedback == null){
            return 'accId or feedback is null';
        }
        try {
            feedback.Account__c = accId;
            insert feedback;
            Account acc = [SELECT Id, Name, OwnerId, Owner.Name, Owner.FirstName, Owner.LastName, Owner.Email FROM Account WHERE Id =: accId];
            String instanceURL = System.Label.Instance_URL;
            OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
            EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'New_Feedback_Email' LIMIT 1];
            List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            String htmlBody = template.HtmlValue;
            htmlBody = htmlBody
                .replace('{!Feedback__c.Comments__c}', feedback.Comments__c != null ? feedback.Comments__c : '')
                .replace('{!Feedback__c.Id}', feedback.Id != null ? feedback.Id : '')
                .replace('{!Label.Instance_URL}', instanceURL != null ? instanceURL : '')
                .replace('{!Feedback__c.Feedback_Category__c}', feedback.Feedback_Category__c != null ? feedback.Feedback_Category__c : '')
                .replace('{!Feedback__c.CreatedBy.Name}', UserInfo.getName() != null ? UserInfo.getName() : '')
                .replace('{!Feedback__c.today}', System.today().format())
                .replace('{!Account.Owner}', acc.Owner.FirstName != null ? acc.Owner.FirstName + ' ' + acc.Owner.LastName : acc.Owner.LastName);
            String subject = template.Subject
                .replace('{!Account.Name}', acc.Name != null ? acc.Name : '');
            mail.setToAddresses(new List<String> { acc.Owner.Email });
            mail.setTemplateId(template.Id);
            mail.setSubject(subject);
            mail.setHtmlBody(htmlBody);
            mail.setOrgWideEmailAddressId(oweaList[0].Id);
            mail.setSaveAsActivity(true);
            mail.setWhatId(feedback.Id);
            emails.add(mail);
            if (!emails.isEmpty()) {
                System.debug('Sending ' + emails.size() + ' emails.');
                Messaging.sendEmail(emails);
            } else {
                System.debug('No emails to send.');
            }
            return 'Success';
        } catch (Exception e) {
            System.debug('Error saving feedbacks===> ' + e.getMessage() + ' at Line Number ===> ' + e.getLineNumber());
            return e.getMessage();
        }
    }

    // -----------------------------------------ADDRESS BOOK----------------------------------------------

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 29/06/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    @AuraEnabled
    public static List<Address__c> getAddressBookList(String accId) {
        System.debug('accId===> ' + accId);
        try {
            if (!String.isBlank(accId)) {
                List<Address__c> addressList = [SELECT Id, Customer_First_Name__c, Customer_Last_Name__c, Customer_Phone__c, Account__c, Name, Shipping_Address__c, Type__c FROM Address__c WHERE Account__c =: accId];
                System.debug('addressList===> ' + addressList);
                return addressList;
            } else {
                System.debug('Account Id is blank' + accId);
                return null;
            }
        } catch (Exception e) {
            System.debug('Error fetching Address Books===> ' + e.getMessage() + ' at Line Number ===> ' + e.getLineNumber());
            return null;
        }
    }

    /*
    * @author              : Darshitha
    * @created on          : 09/07/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    @AuraEnabled
    public static String fetchAddressFromLatLong(Double latitude, Double longitude) {
        try {
            String accessToken = Label.mapBoxAccessToken;
            String endpoint = 'https://api.mapbox.com/geocoding/v5/mapbox.places/' + 
                                longitude + ',' + latitude + '.json?access_token=' + accessToken;

            HttpRequest req = new HttpRequest();
            req.setEndpoint(endpoint);
            req.setMethod('GET');

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                return res.getBody();
            } else {
                return 'Error: HTTP ' + res.getStatusCode() + ' - ' + res.getStatus();
            }
        } catch (Exception e) {
            System.debug('error ===> ' + e.getLineNumber() + ' ===> ' + e.getMessage());
            return 'Exception: ' + e.getMessage();
        }
    }

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 09/07/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    @AuraEnabled
    public static string addNewAddress(Address__c address){
        try {
            System.debug('address ---> ' + address);
            if(address.Shipping_Address__CountryCode__s != null || address.Shipping_Address__CountryCode__s != ''){
                address.Shipping_Address__CountryCode__s = UtilityClass.getCode(address.Shipping_Address__CountryCode__s, Address__c.Shipping_Address__CountryCode__s);
            }
            if(address.Shipping_Address__StateCode__s != null || address.Shipping_Address__StateCode__s != ''){
                address.Shipping_Address__StateCode__s = UtilityClass.getCode(address.Shipping_Address__StateCode__s, Address__c.Shipping_Address__StateCode__s);
            }
            upsert address;
            return 'Success';
        } catch (Exception e) {
            System.debug('Error while adding new address ---> ' + e.getMessage() + ' at line ---> ' + e.getLineNumber());
            return 'Error while adding new address ---> ' + e.getMessage() + ' at line ---> ' + e.getLineNumber();
        }
    }

    @AuraEnabled
    public static String deleteAddress(String addrId) {
        System.debug('addrId ---> ' + addrId);
        try{
            Address__c addr = new Address__c(
                Id = addrId
            );
            delete addr;
            return 'Success';
        } catch(Exception e) {
            System.debug('Error while deleting address ---> ' + e.getMessage() + ' at line ---> ' + e.getLineNumber());
            return 'Error while deleting address ---> ' + e.getMessage() + ' at line ---> ' + e.getLineNumber();
        }
    }
    // -----------------------------------------DOCUMENTS----------------------------------------------

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 03/07/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    @AuraEnabled
    public static Map<String, List<Sub_Document__c>> getAccountDocuments(Id accountId) {
        Map<String, List<Sub_Document__c>> docMap = new Map<String, List<Sub_Document__c>>();
        try {
            List<Document__c> folders = [
                SELECT Id, Name, (SELECT Id, Name, File_Url__c FROM Sub_Documents__r ORDER BY CreatedDate DESC)
                FROM Document__c
                WHERE Account__c = :accountId
            ];
            for (Document__c doc : folders) {
                docMap.put(doc.Name, doc.Sub_Documents__r);
            }
            return docMap;
        } catch (Exception e) {
            System.debug('Error fetching documents and sub-documents ===> ' + e.getMessage() + ' at Line Number ===> ' + e.getLineNumber());
            return null;
        }
    }

    // --------------------------------------UTILITY METHODS----------------------------------------------

    /*
    * @author              : Vikash Kumar Prajapat
    * @created on          : 26/05/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    public static Map<String, String> getPicklistValue(String objName, String fieldName) {
        Map<String, String> picklistValues = new Map<String, String>();
        if (String.isBlank(objName) || String.isBlank(fieldName)) {
            System.debug('Object or field name is blank');
            return picklistValues;
        }
        try {
            Schema.SObjectType sObjType = Schema.getGlobalDescribe().get(objName);
            if (sObjType == null) {
                System.debug('No SObject type found for name: ' + objName);
                return picklistValues;
            }
            Schema.DescribeSObjectResult describeResult = sObjType.getDescribe();
            Schema.SObjectField field = describeResult.fields.getMap().get(fieldName);
            if (field == null) {
                System.debug('No SObject field found for name: ' + fieldName);
                return picklistValues;
            }
            for (Schema.PicklistEntry entry : field.getDescribe().getPicklistValues()) {
                if (entry.isActive()) {
                    picklistValues.put(entry.getLabel(), entry.getValue()); // or reverse if needed
                }
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
        }
        return picklistValues;
    }
     // --------------------------------------UTILITY METHODS----------------------------------------------

    /*
    * @author              : Chenchulakshmi B
    * @created on          : 28/07/2025
    * @last modified by    : 
    * @last modified on    : 
    */
    public class BlogsWrapper{
        @AuraEnabled public List<Blog__c> listOfBlogs {get;set;}
        @AuraEnabled public Map<String ,List<String>> blogIdByImageUrl {get;set;}
    }
    @AuraEnabled
    public static BlogsWrapper getBlogs(){
        BlogsWrapper wrap=new BlogsWrapper();
        wrap.listOfBlogs=new List<Blog__c>();
        wrap.blogIdByImageUrl=new Map<String,List<String>>();
        Set<String> blogIdSet=new Set<String>();
        Map<String,String> docIdByBlogId=new Map<String,String>();
        Set<String> allDocIds=new Set<String>();
        Map<String,List<String>> blogToImageUrls=new Map<String,List<String>>();
        String baseUrl = URL.getOrgDomainUrl().toExternalForm().replace('salesforce','site') + '/sfc/servlet.shepherd/version/download/';

        try {
                List<Blog__c> blogs= [SELECT Id,Name,Description__c,Title__c, CreatedDate FROM Blog__c] ;
                for(Blog__c blog:blogs){
                   blogIdSet.add(blog.Id);
                }
                System.debug('blogIdSet==========>'+blogIdSet);
                if (!blogIdSet.isEmpty()) {
                    List<ContentDocumentLink> cdLinks = [SELECT LinkedEntityId, ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId IN:blogIdSet];
                    System.debug('cdLinks==========>'+cdLinks);
                    for (ContentDocumentLink cdl : cdLinks) {
                        docIdByBlogId.put(cdl.ContentDocumentId, cdl.LinkedEntityId);
                        allDocIds.add(cdl.ContentDocumentId);
                    }
                    System.debug('docIdByBlogId==========>'+docIdByBlogId);
                    System.debug('allDocIds==========>'+allDocIds);
                    if(!allDocIds.isEmpty()) {
                         List<ContentVersion> latestVersions = [SELECT Id, ContentDocumentId, ContentDocument.CreatedDate, FileType FROM ContentVersion WHERE ContentDocumentId IN :allDocIds AND IsLatest = true ORDER BY ContentDocument.CreatedDate DESC];
                         System.debug('latestVersions==========>'+latestVersions);
                         for (ContentVersion cv : latestVersions) {
                         if (cv.FileType == 'PNG' || cv.FileType == 'JPG' || cv.FileType == 'GIF') {
                            String blogId = docIdByBlogId.get(cv.ContentDocumentId);
                            if (String.isNotBlank(blogId)) {
                                if (!blogToImageUrls.containsKey(blogId)) blogToImageUrls.put(blogId, new List<String>());
                                blogToImageUrls.get(blogId).add(baseUrl + cv.Id);
                            }
                           }
                        }
                    }
                }
                System.debug('blogs==========>'+blogs);
                System.debug('blogToImageUrls==========>'+blogToImageUrls);
            wrap.listOfBlogs=blogs;
            wrap.blogIdByImageUrl=blogToImageUrls;
            return wrap;
           
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
    //Validating estimate on all products
    public class EstimateItemsWrapper{
        @AuraEnabled public Map<String,Decimal> estimateListPriceList {get;set;}
        @AuraEnabled public List<QuoteLineItem> estimateLineItemList {get;set;}
        // @AuraEnabled public Address estimateShippingAddress {get; set;}
        // @AuraEnabled public Address estimateBillingAddress {get; set;}
        @AuraEnabled public Map<String ,List<Address>> addressessMap {get;set;}
        @AuraEnabled public String isPresent {get;set;}
    }
    @AuraEnabled
    public static EstimateItemsWrapper ValidateEstimate(String estimate,String accId){
        try {
            EstimateItemsWrapper wrap = new EstimateItemsWrapper();
            wrap.estimateListPriceList = new Map<String,Decimal>();
            wrap.addressessMap = new Map<String ,List<Address>>();
            wrap.estimateLineItemList = new List<QuoteLineItem>();
            List<Account> endUsers = [SELECT Id, Channel_Partner__c FROM Account WHERE Channel_Partner__c = :accId];
            Set<Id> endUserIds = new Set<Id>();
            for(Account acc : endUsers) {
                endUserIds.add(acc.Id);
            }
            endUserIds.add(accId);
            System.debug('Account Id set========>'+endUserIds);
            List<Quote> quotesList = [SELECT Id,Name,QuoteNumber,ShippingAddress, BillingAddress FROM Quote WHERE Id =:estimate LIMIT 1];
            List<Quote> estimateList=[SELECT Id,Name,QuoteNumber,ShippingAddress, BillingAddress FROM Quote WHERE Id =:estimate AND ExpirationDate >= TODAY AND AccountId IN:endUserIds LIMIT 1 ];
            List<Account> acc = [SELECT Id, BillingAddress, ShippingAddress,Project__c FROM Account WHERE Id =: accId LIMIT 1];
            if(estimateList.size()>0){
                List<QuoteLineItem> lineItemsList=[SELECT Id, QuoteId, ListPrice, UnitPrice, Product2Id, Quantity FROM QuoteLineItem  WHERE QuoteId =:estimateList[0].Id];
                if(!lineItemsList.isEmpty()){
                    wrap.estimateLineItemList = lineItemsList;
                    for(QuoteLineItem lineItem:lineItemsList){
                        wrap.estimateListPriceList.put(lineItem.Product2Id,lineItem.ListPrice);
                    }
                }

                List<Address__c> accShippaddressList = [SELECT Id, Shipping_Address__c, Account__c, CreatedDate FROM Address__c WHERE Account__c =: accId ORDER BY CreatedDate];
                List<Address> accShiList=new List<Address>();                
                if(!accShippaddressList.isEmpty()){
                   for(Address__c accShippaddress:accShippaddressList){
                        if(accShippaddress.Shipping_Address__c!=null){
                        accShiList.add(accShippaddress.Shipping_Address__c);
                        }
                    }
                }
                if(acc[0].ShippingAddress != null){
                    accShiList.add(acc[0].ShippingAddress);
                }
                
                List<Project__c> projectList=[SELECT Id,Project_Location__c FROM Project__c  WHERE Id=:acc[0].Project__c LIMIT 1];
                if(!projectList.isEmpty()){
                    wrap.addressessMap.put('Project',new List<Address>{projectList[0].Project_Location__c});
                }
                System.debug('Account Address List=====>'+accShiList);
                System.debug('Account Address Size=====>'+accShiList.size());
                wrap.addressessMap.put('Account',accShiList);
                wrap.addressessMap.put('Estimate Shipping',new List<Address>{estimateList[0].ShippingAddress});
                wrap.addressessMap.put('Estimate Billing',new List<Address>{estimateList[0].BillingAddress});
                System.debug('Estimate shipping Address==========>'+estimateList[0].ShippingAddress);
                System.debug('Estimate billing Address==========>'+estimateList[0].BillingAddress);

                wrap.isPresent='success';
                return wrap;
            }
            List<Account> accList=[SELECT Id,Name,OwnerId,Owner.Name,Owner.LastName,Owner.FirstName,Owner.Email FROM Account  WHERE Id =:accId];
            List<AccountTeamMember> accTeamMemList = [Select Id,User.FirstName,User.LastName,User.Email,User.Name,User.UserRole.Name from AccountTeamMember WHERE AccountId =: accId and (User.UserRole.Name = 'Solution Consultant' OR User.UserRole.Name = 'Specification Consultant') limit 1];
            System.debug('Account Team Member List=====>'+accTeamMemList);
            if(!accList.isEmpty() && !accTeamMemList.isEmpty()){
                EmailTemplate tmpl = [
                    SELECT Id, HtmlValue,Subject
                    FROM EmailTemplate 
                    WHERE DeveloperName = 'Estiamte_Invalid_Escalation_to_Manager' 
                    LIMIT 1
                    ];
                String body = tmpl.HtmlValue;
                String subject = tmpl.Subject;
                OrgWideEmailAddress[] oweaList = [
                    SELECT Id 
                    FROM OrgWideEmailAddress  
                    ORDER BY CreatedDate DESC 
                    LIMIT 1
                ];
                Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
                String accountId = System.URL.getOrgDomainUrl().toExternalForm() + '/' +accId;
                body = body.replace('{!Account.Owner}', accList[0].Owner.FirstName + ' ' + accList[0].Owner.LastName);
                body = body.replace('{!Account.Name}', accList[0].Name);
                body = body.replace('{!Account.estimate}',quotesList[0].QuoteNumber);
                body = body.replace('{Account.manager}', accTeamMemList[0].User.FirstName + ' ' + accTeamMemList[0].User.LastName);
                body = body.replace('{!URLFOR($Action.Account.View, Account.Id)}', accountId);
                subject = subject.replace('{!Account.Name}', accList[0].Name);
                mail.setHtmlBody(body); 
                mail.setSubject(subject);
                mail.setOrgWideEmailAddressId(oweaList[0].Id);
                mail.setToAddresses(new String[]{accTeamMemList[0].User.Email});
                mail.setSaveAsActivity(true);
                mail.setWhatId(quotesList[0].Id);
                Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });

                System.debug('Email Sent to Manager: ' + accTeamMemList[0].User.Name + ' | Email: ' + accTeamMemList[0].User.Email);
                wrap.isPresent='fail';
                return wrap;
            }
            wrap.isPresent='fail';
            return wrap;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
    // Estimte Validation
    @AuraEnabled
    public static string checkEstimateValidation(String estimate,String accId){
        try {
            List<Quote> estimateList=[SELECT Id,Name,QuoteNumber,ShippingAddress FROM Quote WHERE QuoteNumber =:estimate AND ExpirationDate >= TODAY AND Synced__c=True AND AccountId=:accId LIMIT 1];
            if(!estimateList.isEmpty()){
                return 'valid';
            }
            return 'invalid';
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    // get addressess for o5 and 22 (Account,Project)
    public class AccProjAddressWrapper{
        @AuraEnabled public Map<String ,List<Address>> addressessMap {get;set;}
    }
    @AuraEnabled
    public static AccProjAddressWrapper  getAddressessOf05and22(String accId){
        try {
            AccProjAddressWrapper wrap= new AccProjAddressWrapper();
            wrap.addressessMap=new Map<String ,List<Address>>();
            List<Account> acc = [SELECT Id, BillingAddress, ShippingAddress,Project__c FROM Account WHERE Id =: accId LIMIT 1];
            if(!acc.isEmpty()){
                List<Address__c> accShippaddressList = [SELECT Id, Shipping_Address__c, Account__c, CreatedDate FROM Address__c WHERE Account__c =: accId ORDER BY CreatedDate];
                List<Address> accShiList=new List<Address>();                
                if(!accShippaddressList.isEmpty()){
                for(Address__c accShippaddress:accShippaddressList){
                        if(accShippaddress.Shipping_Address__c!=null){
                        accShiList.add(accShippaddress.Shipping_Address__c);
                        }
                    }
                }
                if(acc[0].ShippingAddress != null){
                    accShiList.add(acc[0].ShippingAddress);
                }
                
                List<Project__c> projectList=[SELECT Id,Project_Location__c FROM Project__c  WHERE Id=:acc[0].Project__c LIMIT 1];
                if(!projectList.isEmpty()){
                    if(projectList[0].Project_Location__c!=null){
                        wrap.addressessMap.put('Project',new List<Address>{projectList[0].Project_Location__c});
                    }
                }
                System.debug('Account Address List=====>'+accShiList);
                System.debug('Account Address Size=====>'+accShiList.size());
                wrap.addressessMap.put('Account Billing',new List<Address>{acc[0].BillingAddress});
                wrap.addressessMap.put('Account',accShiList);
            }
            return wrap;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
     // saving estimate on order 
    @AuraEnabled
    public static void saveDivisionalCodeOnSalesIndent(String accId,String divisionCode,String estimate){
        try {

        List<Order> orders = [SELECT Id, Status, AccountId, Pricebook2Id, Pricebook2.Name, CurrencyIsoCode
                            FROM Order
                            WHERE AccountId = :accId
                            AND Status = 'Draft'
                            LIMIT 1];

            if(!orders.isEmpty()){
            if(divisionCode !=null && divisionCode !=''){
                List<Pricebook2> pricebooks=[SELECT Id,Name FROM Pricebook2 WHERE Name=:divisionCode LIMIT 1];
                if(!pricebooks.isEmpty()){
                    orders[0].Pricebook2Id = pricebooks[0].Id;
                }
                    List<Quote> estimateList=[SELECT Id,Name,QuoteNumber,ShippingAddress FROM Quote WHERE QuoteNumber =:estimate LIMIT 1];
                    if(!estimateList.isEmpty()){
                    orders[0].QuoteId = estimateList[0].Id;
                        
                    }
                }
            }
            update orders[0];
            System.debug('Order Id=====>'+orders[0]);
            
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
    // Getting prices from pricebook and estimate of draft order
    public class pricesWrapper{
        @AuraEnabled public Map<String,Decimal> priceMap {get;set;}
        @AuraEnabled public String divisionCodeExist {get;set;}
        @AuraEnabled public String productFamily {get;set;}
        @AuraEnabled public Map<String,String> prodFamilyPickValues {get;set;}
        @AuraEnabled public String quoteId {get;set;}
        @AuraEnabled public String endUserId { get; set; }
        @AuraEnabled public Integer numberItemsInCart { get; set; }
    }
    @AuraEnabled
    public static pricesWrapper getPricesOfProducts(String accId,User loggedUser,String divisionCode){
        try {
            pricesWrapper wrap=new pricesWrapper();
            wrap.priceMap=new Map<String,Decimal>();
            wrap.divisionCodeExist='-';
            wrap.productFamily = '-';
            wrap.quoteId = null;
            wrap.endUserId = null;
            wrap.numberItemsInCart = 0;
            wrap.prodFamilyPickValues = new Map<String,String>();
            List<QuoteLineItem> estimateLineList=new List<QuoteLineItem>();
            List<PricebookEntry> pricebookEntries=new List<PricebookEntry>();

            List<Order> orders = [SELECT Id, Status, AccountId, Pricebook2Id, Pricebook2.Name,QuoteId,CurrencyIsoCode,Product_Family__c,End_User__c   FROM Order WHERE AccountId = :accId AND Status = 'Draft' LIMIT 1];
            

            if(!orders.isEmpty()) {
                if(orders[0].QuoteId!=null){                
                    List<Quote> estimateList=[SELECT Id,Name,QuoteNumber,ShippingAddress FROM Quote WHERE Id =: orders[0].QuoteId LIMIT 1];
                    if(!estimateList.isEmpty()){
                        estimateLineList=[SELECT Id, ListPrice, UnitPrice, Product2Id   FROM QuoteLineItem WHERE QuoteId =: estimateList[0].Id];
                    }
                }
                if(orders[0].Pricebook2Id!=null){
                    wrap.divisionCodeExist = (orders[0].Pricebook2 != null && !String.isBlank(orders[0].Pricebook2.Name))
                        ? orders[0].Pricebook2.Name
                        : '-';
                    
                    
                    pricebookEntries= [SELECT Id,Product2Id,UnitPrice,Pricebook2Id  FROM PricebookEntry WHERE Pricebook2Id =:orders[0].Pricebook2Id AND CurrencyIsoCode = :loggedUser.DefaultCurrencyIsoCode];
                }
                wrap.productFamily = orders[0].Product_Family__c != null ? orders[0].Product_Family__c : '-';
                wrap.quoteId =orders[0].QuoteId;
                wrap.endUserId = orders[0].End_User__c;
                wrap.numberItemsInCart = [SELECT Id, OrderId, Order.AccountId, Order.Status FROM OrderItem WHERE Order.AccountId = :accId AND Order.Status = 'Draft'].size();
            }
            if(String.isNotBlank(divisionCode) && divisionCode.length()>1 &&(orders.isEmpty() || orders[0].Pricebook2Id==null)){
                pricebookEntries= [SELECT Id,Product2Id,UnitPrice,Pricebook2Id  FROM PricebookEntry WHERE Pricebook2.Name =:divisionCode AND CurrencyIsoCode = :loggedUser.DefaultCurrencyIsoCode];
            }
            if(!pricebookEntries.isEmpty()){
                System.debug('pricebookEntries==>'+pricebookEntries);
                System.debug('pricebookEntries==>'+pricebookEntries.size());
                for(PricebookEntry pricebookEntry:pricebookEntries){
                    if(pricebookEntry.Product2Id!=null){
                        wrap.priceMap.put(pricebookEntry.Product2Id,pricebookEntry.UnitPrice);
                    }
                }
            }
                if(!estimateLineList.isEmpty()){
                    System.debug('estimateLineList==>'+estimateLineList);
                    System.debug('estimateLineList==>'+estimateLineList.size());
                for(QuoteLineItem lineItem:estimateLineList){
                    if(lineItem.Product2Id!=null){
                        wrap.priceMap.put(lineItem.Product2Id,lineItem.UnitPrice);
                    }
                }
            }
            System.debug('wrap.priceMap==>'+wrap.priceMap);
            System.debug('wrap.priceMap==>'+wrap.priceMap.size());
            System.debug('wrap.priceMap==>'+wrap.priceMap.isEmpty());
            System.debug('wrap.prdivisionCodeExistce==>'+wrap.divisionCodeExist);
            System.debug('wrap.productFamily==>'+wrap.productFamily);
            System.debug('warp.quoteId===>'+wrap.quoteId);

            Schema.DescribeFieldResult F2 = Order.Product_Family__c .getDescribe();
            List<Schema.PicklistEntry> P2 = F2.getPicklistValues();
            System.debug('P2 ---> ' + P2);
            for(Schema.PicklistEntry p: P2) {
                if(!wrap.prodFamilyPickValues.containsKey(p.getLabel())) {
                    wrap.prodFamilyPickValues.put(p.getLabel(), p.getValue());
                }
            }
            System.debug('prodFamilyPickValues ---> ' + wrap.prodFamilyPickValues);

            return wrap;
        } catch (Exception e) {
            System.debug('Error ===> '+e.getMessage()+' at line number ===> '+e.getLineNumber());
            throw new AuraHandledException('line number-->'+e.getLineNumber()+'message-->'+e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<Project__c> getProjectsRelatedToAcc(Id accId) {
        try {
            List<Project__c> projectList = new List<Project__c>();
            List<Account> acc = [ SELECT Id, Project__c FROM Account WHERE Id = :accId LIMIT 1 ];
            Set<Id> projectIds = new Set<Id>();
            if (acc[0].Project__c != null) {
                projectIds.add(acc[0].Project__c);
            }

            for (Associated_Account__c assoc : [ SELECT Project__c FROM Associated_Account__c WHERE Account__c = :accId ]) {
                if (assoc.Project__c != null) {
                    projectIds.add(assoc.Project__c);
                }
            }
            if (!projectIds.isEmpty()) {
                projectList = [ SELECT Id, Name FROM Project__c WHERE Id IN :projectIds ];
            }

            return projectList;
        } catch (Exception e) {
            System.debug('Error ===> ' + e.getMessage() + ' at line ' + e.getLineNumber());
            throw new AuraHandledException('Error on line ' + e.getLineNumber() + ': ' + e.getMessage());
        }
    }
    public class QuoteWrapper{
        @AuraEnabled public List<Quote> quotesList;
        @AuraEnabled public List<Project__c> projectsList;
        @AuraEnabled public Integer numberItemsInCart { get; set; }

    }
    @AuraEnabled(cacheable=false)
    public static QuoteWrapper getQuotesOnLoad(String accId){
        try {
            QuoteWrapper wrap=new QuoteWrapper();
            List<Quote> quotesList=new List<Quote>();
            List<Project__c> projectsList=new List<Project__c>();
            Set<String> accIdSet=new Set<String>();
            if(String.isNotBlank(accId)){
                List<Account> endUsersList=[SELECT Id,Name,Channel_Partner__c FROM Account WHERE Channel_Partner__c=:accId];
                for(Account acc:endUsersList){
                    accIdSet.add(acc.Id);
                }
                accIdSet.add(accId);
                if(!accIdSet.isEmpty()){
                    quotesList=[SELECT Id,AccountId, BillingAddress, ShippingAddress, ExpirationDate,QuoteNumber,Opportunity.Project__c,Opportunity.Project__r.Name,Total_Remaining_Quantity__c  FROM Quote WHERE AccountId IN:accIdSet];
                }
                List<Associated_Account__c> assAccsList =[SELECT Id,Project__r.Name,Project__c FROM Associated_Account__c WHERE Associated_Account__c IN  :accIdSet AND Project__c !=null];
                Set<Id> projsIdSet = new Set<Id>();
                if(!assAccsList.isEmpty()){
                    for(Associated_Account__c asAcc :assAccsList){
                        projsIdSet.add(asAcc.Project__c);
                    }
                    projectsList=[SELECT Id,Name FROM Project__c WHERE Id  IN:projsIdSet];
                }
            }
            wrap.numberItemsInCart = [SELECT Id, OrderId, Order.AccountId, Order.Status FROM OrderItem WHERE Order.AccountId = :accId AND Order.Status = 'Draft'].size();
            System.debug('quotesList==>'+quotesList);
            System.debug('projectsList==>'+projectsList);
            wrap.projectsList=projectsList;
            wrap.quotesList=quotesList;
            System.debug('quotesList====>'+wrap.quotesList);
            System.debug('projectsList==>'+wrap.projectsList);
            return wrap;
        } catch (Exception e) {
            System.debug('Error ===> '+e.getMessage()+' at line number ===> '+e.getLineNumber());
            throw new AuraHandledException(e.getMessage());
        }
    }
    @AuraEnabled
    public static void createOrderWithSelectedQuoteLIneItems(String accId,String quoteId,String projectId){
       try{
         System.debug('AccountId==============>'+accId);
        System.debug('quoteId==============>'+quoteId);
        System.debug('projectId==============>'+projectId);
        
        if(String.isNotBlank(accId) && String.isNotBlank(quoteId) && String.isNotBlank(projectId)){
            Order order=new Order();
            List<Quote> quotes=[SELECT Id,QuoteNumber,ShippingAddress,BillingAddress,ShippingStreet,ShippingCity,ShippingState,ShippingPostalCode,ShippingCountry,BillingStreet,BillingCity,BillingState,BillingPostalCode,BillingCountry,Pricebook2Id,(SELECT Id,PricebookEntryId,Source_Warehouse__c,Product2.Weight_per_Unit__c,Quantity,QuoteId,ListPrice,UnitPrice,Remaining_Quantity__c FROM QuoteLineItems WHERE Remaining_Quantity__c>0 ) FROM Quote WHERE Id=:quoteId LIMIT 1];
            List<Order> orders=[SELECT Id,Name,EffectiveDate,Project__c,BillingAddress,ShippingAddress,ShippingStreet,ShippingCity,ShippingState,ShippingPostalCode,ShippingCountry,BillingStreet,BillingCity,BillingState,BillingPostalCode,BillingCountry,QuoteId,AccountId,Status,Pricebook2Id ,(SELECT Id FROM OrderItems) FROM Order WHERE Status ='draft' AND AccountId=:accId LIMIT 1];
            if(!orders.isEmpty()){
                if(orders[0].OrderItems.isEmpty()){
                    delete orders[0].OrderItems;
                    System.debug('Order Items deleted Succeefully');
                }
                order.Id=orders[0].Id;
                order.Pricebook2Id=quotes[0].Pricebook2Id;
                order.Project__c=projectId;
                order.QuoteId=quoteId;
                order.BillingStreet=quotes[0].BillingStreet;
                order.BillingCity=quotes[0].BillingCity;
                order.BillingState=quotes[0].BillingState;
                order.BillingPostalCode=quotes[0].BillingPostalCode;
                order.BillingCountry =quotes[0].BillingCountry ;
                order.ShippingStreet=quotes[0].ShippingStreet;
                order.ShippingCity=quotes[0].ShippingCity;
                order.ShippingState=quotes[0].ShippingState;
                order.ShippingPostalCode=quotes[0].ShippingPostalCode;
                order.ShippingCountry=quotes[0].ShippingCountry;
                System.debug('Billing Address============>'+quotes[0].BillingAddress);
                System.debug('Shipping Address==========>'+quotes[0].ShippingAddress);
                update order;
            }else{
                order.Pricebook2Id=quotes[0].Pricebook2Id;
                order.QuoteId=quoteId;
                order.AccountId = accId != null && accId != ''?accId:null;
                order.Status = 'Draft';
                order.DMS_Order__c = true;
                order.Project__c = projectId != null && projectId != '' ? projectId : null;
                order.EffectiveDate  = System.today();
                order.BillingStreet=quotes[0].BillingStreet;
                order.BillingCity=quotes[0].BillingCity;
                order.BillingState=quotes[0].BillingState;
                order.BillingPostalCode=quotes[0].BillingPostalCode;
                order.BillingCountry =quotes[0].BillingCountry ;
                order.ShippingStreet=quotes[0].ShippingStreet;
                order.ShippingCity=quotes[0].ShippingCity;
                order.ShippingState=quotes[0].ShippingState;
                order.ShippingPostalCode=quotes[0].ShippingPostalCode;
                order.ShippingCountry=quotes[0].ShippingCountry;

                System.debug('Billing Address============>'+quotes[0].BillingAddress);
                System.debug('Shipping Address==========>'+quotes[0].ShippingAddress);

                insert order;
            }
            if(quotes[0].QuoteLineItems.isEmpty()){
                return;
            }
            List<OrderItem> orderItemsToInsert=new List<OrderItem>();
            for(QuoteLineItem quote:quotes[0].QuoteLineItems){
                OrderItem oi=new OrderItem();
                oi.OrderId = order.Id;
                oi.PricebookEntryId=quote.PricebookEntryId;
                oi.Product2Id = quote.Product2Id;
                oi.Total_Weight_kg__c =quote.Product2.Weight_per_Unit__c!=null?(quote.Product2.Weight_per_Unit__c)*(quote.Quantity):0;
                oi.Quantity=quote.Remaining_Quantity__c ;
                oi.UnitPrice=quote.UnitPrice;
                oi.ListPrice=quote.ListPrice;
                oi.Source_Warehouse__c=quote.Source_Warehouse__c;

                orderItemsToInsert.add(oi);
            }
            if(!orderItemsToInsert.isEmpty()){
                insert orderItemsToInsert;
            } 
            
        }
        }catch(Exception e){
            System.debug('Error Occured =========>'+e.getLineNumber()+'=========>'+e.getMessage());
        }

    }
        // ---------SENDING OTP TO DEALER EMAIL -----------------//
    public class OTPWrapper{
        @AuraEnabled public String msg {set;get;}
        @AuraEnabled public String otp {set;get;}
        @AuraEnabled public String email {set;get;}
    }
    @AuraEnabled
    public static OTPWrapper sendOTPToDealerEmail(String draftOrderId){
        try {
            OTPWrapper wrap = new OTPWrapper();
            System.debug('draftOrderId -----------> '+draftOrderId);
            if(String.isNotBlank(draftOrderId)){
                String dealerEmail = '';
                String accName = '';
                List<Order> ordList = [SELECT Id,AccountId,End_User__c FROM Order WHERE Id = :draftOrderId];
                if(!ordList.isEmpty() && (ordList[0].AccountId !=null || ordList[0].End_User__c !=null)){
                    String accId = ordList[0].End_User__c !=null ? ordList[0].End_User__c : ordList[0].AccountId;
                    List<Account> accList = [SELECT Id,RecordType.DeveloperName,Email__c,Name,Owner.FirstName,Owner.Lastname  FROM Account WHERE Id = :accId ];
                    if(!accList.isEmpty()){
                        dealerEmail = accList[0].Email__c;
                        accName = accList[0].Owner.FirstName +' '+accList[0].Owner.LastName;
                    }
                    
                    if(String.isNotBlank(dealerEmail)){
                        String otp = generateOTP();
                        if(String.isNotBlank(otp)){
                            EmailTemplate tmpl = [
                                SELECT Id, HtmlValue,Subject
                                FROM EmailTemplate 
                                WHERE DeveloperName = 'Order_Verification_Code' 
                                LIMIT 1
                                ];
                            String body = tmpl.HtmlValue;
                            String subject = tmpl.Subject;
                            OrgWideEmailAddress[] oweaList = [
                                SELECT Id 
                                FROM OrgWideEmailAddress  
                                ORDER BY CreatedDate DESC 
                                LIMIT 1
                            ];
                            Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
                            body = body.replace('{!DealerName}', accName);
                            body = body.replace('{!OTP}', otp);
                            
                            mail.setHtmlBody(body); 
                            mail.setSubject(subject);
                            mail.setOrgWideEmailAddressId(oweaList[0].Id);
                            mail.setToAddresses(new String[]{dealerEmail});
                            mail.setSaveAsActivity(false);
                            mail.setWhatId(accId);
                            Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });

                            wrap.msg = 'Success';
                            wrap.otp = otp;
                            wrap.email = dealerEmail;

                            Account account = new Account(Id = accId);
                            account.OTP__c = otp;
                            update account;
                            return wrap;
                        }
                    }
                    wrap.msg = 'Email not found on Account ,Please fill email to proceed';
                    return wrap;
                }
                wrap.msg =  'Account not found';
            }
            return wrap;
        } catch (Exception e) {
            System.debug('Error occured while sending the otp -----> '+e.getMessage() +' At line number ---> '+e.getLineNumber());
            throw new AuraHandledException(e.getMessage());
        }
    }
    public static String generateOTP(){
        Integer len = 6;
        String randStr = '';
        while (randStr.length() < len) {
            Integer num = Math.mod(Math.abs(Crypto.getRandomInteger()), 9);
            randStr += String.valueOf(num);
        }
        SYstem.debug('Generated OTP ---> '+randStr);
        return randStr; 
    }
    @AuraEnabled
    public static void updateOTPOnAccount(String draftOrderId){
        try{
            if(String.isNotBlank(draftOrderId)){
                List<Order> ordList = [SELECT Id,AccountId,End_User__c FROM Order WHERE Id = :draftOrderId];
                if(!ordList.isEmpty() && (ordList[0].AccountId !=null || ordList[0].End_User__c !=null)){
                    String accId = ordList[0].End_User__c !=null ? ordList[0].End_User__c : ordList[0].AccountId;
                    if(String.isNotBlank(accId)){
                        Account acc = new Account(Id = accId);
                        acc.OTP__c = null;
                        update acc;
                    }
                }
            }
        }catch(Exception e){
            System.debug('Error occured while Updating the otp -----> '+e.getMessage() +' At line number ---> '+e.getLineNumber());
            throw new AuraHandledException(e.getMessage());
        }
    }
}