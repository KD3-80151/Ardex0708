public class CTSSampleAssignment {

	public class sampleWrapper {
        @InvocableVariable(required=true)
        public Id recordId;
    }

	public static void assignJourneyOwnerBasisPincode(List<Sample_Demo__c> sampleDemo) {
    if (sampleDemo == null || sampleDemo.isEmpty()) return;

    Set<String> pincodeSet = new Set<String>();
    for (Sample_Demo__c sample : sampleDemo) {
        if (!String.isBlank(sample.Ship_To__PostalCode__s)) {
            pincodeSet.add(sample.Ship_To__PostalCode__s);
        }
    }
    if (pincodeSet.isEmpty()) return;

    List<Territory_Pincode_Mapping__c> territoryPinMapping = getTerritoryMappingsByPincodes(new List<String>(pincodeSet));
    if (territoryPinMapping.isEmpty()) return;

    Map<String, Territory_Pincode_Mapping__c> buPinToRecordMap = new Map<String, Territory_Pincode_Mapping__c>();
    for (Territory_Pincode_Mapping__c tmap : territoryPinMapping) {
        if (!String.isBlank(tmap.Pincode_With_BU__c)) {
            buPinToRecordMap.put(tmap.Pincode_With_BU__c, tmap);
        }
    }

    List<Sample_Demo__c> sampleOwnerUpdateList = new List<Sample_Demo__c>();
    for (Sample_Demo__c sample : sampleDemo) {
        if (!String.isBlank(sample.Ship_To__PostalCode__s)) {
            String key = sample.Ship_To__PostalCode__s + '|' + 'CTS';
            if (buPinToRecordMap.containsKey(key)) {
                Territory_Pincode_Mapping__c mapping = buPinToRecordMap.get(key);
                if (mapping.Assigned_To__c != null) {
                    sampleOwnerUpdateList.add(new Sample_Demo__c(
                        Id = sample.Id,
                        CTS_Assigned__c = true,
                        CTS_Assignee__c = mapping.Assigned_To__c
                    ));
                }
            }
        }
    }

    if (!sampleOwnerUpdateList.isEmpty()) {
        try {
            Database.update(sampleOwnerUpdateList, false);
        } catch (Exception e) {
            System.debug('Error updating Sample_Demo__c: ' + e.getMessage());
        }
    }
}

	public static List<Territory_Pincode_Mapping__c> getTerritoryMappingsByPincodes(List<String> pincodeList) {
        return [SELECT Id, Territory_Zone_Name__c, Pincode__c, Business_Unit__c, Pincode_with_BU__c, Assigned_To__c FROM Territory_Pincode_Mapping__c WHERE Pincode__c IN :pincodeList];
    }
}