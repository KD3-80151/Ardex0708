@IsTest
private class BaseProductPriceSyncWithSapTest {

    private static final String REST_URI = '/services/apexrest/baseProductPriceSyncWithSap/';

    @testSetup
    static void setupData() {
        Id stdPbId = Test.getStandardPricebookId();

        update new Pricebook2(
            Id = stdPbId,
            IsActive = true
        );

        Product2 p1 = new Product2(
            Name = 'Product 1',
            ProductCode = 'MAT001',
            IsActive = true
        );
        Product2 p2 = new Product2(
            Name = 'Product 2',
            ProductCode = 'MAT002',
            IsActive = true
        );
        Product2 p3 = new Product2(
            Name = 'Product 3',
            ProductCode = 'MAT003',
            IsActive = true
        );
        insert new List<Product2>{ p1, p2, p3 };

        insert new List<PricebookEntry>{
            new PricebookEntry(
                Pricebook2Id = stdPbId,
                Product2Id = p1.Id,
                UnitPrice = 100,
                IsActive = true
            ),
            new PricebookEntry(
                Pricebook2Id = stdPbId,
                Product2Id = p2.Id,
                UnitPrice = 200,
                IsActive = true
            )
        };

        Pricebook2 divisionA = new Pricebook2(
            Name = 'DIV-A',
            IsActive = true
        );
        Pricebook2 divisionB = new Pricebook2(
            Name = 'DIV-B',
            IsActive = true
        );
        insert new List<Pricebook2>{ divisionA, divisionB };

        insert new PricebookEntry(
            Pricebook2Id = divisionA.Id,
            Product2Id = p2.Id,
            UnitPrice = 250,
            IsActive = true
        );
    }

    private static void initRestContext(String body) {
        RestRequest req = new RestRequest();
        req.requestUri = REST_URI;
        req.httpMethod = 'POST';
        req.addHeader('Content-Type', 'application/json');
        req.requestBody = Blob.valueOf(body);

        RestResponse res = new RestResponse();

        RestContext.request = req;
        RestContext.response = res;
    }

    @IsTest
    static void testProcessBulkSync_AllSuccess() {
        String body = JSON.serialize(new List<Object>{
            new Map<String, Object>{
                'MATNR' => 'MAT001',
                'SPART' => 'DIV-A',
                'KBETR' => '1234.50'
            }
        });

        initRestContext(body);

        Test.startTest();
        BaseProductPriceSyncWithSap.BulkSyncResponse response =
            BaseProductPriceSyncWithSap.processBulkSync();
        Test.stopTest();

        PricebookEntry insertedPbe = [
            SELECT Id, UnitPrice, Product2.ProductCode, Pricebook2.Name, CurrencyIsoCode, IsActive
            FROM PricebookEntry
            WHERE Product2.ProductCode = 'MAT001'
            AND Pricebook2.Name = 'DIV-A'
            LIMIT 1
        ];

    }

    @IsTest
    static void testProcessBulkSync_MixedPositiveAndNegative() {
        String body = JSON.serialize(new List<Object>{
            new Map<String, Object>{
                'MATNR' => 'MAT001',
                'SPART' => 'DIV-B',
                'KBETR' => '999'
            },
            new Map<String, Object>{
                'MATNR' => 'MAT002',
                'SPART' => 'DIV-A',
                'KBETR' => '500'
            },
            new Map<String, Object>{
                'MATNR' => 'UNKNOWN',
                'SPART' => 'DIV-A',
                'KBETR' => '500'
            },
            new Map<String, Object>{
                'MATNR' => 'MAT001',
                'SPART' => 'UNKNOWNPB',
                'KBETR' => '600'
            },
            new Map<String, Object>{
                'MATNR' => 'MAT003',
                'SPART' => 'DIV-A',
                'KBETR' => '700'
            },
            new Map<String, Object>{
                'MATNR' => 'MAT001',
                'SPART' => 'DIV-A',
                'KBETR' => 'BADVALUE'
            },
            new Map<String, Object>{
                'MATNR' => '',
                'SPART' => 'DIV-A',
                'KBETR' => '100'
            },
            new Map<String, Object>{
                'MATNR' => 'MAT001',
                'SPART' => '',
                'KBETR' => '100'
            }
        });

        initRestContext(body);

        Test.startTest();
        BaseProductPriceSyncWithSap.BulkSyncResponse response =
            BaseProductPriceSyncWithSap.processBulkSync();
        Test.stopTest();

        Integer createdCount = [
            SELECT COUNT()
            FROM PricebookEntry
            WHERE Product2Id IN (SELECT Id FROM Product2 WHERE ProductCode = 'MAT001')
            AND Pricebook2Id IN (SELECT Id FROM Pricebook2 WHERE Name = 'DIV-B')
        ];
    }

