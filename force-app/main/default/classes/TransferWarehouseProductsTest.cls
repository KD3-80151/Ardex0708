@isTest
public class TransferWarehouseProductsTest {
    static testMethod void testGetproductWarehouseRecords(){
        Warehouse_Master__c warehouse = new Warehouse_Master__c(Name='Main Warehouse', IsHp__c=true);
        insert warehouse;
        
		Product2 prod = new Product2(Name = 'testProd', CurrencyIsoCode = 'INR');
        insert prod;
        
        Warehouse_Inventory__c inventory = new Warehouse_Inventory__c(
            Product__c = prod.Id,
            Warehouse_Master__c = warehouse.Id,
            Current_Inventory__c = 10,
            In_Transit_Inventory__c = 0,
            Inventory_Type__c = 'Stale'
        );
        insert inventory;
        
        Test.startTest();
        list<Warehouse_Inventory__c> result = TransferWarehouseProducts.getproductWarehouseRecords(warehouse.Id);
        Test.stopTest();
    }
    
    
    static testMethod void testWarehousetransferLogs(){
        Warehouse_Master__c sourceWarehouse = new Warehouse_Master__c(Name='Source Warehouse', IsHp__c=true);
        Warehouse_Master__c destWarehouse = new Warehouse_Master__c(Name='Dest Warehouse', IsHp__c=true);
        insert new List<Warehouse_Master__c>{sourceWarehouse, destWarehouse};

        Product2 prod = new Product2(Name = 'testProd', CurrencyIsoCode = 'INR');
        insert prod;

        Warehouse_Inventory__c inventory = new Warehouse_Inventory__c(
            Product__c = prod.Id,
            Warehouse_Master__c = sourceWarehouse.Id,
            Current_Inventory__c = 20,
            In_Transit_Inventory__c = 0,
            Inventory_Type__c = 'Stale'
        );
        insert inventory;

        List<TransferWarehouseProducts.tWrapper> wrapperList = new List<TransferWarehouseProducts.tWrapper>();
        TransferWarehouseProducts.tWrapper wrapper = new TransferWarehouseProducts.tWrapper();
        wrapper.Quantity = 5;
        wrapper.pWHId = inventory.Id;
        wrapperList.add(wrapper);

        String jsonStr = JSON.serialize(wrapperList);

        Test.startTest();
        String response = TransferWarehouseProducts.insertWarehouseTransferLog(jsonStr, sourceWarehouse.Id, destWarehouse.Id);
        Test.stopTest();
    }
    
       static testMethod void testGetWarehouseMasterRecords() {
        Warehouse_Master__c warehouse1 = new Warehouse_Master__c(Name='Warehouse A', IsHp__c=true);
        Warehouse_Master__c warehouse2 = new Warehouse_Master__c(Name='Warehouse B', IsHp__c=true);
        insert new List<Warehouse_Master__c>{warehouse1, warehouse2};

        Test.startTest();
        List<sObject> resultsWithSearch = TransferWarehouseProducts.getWarehouseMasterRecords('Warehouse', warehouse1.Id);
        List<sObject> resultsWithoutSearch = TransferWarehouseProducts.getWarehouseMasterRecords(null, warehouse1.Id);
        Test.stopTest();
    }
}