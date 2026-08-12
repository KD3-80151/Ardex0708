/**
* @File Name : QueryRepository.cls
* @Description :
* @Author : Vamsi Krishna
* @Last Modified By :
* @Last Modified On : September 10, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | September 10, 2025 |   | Initial Version
**/

public withOut Sharing class QueryRepository {


     // ----------------- Opportunity Queries -----------------
    public static List<Opportunity> getOpportunitiesById(Set<Id> oppIds) {
        if (oppIds == null || oppIds.isEmpty()) return new List<Opportunity>();

        return [SELECT Id, Billing_Address__PostalCode__s FROM Opportunity WHERE Id IN :oppIds];
    }

     // ----------------- Sample/Demo Queries -----------------
    public static List<Sample_Demo__c> getSamplesById(Set<Id> sampleIds) {
        return [SELECT Id, Ship_To__PostalCode__s FROM Sample_Demo__c WHERE Id IN :sampleIds];
    }

    // ----------------- Project Queries -----------------
     public static List<Project__c> getProjectsById(Set<Id> projectIds) {
        if (projectIds == null || projectIds.isEmpty()) return new List<Project__c>();

        return [SELECT Id, Project_Location__PostalCode__s FROM Project__c WHERE Id IN :projectIds];
    }

    // ----------------- Territory Pincode Mapping Queries -----------------
    public static List<Territory_Pincode_Mapping__c> getMappingsByPincode(String pincode, String businessUnit) {
        if (String.isBlank(pincode) || String.isBlank(businessUnit)) return new List<Territory_Pincode_Mapping__c>();

        return [SELECT Id, Territory_Zone_Name__c, Assigned_To__c,Branch__c FROM Territory_Pincode_Mapping__c WHERE Pincode__c = :pincode AND Business_Unit__c = :businessUnit];
    }

    public static List<Territory_Pincode_Mapping__c> getTerritoryMappingsByPincodes(Set<String> pincodeSet) {
        if (pincodeSet == null || pincodeSet.isEmpty()) return new List<Territory_Pincode_Mapping__c>();
        return [SELECT Id, Business_Unit__c, Pincode__c, Region__c, Territory_Zone_Name__c, Territory_Code__c,Assigned_To__c, Assigned_To__r.Name,Role__c,Pincode_with_BU__c,Branch__c FROM Territory_Pincode_Mapping__c WHERE Pincode__c IN :pincodeSet];
    }

    public static Map<String, Id> getTerritoryIdByAPIName(Set<String> zoneNameSet) {
        Map<String, Id> result = new Map<String, Id>();
        if (zoneNameSet == null || zoneNameSet.isEmpty()) return result;

        List<Territory2> territories = [SELECT Id, DeveloperName FROM Territory2 WHERE DeveloperName IN :zoneNameSet];

        for (Territory2 t : territories) {
            result.put(t.DeveloperName, t.Id);
        }
        return result;
    }

      // ----------------- Users Queries -----------------

      public static List<User> getUsersByIds(Set<String> userSetIds){
        if (userSetIds == null || userSetIds.isEmpty()) return new List<User>();
        return [select Id,Name,Business_Type__c,UserRole.Name,UserRoleId from user where Id in :userSetIds];
      }
    
}