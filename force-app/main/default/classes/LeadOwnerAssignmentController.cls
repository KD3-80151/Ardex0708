public with sharing class LeadOwnerAssignmentController {
    @AuraEnabled(cacheable=true)
    public static List<Lead> getLeadsByPincodeAssignment() {
        return [
           SELECT Id, Name, Email, Phone, LeadSource, Business_Unit__c, Customer_type__c, Lead_Owner_Assignment_Status__c,  PostalCode FROM Lead
WHERE Assign_Lead_Owner_By_Pincode__c = true
ORDER BY CreatedDate DESC

        ];
    }
}