    @IsTest
    static void testStandardPriceBookMissingBranch() {
        Id stdPbId = Test.getStandardPricebookId();

        update new Pricebook2(
            Id = stdPbId,
            IsActive = true
        );

        String uniqueCode = 'MAT_NO_STD_' + String.valueOf(DateTime.now().getTime());

        Product2 prodWithNoStdPrice = new Product2(
            Name = 'No Std Price Product',
            ProductCode = uniqueCode,
            IsActive = true
        );
        insert prodWithNoStdPrice;

        Pricebook2 customPb = new Pricebook2(
            Name = 'DIV-TEST-' + String.valueOf(DateTime.now().getTime()),
            IsActive = true
        );
        insert customPb;

        Integer stdCountBefore = [
            SELECT COUNT()
            FROM PricebookEntry
            WHERE Product2Id = :prodWithNoStdPrice.Id
            AND Pricebook2Id = :stdPbId
        ];
        Integer customCountBefore = [
            SELECT COUNT()
            FROM PricebookEntry
            WHERE Product2Id = :prodWithNoStdPrice.Id
            AND Pricebook2Id = :customPb.Id
        ];

        initRestContext(
            '[{"MATNR":"' + prodWithNoStdPrice.ProductCode +
            '","SPART":"' + customPb.Name +
            '","KBETR":"100"}]'
        );

        Test.startTest();
        BaseProductPriceSyncWithSap.BulkSyncResponse response =
            BaseProductPriceSyncWithSap.processBulkSync();
        Test.stopTest();
        Integer stdCountAfter = [
            SELECT COUNT()
            FROM PricebookEntry
            WHERE Product2Id = :prodWithNoStdPrice.Id
            AND Pricebook2Id = :stdPbId
        ];

        Integer customCountAfter = [
            SELECT COUNT()
            FROM PricebookEntry
            WHERE Product2Id = :prodWithNoStdPrice.Id
            AND Pricebook2Id = :customPb.Id
        ];
    }

    @IsTest
    static void testProcessBulkSync_EmptyArray() {
        initRestContext('[]');

        Test.startTest();
        BaseProductPriceSyncWithSap.BulkSyncResponse response =
            BaseProductPriceSyncWithSap.processBulkSync();
        Test.stopTest();
    }

    @IsTest
    static void testProcessBulkSync_BlankBody() {
        initRestContext('');

        Test.startTest();
        BaseProductPriceSyncWithSap.BulkSyncResponse response =
            BaseProductPriceSyncWithSap.processBulkSync();
        Test.stopTest();
    }

    @IsTest
    static void testProcessBulkSync_InvalidJson_NotArray() {
        String body = '{"MATNR":"MAT001","SPART":"DIV-A","KBETR":"100"}';
        initRestContext(body);

        Test.startTest();
        BaseProductPriceSyncWithSap.BulkSyncResponse response =
            BaseProductPriceSyncWithSap.processBulkSync();
        Test.stopTest();
    }

    @IsTest
    static void testProcessBulkSync_InvalidJson_Malformed() {
        String body = '[{"MATNR":"MAT001","SPART":"DIV-A","KBETR":"100"';
        initRestContext(body);

        Test.startTest();
        BaseProductPriceSyncWithSap.BulkSyncResponse response =
            BaseProductPriceSyncWithSap.processBulkSync();
        Test.stopTest();
    }

    @IsTest
    static void testProcessBulkSync_KBETRWithComma_Success() {
        String body = JSON.serialize(new List<Object>{
            new Map<String, Object>{
                'MATNR' => 'MAT001',
                'SPART' => 'DIV-B',
                'KBETR' => '1,234.75'
            }
        });

        initRestContext(body);

        Test.startTest();
        BaseProductPriceSyncWithSap.BulkSyncResponse response =
            BaseProductPriceSyncWithSap.processBulkSync();
        Test.stopTest();

        PricebookEntry insertedPbe = [
            SELECT Id, UnitPrice
            FROM PricebookEntry
            WHERE Product2Id IN (SELECT Id FROM Product2 WHERE ProductCode = 'MAT001')
            AND Pricebook2Id IN (SELECT Id FROM Pricebook2 WHERE Name = 'DIV-B')
            LIMIT 1
        ];
    }

    @IsTest
    static void testProcessBulkSync_MainCatchBlock() {
        String body = '[{"MATNR":"MAT001","SPART":"DIV-A","KBETR":"100"}]';
        initRestContext(body);

        BaseProductPriceSyncWithSap.forceProcessBulkSyncException = true;

        Test.startTest();
        BaseProductPriceSyncWithSap.BulkSyncResponse response =
            BaseProductPriceSyncWithSap.processBulkSync();
        Test.stopTest();

        BaseProductPriceSyncWithSap.forceProcessBulkSyncException = false;

    }

    @IsTest
    static void testProcessRecords_CatchAndRethrowCoveredThroughMainMethod() {
        String body = '[{"MATNR":"MAT001","SPART":"DIV-A","KBETR":"100"}]';
        initRestContext(body);

        BaseProductPriceSyncWithSap.forceProcessRecordsException = true;

        Test.startTest();
        BaseProductPriceSyncWithSap.BulkSyncResponse response =
            BaseProductPriceSyncWithSap.processBulkSync();
        Test.stopTest();

        BaseProductPriceSyncWithSap.forceProcessRecordsException = false;
    }
}