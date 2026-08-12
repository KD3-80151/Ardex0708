@isTest
public class DmsPortal_ControllerTest {

    private static Account createAccount() {
        Account acc = new Account(Name = 'Test Account', Division_Code__c = '05A');
        if (Schema.sObjectType.Account.fields.getMap().containsKey('currencyisocode')) {
            acc.put('CurrencyIsoCode', 'INR');
        }
        insert acc;
        return acc;
    }

    private static Contact createContact(Id accountId) {
        Contact con = new Contact(LastName = 'TestUser', AccountId = accountId);
        insert con;
        return con;
    }
    private static Warehouse_Master__c createWarehouseMaster() {
        Warehouse_Master__c wm = new Warehouse_Master__c(
            Name = 'Test Warehouse'
        );
        insert wm;
        return wm;
    }

   private static Warehouse_Inventory__c createWarehouse(Product2 p) {
        Warehouse_Master__c wm = createWarehouseMaster();
    
        Warehouse_Inventory__c wh = new Warehouse_Inventory__c(
            Product__c = p.Id,
            Warehouse_Master__c = wm.Id
        );
    
        insert wh;
        return wh;
    }
    private static User createPortalUser(Id contactId) {
        List<Profile> profiles = [
            SELECT Id FROM Profile
            WHERE Name = 'Customer Community User'
            LIMIT 1
        ];
        if (profiles.isEmpty()) {
            System.debug('Community profile not available in this org — skipping portal user creation.');
            return null;
        }
        User u = new User(
            Username          = 'portaltest' + System.currentTimeMillis() + '@testorg.com',
            Email             = 'portaltest@testorg.com',
            Alias             = 'ptuser',
            LastName          = 'PortalUser',
            CommunityNickname = 'ptuser' + System.currentTimeMillis(),
            ProfileId         = profiles[0].Id,
            ContactId         = contactId,
            TimeZoneSidKey    = 'Asia/Kolkata',
            LocaleSidKey      = 'en_US',
            EmailEncodingKey  = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert u;
        return u;
    }

    private static Product2 createProduct(String family) {
        Product2 p = new Product2(
            Name   = 'Test Product ' + family,
            Family = family,
            IsActive = true
        );
        insert p;
        return p;
    }

    private static Pricebook2 createPricebook(String name) {
        Pricebook2 pb = new Pricebook2(Name = name, IsActive = true);
        insert pb;
        return pb;
    }

    private static PricebookEntry createPricebookEntry(Id pricebook2Id, Id product2Id, String currCode) {
        PricebookEntry stdPbe = new PricebookEntry(
            Pricebook2Id = Test.getStandardPricebookId(),
            Product2Id   = product2Id,
            UnitPrice    = 100,
            IsActive     = true
        );
        if (Schema.sObjectType.PricebookEntry.fields.getMap().containsKey('currencyisocode')) {
            stdPbe.put('CurrencyIsoCode', currCode);
        }
        insert stdPbe;
        if (pricebook2Id == Test.getStandardPricebookId()) return stdPbe;

        PricebookEntry pbe = new PricebookEntry(
            Pricebook2Id = pricebook2Id,
            Product2Id   = product2Id,
            UnitPrice    = 150,
            IsActive     = true
        );
        if (Schema.sObjectType.PricebookEntry.fields.getMap().containsKey('currencyisocode')) {
            pbe.put('CurrencyIsoCode', currCode);
        }
        insert pbe;
        return pbe;
    }

    private static Order createOrder(Id accountId, String status, Id pricebook2Id) {
        return createOrder(accountId, status, pricebook2Id, null);
    }

    private static Order createOrder(Id accountId, String status, Id pricebook2Id, Id projectId) {
        Order o = new Order(
            AccountId     = accountId,
            Status        = status,
            EffectiveDate = System.today(),
            Pricebook2Id  = pricebook2Id,
            DMS_Order__c  = true
        );
        if (projectId != null) {
            o.put('Project__c', projectId);
        }
        if (Schema.sObjectType.Order.fields.getMap().containsKey('currencyisocode')) {
            o.put('CurrencyIsoCode', 'INR');
        }
        insert o;
        return o;
    }

    private static OrderItem createOrderItem(Id orderId, Id pbeId, Id product2Id, Decimal qty) {
        OrderItem oi = new OrderItem(
            OrderId          = orderId,
            PricebookEntryId = pbeId,
            Quantity         = qty,
            UnitPrice        = 150
        );
        insert oi;
        return oi;
    }

    private static Invoice__c createInvoice(Id orderId) {
        String validStatus = null;
        for (Schema.PicklistEntry e : Invoice__c.Status__c.getDescribe().getPicklistValues()) {
            if (e.isActive()) { validStatus = e.getValue(); break; }
        }
        Invoice__c inv = new Invoice__c(
            Order__c    = orderId,
            Inv_Date__c = System.today(),
            Amount__c   = 1000,
            Status__c   = validStatus
        );
        insert inv;
        return inv;
    }

    private static Case createCase(Id accountId) {
        String validOrigin = null;
        for (Schema.PicklistEntry e : Case.Origin.getDescribe().getPicklistValues()) {
            if (e.isActive()) { validOrigin = e.getValue(); break; }
        }
        Case c = new Case(
            AccountId = accountId,
            Subject   = 'Test Case',
            Status    = 'New',
            Origin    = validOrigin
        );
        insert c;
        return c;
    }

    private static Address__c createAddress(Id accountId) {
        Address__c addr = new Address__c(
            Account__c                       = accountId,
            Shipping_Address__Street__s      = '100 Test St',
            Shipping_Address__City__s        = 'Bengaluru',
            Shipping_Address__StateCode__s   = 'KA',
            Shipping_Address__PostalCode__s  = '560001',
            Shipping_Address__CountryCode__s = 'IN'
        );
        insert addr;
        return addr;
    }

    private static Scheme__c createScheme(String family) {
        String validGroup = null;
        for (Schema.PicklistEntry e : Scheme__c.Product_Group__c.getDescribe().getPicklistValues()) {
            if (e.isActive()) { validGroup = e.getValue(); break; }
        }
        if (validGroup == null) return null;
        Scheme__c sc = new Scheme__c(
            Product_Group__c  = validGroup,
            Discount__c       = 5,
            Is_Active__c      = true,
            Effective_From__c = System.today().addDays(-5),
            Effective_To__c   = System.today().addDays(30)
        );
        insert sc;
        return sc;
    }

    private static Return__c createReturn(Id orderId) {
        String validStatus = null;
        for (Schema.PicklistEntry e : Return__c.Return_Status__c.getDescribe().getPicklistValues()) {
            if (e.isActive()) { validStatus = e.getValue(); break; }
        }
        String validApproval = null;
        for (Schema.PicklistEntry e : Return__c.Approval_Status__c.getDescribe().getPicklistValues()) {
            if (e.isActive()) { validApproval = e.getValue(); break; }
        }
        Return__c ret = new Return__c(
            Order__c           = orderId,
            Return_Issue__c    = 'Damaged goods',
            Return_Status__c   = validStatus,
            Approval_Status__c = validApproval
        );
        insert ret;
        return ret;
    }

    private static Feedback__c createFeedback(Id accountId) {
        String validCategory = null;
        for (Schema.PicklistEntry e : Feedback__c.Feedback_Category__c.getDescribe().getPicklistValues()) {
            if (e.isActive()) { validCategory = e.getValue(); break; }
        }
        Feedback__c fb = new Feedback__c(
            Account__c           = accountId,
            Comments__c          = 'Great service',
            Feedback_Category__c = validCategory
        );
        insert fb;
        return fb;
    }

    private static Project__c createProject() {
        String validPurpose = null;
        for (Schema.PicklistEntry e : Project__c.Project_Purpose__c.getDescribe().getPicklistValues()) {
            if (e.isActive()) { validPurpose = e.getValue(); break; }
        }
        Project__c proj = new Project__c(
            Name                             = 'Test Project',
            Project_Purpose__c               = validPurpose,
            Project_Location__Street__s      = '100 Test St',
            Project_Location__City__s        = 'Bengaluru',
            Project_Location__StateCode__s   = 'KA',
            Project_Location__PostalCode__s  = '560001',
            Project_Location__CountryCode__s = 'IN'
        );
        insert proj;
        return proj;
    }

    private static Quote createQuote(String name, Id oppId, Id pricebook2Id, Id projectId) {
        Quote q = new Quote(
            Name           = name,
            OpportunityId  = oppId,
            Pricebook2Id   = pricebook2Id,
            ExpirationDate = System.today().addDays(30)
        );
        if (Schema.sObjectType.Quote.fields.getMap().containsKey('project__c') && projectId != null) {
            q.put('Project__c', projectId);
        }
        insert q;
        return q;
    }
    @isTest
    static void testGetSideBarOnLoadData_WithAccount() {
        Account acc = createAccount();
        Contact con = createContact(acc.Id);
        User u = createPortalUser(con.Id);
        if (u == null) {
            System.debug('Community profile not available — skipping portal user sidebar test.');
            return;
        }
        System.runAs(u) {
            Test.startTest();
            DmsPortal_Controller.SideBarDataWrapper result =
                DmsPortal_Controller.getSideBarOnLoadData();
            Test.stopTest();
        }
    }

    @isTest
    static void testGetSideBarOnLoadData_AsInternalUser() {
        Test.startTest();
        DmsPortal_Controller.getSideBarOnLoadData();
        Test.stopTest();
    }
    @isTest
    static void testTopPdts_WithData() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        createOrderItem(o.Id, pbe.Id, p.Id, 10);
        o.Status = 'Activated';
        update o;

        Test.startTest();
        List<DmsPortal_Controller.MyWrapper> result = DmsPortal_Controller.topPdts();
        Test.stopTest();
    }

