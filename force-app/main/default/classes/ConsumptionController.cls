public with sharing class ConsumptionController {

    @AuraEnabled
    public static void saveConsumptions(List<Consumption__c> records) {
        try {
            if(records == null || records.isEmpty()) {
                throw new AuraHandledException('No records to insert.');
            }

            for(Consumption__c con : records){
                if(String.isBlank(con.Name)) con.Name = 'Unnamed Group';
            }

            insert records;
        } catch(Exception ex) {
            throw new AuraHandledException('Error saving Consumption records: ' + ex.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<Product2> getAllProducts() {
        return [
            SELECT Id, Name 
            FROM Product2 
            ORDER BY Name
            LIMIT 200
        ];
    }
}