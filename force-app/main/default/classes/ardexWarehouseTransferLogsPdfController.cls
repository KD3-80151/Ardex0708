public with sharing class ardexWarehouseTransferLogsPdfController {
    public Warehouse_Transfer_Log__c transfer { get; set; }
    public List<Transferred_SKU__c> transferLines { get; set; }
    public Company_Details__c companySettings { get; set; }
    public String fromAddress { get; set; }
    public String toAddress { get; set; }
    public Decimal totalQuantity { get; set; }
    public String transferDate { get; set; }
    public String companyAddress { get; set; }
    
    public ArdexWarehouseTransferLogsPdfController(ApexPages.StandardController std) {
        Id transferId = std.getId();
        
        transfer = [
            SELECT Id, Name, CreatedDate,
                    Source_Warehouse_Master__r.Name, Source_Warehouse_Master__r.Address__c, Source_Warehouse_Master__r.Address__Street__s, Source_Warehouse_Master__r.Address__City__s, Source_Warehouse_Master__r.Address__StateCode__s, Source_Warehouse_Master__r.Address__PostalCode__s, Source_Warehouse_Master__r.Address__CountryCode__s, 
                    Destination_Warehouse_Master__r.Name, Destination_Warehouse_Master__r.Address__c, Destination_Warehouse_Master__r.Address__Street__s, Destination_Warehouse_Master__r.Address__City__s, Destination_Warehouse_Master__r.Address__StateCode__s, Destination_Warehouse_Master__r.Address__PostalCode__s, Destination_Warehouse_Master__r.Address__CountryCode__s
            FROM Warehouse_Transfer_Log__c
            WHERE Id = :transferId
        ];
        Date d = System.today();
        Datetime dt = Datetime.newInstance(d.year(), d.month(), d.day());
        transferDate = dt.format('dd/MM/yyyy');
         transferDate=String.valueOf(transferDate);

         Company_Details__c cs=Company_Details__c.getOrgDefaults();
         if(cs!=null){
             companyAddress=cs.Address__c;
         }

        fromAddress = formatAddress(
            transfer.Source_Warehouse_Master__r.Address__Street__s,
            transfer.Source_Warehouse_Master__r.Address__City__s,
            transfer.Source_Warehouse_Master__r.Address__StateCode__s,
            transfer.Source_Warehouse_Master__r.Address__PostalCode__s,
            transfer.Source_Warehouse_Master__r.Address__CountryCode__s
        );

        toAddress = formatAddress(
            transfer.Destination_Warehouse_Master__r.Address__Street__s,
            transfer.Destination_Warehouse_Master__r.Address__City__s,
            transfer.Destination_Warehouse_Master__r.Address__StateCode__s,
            transfer.Destination_Warehouse_Master__r.Address__PostalCode__s,
            transfer.Destination_Warehouse_Master__r.Address__CountryCode__s
        );

        transferLines = [
            SELECT Id, Product__r.Name, Product__r.ProductCode, Quantity__c
            FROM Transferred_SKU__c
            WHERE Warehouse_Transfer_Log__c = :transferId
        ];
        
        totalQuantity = 0;
        for (Transferred_SKU__c line : transferLines) {
            if (line.Quantity__c != null) {
                totalQuantity += line.Quantity__c;
            }
        }

        companySettings = Company_Details__c.getOrgDefaults();
    }

    private String formatAddress(String street, String city, String state, String postal, String country) {
        List<String> parts = new List<String>();
        if (String.isNotBlank(street)) parts.add(street);
        if (String.isNotBlank(city)) parts.add(city);
        if (String.isNotBlank(state)) parts.add(state);
        if (String.isNotBlank(postal)) parts.add(postal);
        if (String.isNotBlank(country)) parts.add(country);
        return String.join(parts, ', ');
    }
}