    @isTest
    static void testTopPdts_NoData() {
        Test.startTest();
        List<DmsPortal_Controller.MyWrapper> result = DmsPortal_Controller.topPdts();
        Test.stopTest();
    }

    @isTest
    static void testGetOrdersOnLoad_WithActivatedOrders() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        createOrderItem(o.Id, pbe.Id, p.Id, 5);
        o.Status = 'Activated';
        update o;

        Test.startTest();
        DmsPortal_Controller.OrderWrapper result =
            DmsPortal_Controller.getOrdersOnLoad(acc);
        Test.stopTest();
    }

    @isTest
    static void testGetOrdersOnLoad_WithDraftOrder() {
        Account acc = createAccount();
        Product2 p = createProduct('Grout');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        createOrder(acc.Id, 'Draft', stdPbId, proj.Id);

        Test.startTest();
        DmsPortal_Controller.OrderWrapper result =
            DmsPortal_Controller.getOrdersOnLoad(acc);
        Test.stopTest();
    }
    @isTest
    static void testCancelOrder_Success() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        createOrderItem(o.Id, pbe.Id, p.Id, 1);
        o.Status = 'Activated';
        update o;

        Test.startTest();
        String result = DmsPortal_Controller.cancelOrder(o.Id, 'Customer Request');
        Test.stopTest();
    }

    @isTest
    static void testCancelOrder_InvalidId() {
        Test.startTest();
        String result = DmsPortal_Controller.cancelOrder('invalidId', 'Test');
        Test.stopTest();
    }
    @isTest
    static void testEditOrder_Success() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        OrderItem oi = createOrderItem(o.Id, pbe.Id, p.Id, 3);
        o.Status = 'Activated';
        update o;
        oi.Quantity = 5;

        Test.startTest();
        String result = DmsPortal_Controller.editOrder(o, new List<OrderItem>{oi});
        Test.stopTest();
    }

    @isTest
    static void testEditOrder_DraftStatus() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        OrderItem oi = createOrderItem(o.Id, pbe.Id, p.Id, 2);
        oi.Quantity = 4;

        Test.startTest();
        String result = DmsPortal_Controller.editOrder(o, new List<OrderItem>{oi});
        Test.stopTest();

    }
    @isTest
    static void testCreateReturn() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        OrderItem oi = createOrderItem(o.Id, pbe.Id, p.Id, 10);
        o.Status = 'Activated';
        update o;

        DmsPortal_Controller.OrderWrap orderWrap = new DmsPortal_Controller.OrderWrap();
        orderWrap.Id = o.Id;
        orderWrap.issue = 'Damaged';
        DmsPortal_Controller.OrderItemWrapper oiWrap = new DmsPortal_Controller.OrderItemWrapper();
        oiWrap.Id = oi.Id;
        oiWrap.returnQty = 2;
        orderWrap.OrderItems = new List<DmsPortal_Controller.OrderItemWrapper>{oiWrap};

        Test.startTest();
        String result = DmsPortal_Controller.createReturn(orderWrap);
        Test.stopTest();
    }

    @isTest
    static void testGetOEMInventoryData_WithFilter() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        createPricebookEntry(stdPbId, p.Id, 'INR');

        Test.startTest();
        DmsPortal_Controller.oemInventoryWrapper result =
            DmsPortal_Controller.getOEMInventoryData(0, 10, '05A', 'INR', acc.Id, 'Adhesive');
        Test.stopTest();
    }

    @isTest
    static void testGetOEMInventoryData_WithDashFilter() {
        Account acc = createAccount();
        Test.startTest();
        DmsPortal_Controller.oemInventoryWrapper result =
            DmsPortal_Controller.getOEMInventoryData(0, 10, '-', 'INR', acc.Id, '-');
        Test.stopTest();
    }

    @isTest
    static void testGetOEMInventoryData_NullOffset() {
        Account acc = createAccount();
        Product2 p = createProduct('Grout');
        Id stdPbId = Test.getStandardPricebookId();
        createPricebookEntry(stdPbId, p.Id, 'INR');

        Test.startTest();
        DmsPortal_Controller.oemInventoryWrapper result =
            DmsPortal_Controller.getOEMInventoryData(null, 10, null, 'INR', acc.Id, 'Grout');
        Test.stopTest();
    }

    @isTest
    static void testGetOEMInventoryData_NullOffsetDashFilter() {
        Account acc = createAccount();
        Test.startTest();
        DmsPortal_Controller.oemInventoryWrapper result =
            DmsPortal_Controller.getOEMInventoryData(null, 10, null, 'INR', acc.Id, '-');
        Test.stopTest();
    }

    @isTest
    static void testGetOEMInventoryData_WithDraftOrderAndFamily() {
        String validFamily = null;
        for (Schema.PicklistEntry e : Order.Product_Family__c.getDescribe().getPicklistValues()) {
            if (e.isActive()) { validFamily = e.getValue(); break; }
        }
        if (validFamily == null) return;

        Account acc = createAccount();
        Product2 p = createProduct(validFamily);
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        o.Product_Family__c = validFamily;
        update o;

        Test.startTest();
        DmsPortal_Controller.oemInventoryWrapper result =
            DmsPortal_Controller.getOEMInventoryData(0, 5, null, 'INR', acc.Id, '-');
        Test.stopTest();
    }
    @isTest
    static void testGetDraftOrder_Exists() {
        Account acc = createAccount();
        Id stdPbId = Test.getStandardPricebookId();
        Project__c proj = createProject();
        createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        User u = [SELECT Id, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];

        Test.startTest();
        Order result = DmsPortal_Controller.getDraftOrder(acc, u);
        Test.stopTest();
    }

    @isTest
    static void testGetDraftOrder_NotExists() {
        Account acc = createAccount();
        User u = [SELECT Id, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];

        Test.startTest();
        Order result = DmsPortal_Controller.getDraftOrder(acc, u);
        Test.stopTest();
    }

    @isTest
    static void testAddToCart_NewOrder() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        createWarehouse(p);
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry stdPbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Pricebook2 customPb = createPricebook('05A');
        PricebookEntry custPbe = new PricebookEntry(
            Pricebook2Id = customPb.Id,
            Product2Id   = p.Id,
            UnitPrice    = 150,
            IsActive     = true
        );
        if (Schema.sObjectType.PricebookEntry.fields.getMap().containsKey('currencyisocode')) {
            custPbe.put('CurrencyIsoCode', 'INR');
        }
        insert custPbe;
        User u = [SELECT Id, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
        Project__c proj = createProject();

        DmsPortal_Controller.CartWrapper cw = new DmsPortal_Controller.CartWrapper();
        cw.Id = p.Id;
        cw.Quantity = 2;
        cw.unitprice = 150;

        Map<String, Object> shipAddr = new Map<String, Object>{
            'street' => '1 Ship St', 'city' => 'Bengaluru',
            'state' => 'KA', 'postalCode' => '560001', 'country' => 'India'
        };
        Map<String, Object> billAddr = new Map<String, Object>{
            'street' => '2 Bill St', 'city' => 'Bengaluru',
            'state' => 'KA', 'postalCode' => '560001', 'country' => 'India'
        };

        Test.startTest();
        String result = DmsPortal_Controller.addToCart(
            acc, new List<DmsPortal_Controller.CartWrapper>{cw},
            u, billAddr, shipAddr, '05A', null, null, proj.Id, null, 'Adhesive'
        );
        Test.stopTest();
    }

    @isTest
    static void testAddToCart_ExistingDraftOrder_ExistingItem() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        createOrderItem(o.Id, pbe.Id, p.Id, 3);
        User u = [SELECT Id, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];

        DmsPortal_Controller.CartWrapper cw = new DmsPortal_Controller.CartWrapper();
        cw.Id = p.Id;
        cw.Quantity = 2;
        cw.unitprice = null;

        Test.startTest();
        String result = DmsPortal_Controller.addToCart(
            acc, new List<DmsPortal_Controller.CartWrapper>{cw},
            u, null, null, '-', null, null, null, null, null
        );
        Test.stopTest();
    }

    @isTest
    static void testAddToCart_NullAccount() {
        User u = [SELECT Id, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
        Test.startTest();
        String result = DmsPortal_Controller.addToCart(null, null, u, null, null, null, null, null, null, null, null);
        Test.stopTest();
    }

    @isTest
    static void testAddToCart_WithDraftOrderId_DeletesOldOrder() {
        Account acc = createAccount();
        Product2 p = createProduct('Grout');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order oldDraft = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        User u = [SELECT Id, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];

        DmsPortal_Controller.CartWrapper cw = new DmsPortal_Controller.CartWrapper();
        cw.Id = p.Id;
        cw.Quantity = 1;
        cw.unitprice = 150;

        Test.startTest();
        String result = DmsPortal_Controller.addToCart(
            acc, new List<DmsPortal_Controller.CartWrapper>{cw},
            u, null, null, null, null, null, null, oldDraft.Id, null
        );
        Test.stopTest();
    }

    @isTest
    static void testAddToCart_EmptyPricebookEntry() {
        Account acc = createAccount();
        Product2 p = createProduct('Sealant');
        User u = [SELECT Id, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];

        DmsPortal_Controller.CartWrapper cw = new DmsPortal_Controller.CartWrapper();
        cw.Id = p.Id;
        cw.Quantity = 1;
        cw.unitprice = 100;

        Test.startTest();
        String result = DmsPortal_Controller.addToCart(
            acc, new List<DmsPortal_Controller.CartWrapper>{cw},
            u, null, null, '05A', null, null, null, null, null
        );
        Test.stopTest();
    }

    @isTest
    static void testClearCart_WithDraftOrder() {
        Account acc = createAccount();
        Id stdPbId = Test.getStandardPricebookId();
        Project__c proj = createProject();
        createOrder(acc.Id, 'Draft', stdPbId, proj.Id);

        Test.startTest();
        String result = DmsPortal_Controller.clearCart(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testClearCart_NoDraftOrder() {
        Account acc = createAccount();
        Test.startTest();
        String result = DmsPortal_Controller.clearCart(acc.Id);
        Test.stopTest();
    }
    @isTest
    static void testGetDealerInventoryProducts_WithFilter() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        createPricebookEntry(stdPbId, p.Id, 'INR');

        Dealer_Inventory__c di = new Dealer_Inventory__c(Account__c = acc.Id);
        insert di;
        Dealer_Inventory_Line_Item__c dili = new Dealer_Inventory_Line_Item__c(
            Dealer_Inventory__c = di.Id,
            Product__c          = p.Id,
            Quantity__c         = 10
        );
        insert dili;

        Test.startTest();
        DmsPortal_Controller.DealerInventoryWrapper result =
            DmsPortal_Controller.getDealerInventoryProducts(0, 10, '05A', 'INR', acc.Id, 'Adhesive');
        Test.stopTest();
    }

    @isTest
    static void testGetDealerInventoryProducts_DashFilter_NullOffset() {
        Account acc = createAccount();
        Test.startTest();
        DmsPortal_Controller.DealerInventoryWrapper result =
            DmsPortal_Controller.getDealerInventoryProducts(null, 10, null, 'INR', acc.Id, '-');
        Test.stopTest();
    }

    @isTest
    static void testGetDealerInventoryProducts_WithDraftOrderFamily() {
        String validFamily = null;
        for (Schema.PicklistEntry e : Order.Product_Family__c.getDescribe().getPicklistValues()) {
            if (e.isActive()) { validFamily = e.getValue(); break; }
        }
        if (validFamily == null) return;

        Account acc = createAccount();
        Product2 p = createProduct(validFamily);
        Id stdPbId = Test.getStandardPricebookId();
        createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        o.Product_Family__c = validFamily;
        update o;

        Dealer_Inventory__c di = new Dealer_Inventory__c(Account__c = acc.Id);
        insert di;
        Dealer_Inventory_Line_Item__c dili = new Dealer_Inventory_Line_Item__c(
            Dealer_Inventory__c = di.Id,
            Product__c          = p.Id,
            Quantity__c         = 5
        );
        insert dili;

        Test.startTest();
        DmsPortal_Controller.DealerInventoryWrapper result =
            DmsPortal_Controller.getDealerInventoryProducts(0, 10, null, 'INR', acc.Id, '-');
        Test.stopTest();
    }

    @isTest
    static void testGetInvoices() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        createOrderItem(o.Id, pbe.Id, p.Id, 1);
        o.Status = 'Activated';
        update o;
        createInvoice(o.Id);

        Test.startTest();
        List<Invoice__c> result = DmsPortal_Controller.getInvoices(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetDraftOrderProductsWithQuantity() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        createOrderItem(o.Id, pbe.Id, p.Id, 7);

        Test.startTest();
        Map<String, Decimal> result = DmsPortal_Controller.getDraftOrderProductsWithQuantity(acc);
        Test.stopTest();
    }

    @isTest
    static void testGetShoppingCartOnLoadData_WithCart() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        createOrderItem(o.Id, pbe.Id, p.Id, 2);

        Test.startTest();
        DmsPortal_Controller.ShoppingCartWrapper result =
            DmsPortal_Controller.getShoppingCartOnLoadData(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetShoppingCartOnLoadData_EmptyAccId() {
        Test.startTest();
        DmsPortal_Controller.ShoppingCartWrapper result =
            DmsPortal_Controller.getShoppingCartOnLoadData('');
        Test.stopTest();
    }

    @isTest
    static void testGetShoppingCartOnLoadData_NullAccId() {
        Test.startTest();
        DmsPortal_Controller.ShoppingCartWrapper result =
            DmsPortal_Controller.getShoppingCartOnLoadData(null);
        Test.stopTest();
    }
    @isTest
    static void testDeleteOrderItems_Success() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        OrderItem oi = createOrderItem(o.Id, pbe.Id, p.Id, 3);

        Test.startTest();
        String result = DmsPortal_Controller.deleteOrderItems(new List<Id>{oi.Id});
        Test.stopTest();
    }

    @isTest
    static void testDeleteOrderItems_EmptyList() {
        Test.startTest();
        String result = DmsPortal_Controller.deleteOrderItems(new List<Id>());
        Test.stopTest();
    }

    @isTest
    static void testDeleteOrderItems_NullList() {
        Test.startTest();
        String result = DmsPortal_Controller.deleteOrderItems(null);
        Test.stopTest();
    }

    @isTest
    static void testUpdateCart_Success() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        OrderItem oi = createOrderItem(o.Id, pbe.Id, p.Id, 3);
        oi.Quantity = 5;

        Test.startTest();
        String result = DmsPortal_Controller.updateCart(new List<OrderItem>{oi});
        Test.stopTest();
    }

    @isTest
    static void testUpdateCart_EmptyList() {
        Test.startTest();
        String result = DmsPortal_Controller.updateCart(new List<OrderItem>());
        Test.stopTest();
    }

    @isTest
    static void testUpdateCart_NullList() {
        Test.startTest();
        String result = DmsPortal_Controller.updateCart(null);
        Test.stopTest();
    }
    @isTest
    static void testPlaceOrder_Success_NoOpp() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        OrderItem oi = createOrderItem(o.Id, pbe.Id, p.Id, 2);

        String addrJson = JSON.serialize(new Map<String, String>{
            'street' => '1 Ship St', 'city' => 'Bengaluru',
            'state' => 'KA', 'postalCode' => '560001', 'country' => 'India'
        });

        Test.startTest();
        String result = DmsPortal_Controller.placeOrder(
            new List<OrderItem>{oi}, addrJson, null, null, new List<OrderItem>()
        );
        Test.stopTest();
    }

    @isTest
    static void testPlaceOrder_EmptyList() {
        Test.startTest();
        String result = DmsPortal_Controller.placeOrder(
            new List<OrderItem>(), '{}', null, null, new List<OrderItem>()
        );
        Test.stopTest();
    }
    @isTest
    static void testGetReturnItem() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        createOrderItem(o.Id, pbe.Id, p.Id, 1);
        o.Status = 'Activated';
        update o;
        createReturn(o.Id);

        Test.startTest();
        DmsPortal_Controller.ReturnItemWrapper result =
            DmsPortal_Controller.getReturnItem(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetValidSchemes() {
        Scheme__c sc = createScheme('ignored');
        if (sc == null) return;  
        Test.startTest();
        List<Scheme__c> result = DmsPortal_Controller.getValidSchemes();
        Test.stopTest();

    }

    @isTest
    static void testGetCases() {
        Account acc = createAccount();
        createCase(acc.Id);
        Test.startTest();
        List<Case> result = DmsPortal_Controller.getCases(acc.Id);
        Test.stopTest();

    }

    @isTest
    static void testCreateCaseRecord_Success() {
        Account acc = createAccount();
        Case c = new Case(
            AccountId   = acc.Id,
            Subject     = 'New Case',
            Description = 'Test Desc',
            Status      = 'New'
        );
        Test.startTest();
        DmsPortal_Controller.createCaseRecord(c);
        Test.stopTest();
        Case inserted = [SELECT Id, Origin FROM Case WHERE AccountId = :acc.Id LIMIT 1];

    }

    @isTest
	static void testGetRecentOrders_WithSearchTerm() {
    Account acc = createAccount();
    Product2 p = createProduct('Adhesive');
    Id stdPbId = Test.getStandardPricebookId();
    PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
    Project__c proj = createProject();
    Order o = createOrder(acc.Id, 'Draft', stdPbId);
    createOrderItem(o.Id, pbe.Id, p.Id, 1);
    o.Status = 'Activated';
    update o;

    Test.startTest();
    List<Order> result = DmsPortal_Controller.getRecentOrders('000');
    Test.stopTest();
    }

    @isTest
static void testGetRecentOrders_BlankSearchTerm() {
    Test.startTest();
    try {
        DmsPortal_Controller.getRecentOrders('');
        System.assert(false, 'Expected AuraHandledException for blank search term');
    } catch (AuraHandledException e) {
       
    }
    Test.stopTest();
}

    @isTest
    static void testGetFeedbackOnLoadData_WithAccId() {
        Account acc = createAccount();
        createFeedback(acc.Id);
        Test.startTest();
        DmsPortal_Controller.FeedbackWrapper result =
            DmsPortal_Controller.getFeedbackOnLoadData(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetFeedbackOnLoadData_EmptyAccId() {
        Test.startTest();
        DmsPortal_Controller.FeedbackWrapper result =
            DmsPortal_Controller.getFeedbackOnLoadData('');
        Test.stopTest();

    }

    @isTest
    static void testGetFeedbackOnLoadData_NullAccId() {
        Test.startTest();
        DmsPortal_Controller.FeedbackWrapper result =
            DmsPortal_Controller.getFeedbackOnLoadData(null);
        Test.stopTest();
    }
    @isTest
    static void testSaveFeedback_NullAccId() {
        Feedback__c fb = new Feedback__c(
            Comments__c = 'Nice', Feedback_Category__c = 'Product'
        );
        Test.startTest();
        String result = DmsPortal_Controller.saveFeedback(fb, '');
        Test.stopTest();
    }

    @isTest
    static void testSaveFeedback_NullFeedback() {
        Test.startTest();
        String result = DmsPortal_Controller.saveFeedback(null, 'someId');
        Test.stopTest();
    }

    @isTest
    static void testGetAddressBookList_Success() {
        Account acc = createAccount();
        createAddress(acc.Id);
        Test.startTest();
        List<Address__c> result = DmsPortal_Controller.getAddressBookList(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetAddressBookList_BlankId() {
        Test.startTest();
        List<Address__c> result = DmsPortal_Controller.getAddressBookList('');
        Test.stopTest();

    }

    @isTest
    static void testAddNewAddress_Success() {
        Account acc = createAccount();
        Project__c proj = createProject();
		createOrder(acc.Id, 'Draft', Test.getStandardPricebookId(), proj.Id);
        Address__c addr = new Address__c(
            Account__c = acc.Id,
            Shipping_Address__Street__s = '99 New St',
            Shipping_Address__City__s   = 'Mumbai',
            Shipping_Address__StateCode__s = 'MH',
            Shipping_Address__PostalCode__s = '400001',
            Shipping_Address__CountryCode__s = 'IN',
            Type__c = 'Shipping'
        );
        Test.startTest();
        String result = DmsPortal_Controller.addNewAddress(addr);
        Test.stopTest();
    }

    @isTest
    static void testDeleteAddress_Success() {
        Account acc = createAccount();
        Address__c addr = createAddress(acc.Id);
        Test.startTest();
        String result = DmsPortal_Controller.deleteAddress(addr.Id);
        Test.stopTest();
    }

    @isTest
    static void testDeleteAddress_InvalidId() {
        Test.startTest();
        String result = DmsPortal_Controller.deleteAddress('badId');
        Test.stopTest();
    }
    @isTest
    static void testGetAccountDocuments() {
        Account acc = createAccount();
        Document__c doc = new Document__c(
            Name = 'Test Folder',
            Account__c = acc.Id
        );
        insert doc;
        Sub_Document__c subDoc = new Sub_Document__c(
            Name = 'Sub Doc',
            Document__c = doc.Id,
            File_Url__c = 'https://example.com/file.pdf'
        );
        insert subDoc;

        Test.startTest();
        Map<String, List<Sub_Document__c>> result =
            DmsPortal_Controller.getAccountDocuments(acc.Id);
        Test.stopTest();    }
    @isTest
    static void testGetBlogs() {
    
        Blog__c blog = new Blog__c(
            Title__c = 'Test Blog Title',
            Description__c = 'Test Description'
        );
        insert blog;
    
        ContentVersion cv = new ContentVersion(
            Title = 'Test Image',
            PathOnClient = 'test.png',
            VersionData = Blob.valueOf('Test Image Data'),
            IsMajorVersion = true
        );
        insert cv;
    
        cv = [SELECT Id, ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
    
        ContentDocumentLink cdl = new ContentDocumentLink(
            ContentDocumentId = cv.ContentDocumentId,
            LinkedEntityId = blog.Id,
            ShareType = 'V'
        );
        insert cdl;
    
        Test.startTest();
        DmsPortal_Controller.BlogsWrapper result =
            DmsPortal_Controller.getBlogs();
        Test.stopTest();
    
    }
    @isTest
    static void testGetProjectsRelatedToAcc() {
        Account acc = createAccount();
        Project__c proj = createProject();
        acc.Project__c = proj.Id;
        update acc;

        Test.startTest();
        List<Project__c> result = DmsPortal_Controller.getProjectsRelatedToAcc(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetProjectsRelatedToAcc_NoProjects() {
        Account acc = createAccount();
        Test.startTest();
        List<Project__c> result = DmsPortal_Controller.getProjectsRelatedToAcc(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetQuotesOnLoad_WithAccId() {
        Account acc = createAccount();
        Test.startTest();
        DmsPortal_Controller.QuoteWrapper result =
            DmsPortal_Controller.getQuotesOnLoad(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetQuotesOnLoad_BlankAccId() {
        Test.startTest();
        DmsPortal_Controller.QuoteWrapper result =
            DmsPortal_Controller.getQuotesOnLoad('');
        Test.stopTest();
    }
    @isTest
    static void testGetPricesOfProducts_NoDraftOrder() {
        Account acc = createAccount();
        User u = [SELECT Id, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
        Product2 p = createProduct('Adhesive');
        Pricebook2 pb = createPricebook('05A');
        PricebookEntry stdPbe = new PricebookEntry(
            Pricebook2Id = Test.getStandardPricebookId(), Product2Id = p.Id, UnitPrice = 100, IsActive = true
        );
        if (Schema.sObjectType.PricebookEntry.fields.getMap().containsKey('currencyisocode')) {
            stdPbe.put('CurrencyIsoCode', 'INR');
        }
        insert stdPbe;
        PricebookEntry custPbe = new PricebookEntry(
            Pricebook2Id = pb.Id, Product2Id = p.Id, UnitPrice = 150, IsActive = true
        );
        if (Schema.sObjectType.PricebookEntry.fields.getMap().containsKey('currencyisocode')) {
            custPbe.put('CurrencyIsoCode', 'INR');
        }
        insert custPbe;

        Test.startTest();
        DmsPortal_Controller.pricesWrapper result =
            DmsPortal_Controller.getPricesOfProducts(acc.Id, u, '05A');
        Test.stopTest();
    }

    @isTest
    static void testGetPricesOfProducts_WithDraftOrder() {
        Account acc = createAccount();
        User u = [SELECT Id, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
        Product2 p = createProduct('Grout');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);

        Test.startTest();
        DmsPortal_Controller.pricesWrapper result =
            DmsPortal_Controller.getPricesOfProducts(acc.Id, u, null);
        Test.stopTest();
    }

    @isTest
    static void testCheckEstimateValidation_Invalid() {
        Account acc = createAccount();
        Test.startTest();
        String result = DmsPortal_Controller.checkEstimateValidation('FAKE-001', acc.Id);
        Test.stopTest();
    }
    @isTest
    static void testGetAddressessOf05and22() {
        Account acc = createAccount();
        createAddress(acc.Id);
        Project__c proj = createProject();
        acc.Project__c = proj.Id;
        update acc;

        Test.startTest();
        DmsPortal_Controller.AccProjAddressWrapper result =
            DmsPortal_Controller.getAddressessOf05and22(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testSaveDivisionalCodeOnSalesIndent_WithDraftOrder() {
        Account acc = createAccount();
        Pricebook2 pb = createPricebook('05A');
        Id stdPbId = Test.getStandardPricebookId();
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);

        Test.startTest();
        DmsPortal_Controller.saveDivisionalCodeOnSalesIndent(acc.Id, '05A', null);
        Test.stopTest();
        Order updated = [SELECT Id, Pricebook2Id FROM Order WHERE Id = :o.Id];

    }

   @isTest
static void testSaveDivisionalCodeOnSalesIndent_NoDraftOrder() {
    Account acc = createAccount();

    Test.startTest();
    try {
        DmsPortal_Controller.saveDivisionalCodeOnSalesIndent(acc.Id, null, null);
        System.assert(false, 'Expected AuraHandledException when no draft order exists');
    } catch (AuraHandledException e) {
        
    }
    Test.stopTest();
}

    @isTest
    static void testCreateOrderWithSelectedQuoteLineItems_NewOrder() {
        Account acc = createAccount();
        Project__c proj = createProject();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');

        Opportunity opp = new Opportunity(
            Name        = 'Test Opp',
            StageName   = 'Prospecting',
            CloseDate   = System.today().addDays(30),Project__c = proj.Id,
            AccountId   = acc.Id
        );
        insert opp;
        Quote q = createQuote('Test Quote', opp.Id, stdPbId, proj.Id);
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId          = q.Id,
            PricebookEntryId = pbe.Id,
            Product2Id       = p.Id,
            Quantity         = 5,
            UnitPrice        = 100
        );
        insert qli;

        Test.startTest();
        DmsPortal_Controller.createOrderWithSelectedQuoteLIneItems(acc.Id, q.Id, proj.Id);
        Test.stopTest();

        List<Order> orders = [SELECT Id FROM Order WHERE AccountId = :acc.Id AND Status = 'Draft'];

    }

    @isTest
    static void testCreateOrderWithSelectedQuoteLineItems_ExistingDraftOrder() {
        Account acc = createAccount();
        Project__c proj = createProject();
        Product2 p = createProduct('Grout');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        createOrder(acc.Id, 'Draft', stdPbId, proj.Id);

        Opportunity opp = new Opportunity(
            Name = 'Test Opp 2', StageName = 'Prospecting',Project__c = proj.Id,
            CloseDate = System.today().addDays(10), AccountId = acc.Id
            
        );
        insert opp;
        Quote q = createQuote('Test Quote 2', opp.Id, stdPbId, proj.Id);

        Test.startTest();
        DmsPortal_Controller.createOrderWithSelectedQuoteLIneItems(acc.Id, q.Id, proj.Id);
        Test.stopTest();
    }

    @isTest
    static void testCreateOrderWithSelectedQuoteLineItems_BlankParams() {
        Test.startTest();
        DmsPortal_Controller.createOrderWithSelectedQuoteLIneItems('', '', '');
        Test.stopTest();    }

    @isTest
    static void testFetchAddressFromLatLong() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponse(200, '{"features":[]}'));
        Test.startTest();
        String result = DmsPortal_Controller.fetchAddressFromLatLong((Double)12.9716, (Double)77.5946);
        Test.stopTest();
    }

    @isTest
    static void testFetchAddressFromLatLong_ErrorResponse() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponse(500, 'Internal Server Error'));
        Test.startTest();
        String result = DmsPortal_Controller.fetchAddressFromLatLong((Double)0.0, (Double)0.0);
        Test.stopTest();
    }

    @isTest
    static void testGetPicklistValue_ValidField() {
        Test.startTest();
        Map<String, String> result =
            DmsPortal_Controller.getPicklistValue('Order', 'Order_Status_External__c');
        Test.stopTest();
    }

    @isTest
    static void testGetPicklistValue_BlankObject() {
        Test.startTest();
        Map<String, String> result =
            DmsPortal_Controller.getPicklistValue('', 'Status');
        Test.stopTest();

    }

    @isTest
    static void testGetPicklistValue_InvalidObject() {
        Test.startTest();
        Map<String, String> result =
            DmsPortal_Controller.getPicklistValue('NonExistent__c', 'Status');
        Test.stopTest();
    }

    @isTest
    static void testGetPicklistValue_InvalidField() {
        Test.startTest();
        Map<String, String> result =
            DmsPortal_Controller.getPicklistValue('Order', 'NonExistentField__c');
        Test.stopTest();
    }

    @isTest
    static void testValidateEstimate_InvalidEstimate() {
        Account acc = createAccount();
        Test.startTest();
        DmsPortal_Controller.EstimateItemsWrapper result =
            DmsPortal_Controller.ValidateEstimate('badId', acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testValidateEstimate_ValidEstimate() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();

        Opportunity opp = new Opportunity(
            Name = 'Test Opp', StageName = 'Prospecting',Project__c = proj.Id,
            CloseDate = System.today().addDays(30), AccountId = acc.Id
        );
        insert opp;
        Quote q = createQuote('Valid Quote', opp.Id, stdPbId, proj.Id);
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = q.Id, PricebookEntryId = pbe.Id,
            Product2Id = p.Id, Quantity = 3, UnitPrice = 100
        );
        insert qli;

        createAddress(acc.Id);
        createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        Test.startTest();
        DmsPortal_Controller.EstimateItemsWrapper result =
            DmsPortal_Controller.ValidateEstimate(q.Id, acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testAddToCart_AddressWithIdKey() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Pricebook2 pb = createPricebook('05A');
        PricebookEntry custPbe = new PricebookEntry(
            Pricebook2Id = pb.Id, Product2Id = p.Id, UnitPrice = 150, IsActive = true
        );
        if (Schema.sObjectType.PricebookEntry.fields.getMap().containsKey('currencyisocode')) {
            custPbe.put('CurrencyIsoCode', 'INR');
        }
        insert custPbe;
        User u = [SELECT Id, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];

        DmsPortal_Controller.CartWrapper cw = new DmsPortal_Controller.CartWrapper();
        cw.Id = p.Id;
        cw.Quantity = 1;
        cw.unitprice = 150;

        Map<String, Object> nestedAddr = new Map<String, Object>{
            'street' => '5 Nest St', 'city' => 'Chennai',
            'state' => 'TN', 'postalCode' => '600001', 'country' => 'India'
        };
        Map<String, Object> shipAddr = new Map<String, Object>{
            'id' => 'some-id',
            'address' => nestedAddr
        };
        Map<String, Object> billAddr = new Map<String, Object>{
            'id' => 'some-id',
            'address' => nestedAddr
        };

        Test.startTest();
        String result = DmsPortal_Controller.addToCart(
            acc, new List<DmsPortal_Controller.CartWrapper>{cw},
            u, billAddr, shipAddr, '05A', null, null, null, null, 'Adhesive'
        );
        Test.stopTest();
    }

    @isTest
    static void testAddToCart_ExistingDraftWithProjectUpdate() {
        Account acc = createAccount();
        Product2 p = createProduct('Sealant');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        createOrderItem(o.Id, pbe.Id, p.Id, 1);      
        User u = [SELECT Id, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];

        Product2 p2 = createProduct('Grout');
        createPricebookEntry(stdPbId, p2.Id, 'INR');

        DmsPortal_Controller.CartWrapper cw = new DmsPortal_Controller.CartWrapper();
        cw.Id = p2.Id;
        cw.Quantity = 3;
        cw.unitprice = null;

        Test.startTest();
        String result = DmsPortal_Controller.addToCart(
            acc, new List<DmsPortal_Controller.CartWrapper>{cw},
            u, null, null, '-', null, null, proj.Id, null, null
        );
        Test.stopTest();
    }

    @isTest
    static void testPlaceOrder_WithOiToUpdate() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        OrderItem oi = createOrderItem(o.Id, pbe.Id, p.Id, 2);
        OrderItem oiUpdate = new OrderItem(Id = oi.Id, Quantity = 3, UnitPrice = 150);

        String addrJson = JSON.serialize(new Map<String, String>{
            'street' => '1 Ship St', 'city' => 'Bengaluru',
            'state' => 'KA', 'postalCode' => '560001', 'country' => 'India'
        });

        Test.startTest();
        String result = DmsPortal_Controller.placeOrder(
            new List<OrderItem>{oi}, addrJson, null, '{}', new List<OrderItem>{oiUpdate}
        );
        Test.stopTest();
    }

    @isTest
    static void testDeleteOrderItems_PartialDelete() {
        Account acc = createAccount();
        Product2 p1 = createProduct('Adhesive');
        Product2 p2 = createProduct('Grout');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe1 = createPricebookEntry(stdPbId, p1.Id, 'INR');
        PricebookEntry pbe2 = createPricebookEntry(stdPbId, p2.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        OrderItem oi1 = createOrderItem(o.Id, pbe1.Id, p1.Id, 2);
        OrderItem oi2 = createOrderItem(o.Id, pbe2.Id, p2.Id, 3);

        Test.startTest();
        String result = DmsPortal_Controller.deleteOrderItems(new List<Id>{oi1.Id});
        Test.stopTest();

        List<OrderItem> remaining = [SELECT Id FROM OrderItem WHERE OrderId = :o.Id];
    }

    @isTest
    static void testGetShoppingCartOnLoadData_WithQuote() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();

        Opportunity opp = new Opportunity(
            Name = 'Cart Opp', StageName = 'Prospecting',Project__c = proj.Id,
            CloseDate = System.today().addDays(30), AccountId = acc.Id
        );
        insert opp;
        Quote q = createQuote('Cart Quote', opp.Id, stdPbId, proj.Id);
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = q.Id, PricebookEntryId = pbe.Id,
            Product2Id = p.Id, Quantity = 5, UnitPrice = 100
        );
        insert qli;

        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        o.QuoteId = q.Id;
        update o;
        createOrderItem(o.Id, pbe.Id, p.Id, 2);

        Test.startTest();
        DmsPortal_Controller.ShoppingCartWrapper result =
            DmsPortal_Controller.getShoppingCartOnLoadData(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetOrdersOnLoad_WithQuoteLinked() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();

        Opportunity opp = new Opportunity(
            Name = 'Ord Opp', StageName = 'Prospecting',Project__c = proj.Id,
            CloseDate = System.today().addDays(30), AccountId = acc.Id
        );
        insert opp;
        Quote q = createQuote('Ord Quote', opp.Id, stdPbId, proj.Id);

        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        createOrderItem(o.Id, pbe.Id, p.Id, 2);
        o.Status = 'Activated';
        o.QuoteId = q.Id;
        update o;

        Test.startTest();
        DmsPortal_Controller.OrderWrapper result = DmsPortal_Controller.getOrdersOnLoad(acc);
        Test.stopTest();

    }

    @isTest
    static void testGetQuotesOnLoad_WithEndUsersAndAssocAccounts() {
        Account channelPartner = createAccount();
        Account endUser = new Account(Name = 'End User Account');
        insert endUser;
        try {
            endUser.put('Channel_Partner__c', channelPartner.Id);
            update endUser;
        } catch (Exception e) {
            System.debug('Channel_Partner__c update blocked by trigger — test continues with reduced coverage');
        }

        Project__c proj = createProject();
        Associated_Account__c assAcc = new Associated_Account__c(
            Account__c  = endUser.Id,
            Project__c  = proj.Id
        );
        insert assAcc;

        Test.startTest();
        DmsPortal_Controller.QuoteWrapper result =
            DmsPortal_Controller.getQuotesOnLoad(channelPartner.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetProjectsRelatedToAcc_WithAssociatedAccount() {
        Account acc = createAccount();
        Project__c proj = createProject();
        Associated_Account__c assAcc = new Associated_Account__c(
            Account__c = acc.Id,
            Project__c = proj.Id
        );
        insert assAcc;

        Test.startTest();
        List<Project__c> result = DmsPortal_Controller.getProjectsRelatedToAcc(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testGetPricesOfProducts_WithQuoteOnDraftOrder() {
        Account acc = createAccount();
        User u = [SELECT Id, DefaultCurrencyIsoCode FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();

        Opportunity opp = new Opportunity(
            Name = 'Price Opp', StageName = 'Prospecting',Project__c = proj.Id,
            CloseDate = System.today().addDays(10), AccountId = acc.Id
        );
        insert opp;
        Quote q = createQuote('Price Quote', opp.Id, stdPbId, proj.Id);
        QuoteLineItem qli = new QuoteLineItem(
            QuoteId = q.Id, PricebookEntryId = pbe.Id,
            Product2Id = p.Id, Quantity = 2, UnitPrice = 120
        );
        insert qli;

        
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        o.QuoteId = q.Id;
        update o;

        Test.startTest();
        DmsPortal_Controller.pricesWrapper result =
            DmsPortal_Controller.getPricesOfProducts(acc.Id, u, null);
        Test.stopTest();
    }

    @isTest
    static void testGetAddressessOf05and22_NoProject() {
        Account acc = createAccount();
        createAddress(acc.Id);

        Test.startTest();
        DmsPortal_Controller.AccProjAddressWrapper result =
            DmsPortal_Controller.getAddressessOf05and22(acc.Id);
        Test.stopTest();
    }

    @isTest
    static void testSaveDivisionalCodeOnSalesIndent_WithEstimate() {
        Account acc = createAccount();
        Pricebook2 pb = createPricebook('05A');
        Id stdPbId = Test.getStandardPricebookId();
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);

        Opportunity opp = new Opportunity(
            Name = 'Save Opp', StageName = 'Prospecting',Project__c = proj.Id,
            CloseDate = System.today().addDays(10), AccountId = acc.Id
        );
        insert opp;
        Quote q = new Quote(
            Name = 'Save Quote', OpportunityId = opp.Id,
            Pricebook2Id = stdPbId, ExpirationDate = System.today().addDays(10)
        );
        insert q;

        Test.startTest();
        DmsPortal_Controller.saveDivisionalCodeOnSalesIndent(acc.Id, '05A', q.QuoteNumber);
        Test.stopTest();
        Order updated = [SELECT Id, Pricebook2Id, QuoteId FROM Order WHERE Id = :o.Id];
     
    }
    @isTest
    static void testCreateReturn_EmptyOrderItems() {
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        createOrderItem(o.Id, pbe.Id, p.Id, 1);
        o.Status = 'Activated';
        update o;

        DmsPortal_Controller.OrderWrap orderWrap = new DmsPortal_Controller.OrderWrap();
        orderWrap.Id = o.Id;
        orderWrap.issue = 'Wrong item';
        orderWrap.OrderItems = new List<DmsPortal_Controller.OrderItemWrapper>();

        Test.startTest();
        String result = DmsPortal_Controller.createReturn(orderWrap);
        Test.stopTest();
    }
   
    @isTest
    static void testTopPdts_ActivatedNoItems() {
    
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Project__c proj = createProject();
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
    
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        createOrderItem(o.Id, pbe.Id, p.Id, 1);
    
        o.Status = 'Activated';
        update o;
    
        Test.startTest();
        List<DmsPortal_Controller.MyWrapper> result =
            DmsPortal_Controller.topPdts();
        Test.stopTest();
    }
    @isTest
    static void testCheckEstimateValidation_Valid() {
    
        Account acc = createAccount();
        Product2 p = createProduct('Adhesive');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj = createProject();
    
        Opportunity opp = new Opportunity(
            Name = 'Valid Opp',
            StageName = 'Prospecting',
            CloseDate = System.today().addDays(10),
            AccountId = acc.Id,
            Project__c = proj.Id
        );
        insert opp;
    
        Quote q = createQuote('Valid Est', opp.Id, stdPbId, proj.Id);
    
        Test.startTest();
        String result = DmsPortal_Controller.checkEstimateValidation(q.QuoteNumber, acc.Id);
        Test.stopTest();
    
    }
    @isTest
    static void testSaveDivisionalCode_FullBranchCoverage() {
    
        Account acc = createAccount();
        Project__c proj = createProject();
    
        Pricebook2 pb = createPricebook('05A');
    
        Id stdPbId = Test.getStandardPricebookId();
    
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
    
        Map<String, Object> shipAddr = new Map<String, Object>{
            'street' => '100 Ship St',
            'city' => 'Bengaluru',
            'state' => 'KA',
            'postalCode' => '560001',
            'country' => 'India'
        };
    
        Map<String, Object> billAddr = new Map<String, Object>{
            'street' => '200 Bill St',
            'city' => 'Chennai',
            'state' => 'TN',
            'postalCode' => '600001',
            'country' => 'India'
        };
    
        Test.startTest();
        DmsPortal_Controller.saveDivisionalCodeOnSalesIndent(
            acc.Id,
            '05A',            
            null             
        );
        Test.stopTest();
    }
    
     @isTest
    static void testSaveFeedback_FullEmailBranch() {
        Account acc = createAccount();
        User u = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        System.runAs(u) {
            EmailTemplate tmpl = new EmailTemplate(
                Name = 'New Feedback Email',
                DeveloperName = 'New_Feedback_Email',
                FolderId = UserInfo.getUserId(),
                TemplateType = 'custom',
                Subject = 'Feedback {!Account.Name}',
                HtmlValue = 'Hello {!Account.Owner}'
            );
            insert tmpl;
        }
        Feedback__c fb = new Feedback__c(
            Comments__c = 'Nice Service',
            Feedback_Category__c = 'Product'
        );
    
        Test.startTest();
        String result = DmsPortal_Controller.saveFeedback(fb, acc.Id);
        Test.stopTest();
    }
    @isTest
    static void testPlaceOrder_FullAddressUpdateBranch() {
        Account acc = createAccount();
        Project__c proj = createProject();
        Product2 p = createProduct('Sealant');
        Id stdPbId = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Order o = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        OrderItem oi = createOrderItem(o.Id, pbe.Id, p.Id, 1);
        Map<String,Object> addr = new Map<String,Object>{
            'street' => 'Full St',
            'city' => 'City',
            'state' => 'KA',
            'postalCode' => '560001',
            'country' => 'India'
        };
    
        Test.startTest();
        String result = DmsPortal_Controller.placeOrder(
            new List<OrderItem>{oi},
            JSON.serialize(addr),
            null,
            JSON.serialize(addr),  
            new List<OrderItem>()
        );
        Test.stopTest();
    }    
    @isTest
    static void testPlaceOrder_CreateOppTrue() {
        if (Schema.SObjectType.Opportunity.getRecordTypeInfosByName().get('Sales') == null) {
            return;
        }

        Ardex_Org_Wide_Settings__c setting = Ardex_Org_Wide_Settings__c.getOrgDefaults();
        setting.Create_Opportunity_for_DMS_Order__c = true;
        upsert setting;

        Account acc        = createAccount();
        Product2 p         = createProduct('Adhesive');
        Id stdPbId         = Test.getStandardPricebookId();
        PricebookEntry pbe = createPricebookEntry(stdPbId, p.Id, 'INR');
        Project__c proj    = createProject();  
        Order o            = createOrder(acc.Id, 'Draft', stdPbId, proj.Id);
        OrderItem oi       = createOrderItem(o.Id, pbe.Id, p.Id, 2);

        String addrJson = JSON.serialize(new Map<String, String>{
            'street'     => '1 Main St',
            'city'       => 'Bengaluru',
            'state'      => 'KA',
            'postalCode' => '560001',
            'country'    => 'India'
        });

        Test.startTest();
        DmsPortal_Controller.placeOrder(
            new List<OrderItem>{ oi },
            addrJson,
            null,
            null,
            new List<OrderItem>()
        );
        Test.stopTest();
    }

 @isTest
static void testPlaceOrder_CoversPOBlock() {

    Ardex_Org_Wide_Settings__c setting = Ardex_Org_Wide_Settings__c.getOrgDefaults();
    setting.Create_Opportunity_for_DMS_Order__c = false;
    upsert setting;

    Account acc = createAccount();
    Product2 prod = createProduct('Adhesive');
    Id stdPbId = Test.getStandardPricebookId();
    PricebookEntry pbe = createPricebookEntry(stdPbId, prod.Id, 'INR');
    Project__c proj = createProject();

    Opportunity opp = new Opportunity(
        Name = 'PO Test Opp',
        StageName = 'Prospecting',
        CloseDate = System.today(),
        AccountId = acc.Id,
        Project__c = proj.Id
    );
    insert opp;

    Quote q = createQuote('PO Test Quote', opp.Id, stdPbId, proj.Id);
    QuoteLineItem qli = new QuoteLineItem(
        QuoteId = q.Id,
        PricebookEntryId = pbe.Id,
        Product2Id = prod.Id,
        Quantity = 5,
        UnitPrice = 100,
        Consumed_Quantity__c = 0
    );
    insert qli;

    Order ord = new Order(
        AccountId = acc.Id,
        Status = 'Draft',
        EffectiveDate = System.today(),
        Pricebook2Id = stdPbId,
        QuoteId = q.Id,
        Project__c = proj.Id,
        ShippingStreet = 'Test Street',
        ShippingCity = 'Bangalore',
        ShippingStateCode = 'KA',        
        ShippingPostalCode = '560001',
        ShippingCountryCode = 'IN',     
        DMS_Order__c = true
    );
    insert ord;

    OrderItem oi = new OrderItem(
        OrderId = ord.Id,
        PricebookEntryId = pbe.Id,
        Quantity = 2,
        UnitPrice = 100
    );
    insert oi;

    // JSON must use FULL state name (controller uses ShippingState)
    String addrJson = JSON.serialize(new Map<String,String>{
        'street' => 'Test Street',
        'city' => 'Bangalore',
        'state' => 'Karnataka',   
        'postalCode' => '560001',
        'country' => 'India'
    });

    Test.startTest();
    String result = DmsPortal_Controller.placeOrder(
        new List<OrderItem>{oi},
        addrJson,
        null,
        null,
        new List<OrderItem>()
    );
    Test.stopTest();


    List<Purchase_Order__c> poList =
        [SELECT Id FROM Purchase_Order__c WHERE QuoteId__c = :q.Id];


    List<Purchase_Order_Line_Item__c> poliList =
        [SELECT Id FROM Purchase_Order_Line_Item__c WHERE Purchase_Order__c = :poList[0].Id];

    QuoteLineItem updatedQli =
        [SELECT Consumed_Quantity__c FROM QuoteLineItem WHERE Id = :qli.Id];

   
}  
    private class MockHttpResponse implements HttpCalloutMock {
        private Integer statusCode;
        private String body;
        MockHttpResponse(Integer statusCode, String body) {
            this.statusCode = statusCode;
            this.body       = body;
        }
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(statusCode);
            res.setBody(body);
            return res;
        }
    }
}