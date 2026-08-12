public without sharing class TransferWarehouseProducts{
    

    /*@AuraEnabled(cacheable=true)
    public static List<sObject> getWarehouseMasterRecords(string searchKey,string recordId){
        List <sObject> returnList = new List <sObject> ();
        List<Clinic__c> ClinicRecodrd=new List<Clinic__c>();
        string sQuery;
        system.Debug('searchKey--'+searchKey);
        try{
            string sWildCardText = '%'+searchKey+'%'  ;
            system.Debug('sWildCardText--'+sWildCardText);
            if(searchKey==null){
                system.debug('First Query');
                ClinicRecodrd=[Select Id,Name,Active__c From Clinic__c Where Id!=:recordId AND Active__c=true];
            }else{
                system.debug(' Second Query');
                ClinicRecodrd=[Select Id,Name,Active__c From Clinic__c Where Name LIKE:sWildCardText AND Id!=:recordId AND Active__c=true];  
            }
            System.debug('returnList---->'+returnList);
            System.debug('ClinicRecodrd---->'+ClinicRecodrd);
            return ClinicRecodrd;
        }
        catch(Exception e){
            System.debug('Exception--->'+e.getMessage());
            System.debug('Exception--->'+e.getLineNumber());
            return ClinicRecodrd;
        }
    } */

    @AuraEnabled
    public Static  List<Warehouse_Inventory__c>  getproductWarehouseRecords(String recid) {
        List<Warehouse_Inventory__c> prodWareRecs = new List<Warehouse_Inventory__c>();
        if(recid != null){
            prodWareRecs = [Select Id, Name, Product_Name__c, Current_Inventory__c, Actual_Inventory__c, Warehouse_Master__c, Product__c, In_Transit_Inventory__c,Product__r.Weight_per_Unit__c
                            from Warehouse_Inventory__c where Warehouse_Master__c=:recid and Current_Inventory__c >=1];
        }
        system.debug('prodWareRecs---'+prodWareRecs);
        return prodWareRecs;
    }

    @AuraEnabled
    public static String insertWarehouseTransferLog(String prodList1 , String warehouseMasterId,string SelectedWareHouseId,Decimal finalQuan,Decimal totalWeight) {
        System.debug('prodList1===>'+prodList1);
        // System.debug('prodList.size()===>'+prodList1.size());
        System.debug('warehouseMasterId--->'+warehouseMasterId);
        System.debug('SelectedWareHouseId--->'+SelectedWareHouseId);
        List<Warehouse_Inventory__c> wareHosuseInventoryList = [SELECT Id, Name, In_Transit_Inventory__c, Product__c FROM Warehouse_Inventory__c WHERE 	Warehouse_Master__c = :warehouseMasterId];
        Map<String, Warehouse_Inventory__c> prodMap = new Map<String, Warehouse_Inventory__c>();
        for(Warehouse_Inventory__c wh : wareHosuseInventoryList){
            if(!prodMap.containsKey(wh.Product__c)){
                prodMap.put(wh.Product__c, wh);
            }
        }
        List<tWrapper> prodList = (List<tWrapper>)JSON.deserialize(prodList1, List<tWrapper>.class);
        System.debug('prodList===>'+prodList);
        //update prodList;
        Warehouse_Transfer_Log__c wtlRec = new Warehouse_Transfer_Log__c();
        wtlRec.Source_Warehouse_Master__c = warehouseMasterId; //Current recordId
        wtlRec.Destination_Warehouse_Master__c = SelectedWareHouseId; //Selected Record
        wtlRec.Total_Quantity__c = finalQuan;
        wtlRec.Total_weight_Tons__c = totalWeight;
        wtlRec.Transfered_DateTime__c = System.now();
        wtlRec.Status__c = 'In-Transit';
        insert wtlRec;
        
        System.debug('wtlRec--->'+wtlRec.Id);
        
        if(wtlRec.ID != null)
        {
            System.debug('Hi, WtlRec is created -- ');
            List<Transferred_SKU__c> TrafSKUList = new List<Transferred_SKU__c>();
            List<Warehouse_Inventory__c> whiList = new List<Warehouse_Inventory__c>();
            // integer i = 0;
            for(tWrapper prodwh : prodList){
                // i++;
                Transferred_SKU__c tranfRec = new Transferred_SKU__c();
                tranfRec.Warehouse_Transfer_Log__c = wtlRec.Id;
                tranfRec.Quantity__c = prodwh.Quantity > 0 ? prodwh.Quantity : 0;
                tranfRec.Warehouse_Inventory__c = prodwh.pWHId;
                tranfRec.Product__c = prodwh.pdtId;
                tranfRec.weight_per_unit__c = prodwh.weightperUnit;
                tranfRec.Total_weight_Tons__c = prodwh.totalQuantity;
                TrafSKUList.add(tranfRec);
                if(prodMap.containsKey(prodwh.pdtId) && prodwh.Quantity > 0) {
                    Warehouse_Inventory__c wh = prodMap.get(prodwh.pdtId);
                    wh.In_Transit_Inventory__c = (wh.In_Transit_Inventory__c != null ? wh.In_Transit_Inventory__c : 0) + prodwh.Quantity;
                    whiList.add(wh);
                }
            }
            if(!TrafSKUList.isEmpty()) {
                insert TrafSKUList;
            }
            if(!whiList.isEmpty()) {
                update whiList;
            }
            //update prodList;
        }
        return 'success';
    }
    
    @AuraEnabled(cacheable=true)
    public static List<sObject> getWarehouseMasterRecords(string searchKey,string recordId){
        List <sObject> returnList = new List <sObject> ();
        List<Warehouse_Master__c> WareHouseRecodrd=new List<Warehouse_Master__c>();
        string sQuery;
        system.Debug('searchKey--'+searchKey);
        try{
            string sWildCardText = '%'+searchKey+'%'  ;
            
            system.Debug('sWildCardText--'+sWildCardText);
            if(searchKey==null){
                system.debug('First Query');
                WareHouseRecodrd=[Select Id,Name From Warehouse_Master__c Where Id != :recordId];
            }else{
                system.debug(' Second Query');
                WareHouseRecodrd=[Select Id,Name From Warehouse_Master__c Where Name LIKE: sWildCardText AND Id != :recordId];  
            }
            System.debug('returnList---->'+returnList);
            System.debug('WareHouseRecodrd---->'+WareHouseRecodrd);
            return WareHouseRecodrd;
        }
        catch(Exception e){
            System.debug('Exception--->'+e.getMessage());
            System.debug('Exception--->'+e.getLineNumber());
            return WareHouseRecodrd;
        }
    } 
    
    public class tWrapper{
        @AuraEnabled
        public decimal Quantity;
        @AuraEnabled
        public decimal weightperUnit;
        @AuraEnabled
        public decimal totalQuantity;
        @AuraEnabled
        public Id pWHId;
        @AuraEnabled
        public Id pdtId;
    }
}