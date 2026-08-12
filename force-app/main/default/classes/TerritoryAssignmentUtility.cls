/**
 * Author: DeaGle~
 * Date: 7th May, 25
 */
 
public without sharing class TerritoryAssignmentUtility {
    
    /**
     * Calling Invocable Method from Account Approval Process Flow
     */
     
     public class AccountInput {
        @InvocableVariable(required=true)
        public List<Account> accountList;

        @InvocableVariable(required=true)
        public Boolean changeOwner;
    }

    public class AccountOutput {
    @InvocableVariable
    public String message;
}
    
    @InvocableMethod(label='Assign Accounts by Pincode' description='Assigns accounts based on pincode using utility method')
    public static List<AccountOutput> invokeAssignAccounts(List<AccountInput> inputList) {
          List<AccountOutput> results = new List<AccountOutput>();
        for (AccountInput input : inputList) {
           String resultMsg =  assignAccountOwnerBasisPincode(input.accountList, input.changeOwner);

            AccountOutput output = new AccountOutput();
            output.message = resultMsg;
            results.add(output);
        }
         return results;
    }

    
    public static String assignAccountOwnerBasisPincode(List<Account> accountList, Boolean changeOwner) {
        if (accountList == null || accountList.isEmpty()) return 'No accounts to process';

        Set<String> pincodeSet = new Set<String>();
           set<String> userIds = new Set<String>();
        List<User> territoryUsers = new List<User>();
        Map<Id, String> userIdToRoleMap = new Map<Id, String>();
        List<Territory_Pincode_Mapping__c> filteredTerritoryPinMappings = new List<Territory_Pincode_Mapping__c>();

        String type;

        for (Account acc : accountList) {
            if (!String.isBlank(acc.BillingPostalCode)) {
                pincodeSet.add(acc.BillingPostalCode);
            }
            type = acc.Type;
        }
        if (pincodeSet.isEmpty()) return 'No pincode to process';
        System.debug('type==>'+type);

        List<Territory_Pincode_Mapping__c> territoryPinMappings = QueryRepository.getTerritoryMappingsByPincodes(pincodeSet);
        if (territoryPinMappings.isEmpty()) return 'No territory mapping found';

        
            for(Territory_Pincode_Mapping__c mapRec : territoryPinMappings){
                if(type == 'Specifier' && (mapRec.Role__c == 'Service Consultant' || mapRec.Role__c == 'Specification Consultant' || mapRec.Role__c == 'Branch Accountant')){
                    filteredTerritoryPinMappings.add(mapRec);
                }else if(type != 'Specifier' && (mapRec.Role__c == 'Service Consultant' || mapRec.Role__c == 'Solution Consultant' || mapRec.Role__c == 'Branch Accountant')){
                     filteredTerritoryPinMappings.add(mapRec);
                }

            }
            
        
        System.debug('filteredTerritoryPinMappings==>'+filteredTerritoryPinMappings);
        System.debug('filteredTerritoryPinMappings==>'+filteredTerritoryPinMappings.size());

        Map<String, List<Territory_Pincode_Mapping__c>> pincodeBUMap = new Map<String, List<Territory_Pincode_Mapping__c>>();
        Set<String> zoneNameSet = new Set<String>();
        for (Territory_Pincode_Mapping__c mapRec : filteredTerritoryPinMappings) {
            String key = mapRec.Pincode__c + '|' + mapRec.Business_Unit__c;
            if (!pincodeBUMap.containsKey(key)) pincodeBUMap.put(key, new List<Territory_Pincode_Mapping__c>());
            pincodeBUMap.get(key).add(mapRec);

            if (!String.isBlank(mapRec.Territory_Zone_Name__c)) zoneNameSet.add(mapRec.Territory_Zone_Name__c);
        }

        Map<String, Id> zoneTerritoryIdMap = QueryRepository.getTerritoryIdByAPIName(zoneNameSet);

        List<ObjectTerritory2Association> territoryAssociationsToInsert = new List<ObjectTerritory2Association>();
        List<AccountTeamMember> teamMembersToInsert = new List<AccountTeamMember>();
        Map<Id, Id> branchModelIdMap = new Map<Id, Id>();

        for (Account acc : accountList) {
            if (String.isBlank(acc.BillingPostalCode)) continue;

            List<String> buList = new List<String>();
            if (!String.isBlank(acc.Business_Unit__c)) buList.addAll(acc.Business_Unit__c.split(';'));
            buList.add('CTS');
            buList.add('Branch');

            Boolean branchUserFound = false;

            for (String bu : buList) {
                String key = acc.BillingPostalCode + '|' + bu;
                if (!pincodeBUMap.containsKey(key)) continue;

                for (Territory_Pincode_Mapping__c mapRec : pincodeBUMap.get(key)) {
                    if (bu == 'Branch' && mapRec.Assigned_To__c != null) {
                        branchUserFound = true;
                        if (zoneTerritoryIdMap.containsKey(mapRec.Territory_Zone_Name__c)) {
                            branchModelIdMap.put(acc.Id, zoneTerritoryIdMap.get(mapRec.Territory_Zone_Name__c));
                              userIds.add(mapRec.Assigned_To__c);
                        }
                    }
                }

                territoryUsers = QueryRepository.getUsersByIds(userIds);

                for (User u : territoryUsers) {
                    if (u.UserRole != null && u.UserRole.Name == 'Branch Accountant') {
                        userIdToRoleMap.put(u.Id, u.UserRole.Name);
                         branchUserFound = true; 
                    }
                }
            }

            if (!branchUserFound) {
                ProcessExceptionHandler.logException('AccountService.assignAccountOwnerBasisPincode','NoBranchUser','No branch user found for account ' + acc.Id,acc.Id);
                return 'NoBranchUser Found for This Pincode';
                
            }

            for (String bu : buList) {
                String key = acc.BillingPostalCode + '|' + bu;
                if (!pincodeBUMap.containsKey(key)) continue;

                for (Territory_Pincode_Mapping__c mapRec : pincodeBUMap.get(key)) {
                    if (zoneTerritoryIdMap.containsKey(mapRec.Territory_Zone_Name__c)) {
                        Id terrId = zoneTerritoryIdMap.get(mapRec.Territory_Zone_Name__c);
                        addAssociation(territoryAssociationsToInsert, acc.Id, terrId);
                    }

                    if (mapRec.Assigned_To__c != null) {
                        Map<String, String> buToRole = new Map<String, String>{
                            'Branch' => 'Branch',
                            'CTS' => 'CTS',
                            'Infrastructure and Industrial' => 'Sales I and I',
                            'Retail and Institutional' => 'Sales R and I'
                        };
                        String teamRole = buToRole.containsKey(bu) ? buToRole.get(bu) : bu;

                        String accAccess;
                        String oppAccess;
                        String contactAccess = 'Read';
                        String caseAccess = 'Read';

                        if (teamRole == 'Sales R and I') {
                            accAccess = 'Read'; oppAccess = 'Edit';
                        } else if (teamRole == 'Sales I and I') {
                            accAccess = 'Read'; oppAccess = 'Edit';
                        } else if (teamRole == 'CTS') {
                            accAccess = 'Read'; oppAccess = 'Edit';
                        } else if (teamRole == 'Branch') {
                            accAccess = 'Edit'; oppAccess = 'Edit'; caseAccess = 'Edit'; contactAccess = 'Edit';
                        } else {
                            accAccess = 'Read'; oppAccess = 'Edit';
                        }

                        teamMembersToInsert.add(new AccountTeamMember(
                            AccountId = acc.Id,
                            UserId = mapRec.Assigned_To__c,
                            Branch__c = mapRec.Branch__c,
                            Territory_Code__c = mapRec.Territory_Code__c,
                            TeamMemberRole = teamRole,
                            AccountAccessLevel = accAccess,
                            ContactAccessLevel = contactAccess,
                            CaseAccessLevel = caseAccess,
                            OpportunityAccessLevel = oppAccess
                        ));

                        
                    }
                }
            }
        }

         if (changeOwner && !branchModelIdMap.isEmpty()) {
            List<Account> accountOwnerUpdateList = new List<Account>();
            for (Id accId : branchModelIdMap.keySet()) {
                Id terrId = branchModelIdMap.get(accId);
                for (Territory_Pincode_Mapping__c mapRec : filteredTerritoryPinMappings) {
                    if (mapRec.Assigned_To__c != null &&
                        zoneTerritoryIdMap.containsKey(mapRec.Territory_Zone_Name__c) &&
                        zoneTerritoryIdMap.get(mapRec.Territory_Zone_Name__c) == terrId) {
                        accountOwnerUpdateList.add(new Account(Id = accId, OwnerId = mapRec.Assigned_To__c));
                        break;
                    }
                }
            }
            if (!accountOwnerUpdateList.isEmpty()) {
                try {
                     Database.update(accountOwnerUpdateList, false); 
                   
                }
                catch (Exception e) { System.debug('Error updating owners: ' + e.getMessage()); }
            }
        }

        System.debug('teamMembersToInsert==>'+teamMembersToInsert);

        if (!teamMembersToInsert.isEmpty()) {
            try {
                System.debug('teamMembersToInsert==>'+teamMembersToInsert);
                 Database.insert(teamMembersToInsert, false); 
                 System.debug('teamMembersToInsert11==>'+teamMembersToInsert);
                  return 'Success';
                 
            }catch (Exception e) { 
                System.debug('Error inserting team members: ' + e.getMessage()); 
            }
        }

        if (!territoryAssociationsToInsert.isEmpty()) {
            System.debug('territoryAssociationsToInsert==>'+territoryAssociationsToInsert);
            try { 
                Database.insert(territoryAssociationsToInsert, false);
            
             }
            catch (Exception e) { System.debug('Error inserting territory associations: ' + e.getMessage()); }
        }

        

       

        return 'Success';
    }


    
    @AuraEnabled
public static String getLeadOwner(String leadId) {
    System.debug('leadId => ' + leadId);

    // Fetch Lead record
    if(String.isBlank(leadId)) {
        return 'Lead Id is required';
    }
    Lead leadRecord = [
        SELECT Id, PostalCode, Business_Unit__c, Customer_Type__c, Lead_Owner_Assignment_Status__c
        FROM Lead
        WHERE Id = :leadId
        LIMIT 1
    ];

    // Get owner mapping
    Map<Id, Id> ownerMap = getLeadOwnerBasisPincode(new List<Lead>{ leadRecord });

    String statusMessage;

    if (ownerMap == null || ownerMap.isEmpty()) {
        // No owner found, handle based on Customer_Type
        if (leadRecord.Customer_Type__c == 'Client' ||
            leadRecord.Customer_Type__c == 'Contractor' ||
            leadRecord.Customer_Type__c == 'Channel partner') {

            leadRecord.Assign_Lead_Owner_By_Pincode__c = true;
            leadRecord.Lead_Owner_Assignment_Status__c =
                'No Solution Consultant found for this Lead. ' +
                'Checked based on Postal Code: ' + leadRecord.PostalCode +
                ' and Business Unit: ' + leadRecord.Business_Unit__c +
                '. No matching Territory Pincode Mapping or assigned user with role = Solution Consultant. ' +
                'Checked on ' + System.now() + ' by Assignment Batch.';

            statusMessage = 'No Solution consultant for this Lead.';

        } else if (leadRecord.Customer_Type__c == 'Specifier') {

            leadRecord.Assign_Lead_Owner_By_Pincode__c = true;
            leadRecord.Lead_Owner_Assignment_Status__c =
                'No Specification Consultant found for this Lead. ' +
                'Checked based on Postal Code: ' + leadRecord.PostalCode +
                ' and Business Unit: ' + leadRecord.Business_Unit__c +
                '. No matching Territory Pincode Mapping or assigned user with role = Specification Consultant. ' +
                'Checked on ' + System.now() + ' by Assignment Batch.';

            statusMessage = 'No Specification consultant for this Lead.';

        } else {
            // Owner found in ownerMap
            Id newOwnerId = ownerMap.get(leadRecord.Id);
            if (newOwnerId != null) {
                leadRecord.OwnerId = newOwnerId;
                leadRecord.Assign_Lead_Owner_By_Pincode__c = false;
                leadRecord.Lead_Owner_Assignment_Status__c = 'Owner assigned successfully.';
                statusMessage = 'Lead Owner updated successfully: ' + newOwnerId;
            } else {
                statusMessage = 'No changes applied.';
            }
        }
    } else {
        // Owner map not empty but no updates done above
        leadRecord.Assign_Lead_Owner_By_Pincode__c = false;
        leadRecord.Lead_Owner_Assignment_Status__c = 'Owner assigned successfully.';
        statusMessage = 'Owner assigned successfully from mapping.';
    }

    update leadRecord;
    return statusMessage;
}

    
    /**Refined Method  of Lead  SQL Assignment */
    @AuraEnabled
    public static Map<Id, Id> getLeadOwnerBasisPincode(List<Lead> leadList) {
        Map<Id, Id> lidXassignedUserMap = new Map<Id, Id>();
        Set<String> pincodeBuKeys = new Set<String>();
        Map<String, Territory_Pincode_Mapping__c> buPinToRecordMap = new Map<String, Territory_Pincode_Mapping__c>();
        set<String> userIds = new Set<String>();
        List<User> territoryUsers = new List<User>();
        Map<Id, String> userIdToRoleMap = new Map<Id, String>();

        if (leadList == null || leadList.isEmpty()) return lidXassignedUserMap;
        String role;
        for (Lead le : leadList) {
            if (!String.isBlank(le.PostalCode) && !String.isBlank(le.Business_Unit__c)) {
                String uniqueKey = le.PostalCode + '|' + le.Business_Unit__c;
                pincodeBuKeys.add(uniqueKey);
            }
            if(le.Customer_Type__c == 'Specifier'){
                role = 'Specification Consultant';
            }else{
                 role = 'Solution Consultant';
            }
            
        }
        if (pincodeBuKeys.isEmpty()) return lidXassignedUserMap;

        for (Territory_Pincode_Mapping__c tmap : [SELECT Id, Pincode__c, Business_Unit__c, Pincode_With_BU__c, Assigned_To__c,Role__c FROM Territory_Pincode_Mapping__c WHERE Pincode_With_BU__c IN :pincodeBuKeys and Role__c =: role]) {
            buPinToRecordMap.put(tmap.Pincode_With_BU__c, tmap);
            userIds.add(tmap.Assigned_To__c);
        }

        territoryUsers = QueryRepository.getUsersByIds(userIds);

        for (User u : territoryUsers) {
            if (u.UserRole != null) {
                userIdToRoleMap.put(u.Id, u.UserRole.Name);
            }
        }

        for (Lead le : leadList) {
            if (!String.isBlank(le.PostalCode) && !String.isBlank(le.Business_Unit__c)) {
                String uniqueKey = le.PostalCode + '|' + le.Business_Unit__c;
                System.debug('uniqueKey==>'+uniqueKey);
                if (buPinToRecordMap.containsKey(uniqueKey)) {
                    Territory_Pincode_Mapping__c mapRec = buPinToRecordMap.get(uniqueKey);
                    System.debug('mapRec==>'+mapRec);
                    System.debug('lidXassignedUserMap==>'+lidXassignedUserMap);

                    if (mapRec.Assigned_To__c != null && !lidXassignedUserMap.containsKey(le.Id)) {
                        System.debug('le.Customer_type__c==>'+le.Customer_type__c);

                        if (userIdToRoleMap.containsKey(mapRec.Assigned_To__c) && userIdToRoleMap.get(mapRec.Assigned_To__c) == 'Solution Consultant') {
                            if(le.Customer_type__c != 'Specifier'){
                                lidXassignedUserMap.put(le.Id, mapRec.Assigned_To__c);
                            system.debug('lidXassignedUserMap ==> ' + lidXassignedUserMap);
                            }
                            
                            
                        }else if (userIdToRoleMap.containsKey(mapRec.Assigned_To__c) && userIdToRoleMap.get(mapRec.Assigned_To__c) == 'Specification Consultant') {
                            
                            lidXassignedUserMap.put(le.Id, mapRec.Assigned_To__c);
                            system.debug('lidXassignedUserMap ==> ' + lidXassignedUserMap);
                        }
                    }
                }
            }
        }
        return lidXassignedUserMap;
    }
    
/*
    @AuraEnabled
    public static Map<Id, Id> getLeadOwnerBasisPincode(List<Lead> leadList) {
    Map<Id, Id> lidXassignedUserMap = new Map<Id, Id>();
    Set<String> pincodeBuKeys = new Set<String>();
    Set<String> pincodeKeys = new Set<String>();
    Map<String, Territory_Pincode_Mapping__c> buPinToRecordMap = new Map<String, Territory_Pincode_Mapping__c>();
    Map<String, Territory_Pincode_Mapping__c> pinToRecordMap = new Map<String, Territory_Pincode_Mapping__c>();
    Set<String> userIds = new Set<String>();
    List<User> territoryUsers = new List<User>();
    Map<Id, String> userIdToRoleMap = new Map<Id, String>();

    System.debug('leadList==>'+leadList);

    if (leadList == null || leadList.isEmpty()) return lidXassignedUserMap;

    // Collect keys
    for (Lead le : leadList) {
        System.debug('le==>'+le);
        System.debug('le==>'+le.PostalCode);
        
        if (!String.isBlank(le.PostalCode)) {
            System.debug('le.Customer_Type__c==>'+le.Customer_Type__c);
            if (le.Customer_Type__c == 'Specifier') {
                System.debug('le==>'+le.PostalCode);
                pincodeKeys.add(le.PostalCode);
            } else if (!String.isBlank(le.Business_Unit__c) &&
                       (le.Customer_Type__c == 'Client' || le.Customer_Type__c == 'Contractor' || le.Customer_Type__c == 'Channel partner')) {
                String uniqueKey = le.PostalCode + '|' + le.Business_Unit__c;
                pincodeBuKeys.add(uniqueKey);
            }
        }
    }

    System.debug('pincodeKeys==>'+pincodeKeys);

    if (pincodeBuKeys.isEmpty() && pincodeKeys.isEmpty()) return lidXassignedUserMap;

    // Query Territory Mapping for both cases
    List<Territory_Pincode_Mapping__c> tmapList = [
    SELECT Id, Pincode__c, Business_Unit__c, Pincode_With_BU__c, Assigned_To__c
    FROM Territory_Pincode_Mapping__c
    WHERE Pincode_With_BU__c IN :pincodeBuKeys
       OR Pincode__c IN :pincodeKeys
];

// Null/Empty check
if (tmapList != null && !tmapList.isEmpty()) {
    for (Territory_Pincode_Mapping__c tmap : tmapList) {
        // Only process if record itself is not null
        if (tmap == null) continue;

        if (!String.isBlank(tmap.Pincode_With_BU__c)) {
            buPinToRecordMap.put(tmap.Pincode_With_BU__c, tmap);
        }
        if (!String.isBlank(tmap.Pincode__c)) {
            pinToRecordMap.put(tmap.Pincode__c, tmap);
        }
        if (tmap.Assigned_To__c != null) {
            userIds.add(tmap.Assigned_To__c);
        }
    }
} else {
    System.debug('No Territory_Pincode_Mapping__c records found for given keys.');
     List<Lead> leadsToUpdate = new List<Lead>();
    for (Lead le : leadList) {
        le.Assign_Lead_Owner_By_Pincode__c = true;
        le.Lead_Owner_Assignment_Status__c = 
            'No Territory Pincode Mapping records found for given keys. Checked on ' + System.now();
        leadsToUpdate.add(le);
    }

    if (!leadsToUpdate.isEmpty()) {
        try {
            update leadsToUpdate;
        } catch (DmlException e) {
            System.debug('Error updating leads: ' + e.getMessage());
        }
    }
    return lidXassignedUserMap;
}


    // Query users
    territoryUsers = QueryRepository.getUsersByIds(userIds);
    for (User u : territoryUsers) {
        if (u.UserRole != null) {
            userIdToRoleMap.put(u.Id, u.UserRole.Name);
        }
    }

    // Assign owners OR set failure fields
    for (Lead le : leadList) {
        if (String.isBlank(le.PostalCode)) {
            le.Assign_Lead_Owner_By_Pincode__c = true;
            le.Lead_Owner_Assignment_Status__c = 
                'Lead Owner not assigned because Postal Code is missing. ' +
                'Checked on ' + System.now() + ' by Assignment Batch.';
            continue;
        }

        Boolean assigned = false;

        // Case 1: Client/Contractor/Channel partner → Solution Consultant based on PostalCode+BU
        if ((le.Customer_Type__c == 'Client' || le.Customer_Type__c == 'Contractor' || le.Customer_Type__c == 'Channel partner') 
            && !String.isBlank(le.Business_Unit__c)) {
            
            String uniqueKey = le.PostalCode + '|' + le.Business_Unit__c;
            if (buPinToRecordMap.containsKey(uniqueKey)) {
                Territory_Pincode_Mapping__c mapRec = buPinToRecordMap.get(uniqueKey);
                if (mapRec.Assigned_To__c != null && !lidXassignedUserMap.containsKey(le.Id)) {
                    if (userIdToRoleMap.get(mapRec.Assigned_To__c) == 'Solution Consultant') {
                        lidXassignedUserMap.put(le.Id, mapRec.Assigned_To__c);
                        System.debug('Assigned Solution Consultant: ' + mapRec.Assigned_To__c + ' for Lead ' + le.Id);
                        assigned = true;
                    }
                }
            }

            // If not assigned, set failure info
            if (!assigned) {
                le.Assign_Lead_Owner_By_Pincode__c = true;
                le.Lead_Owner_Assignment_Status__c = 
                    'No Solution Consultant found for this Lead. ' +
                    'Checked based on Postal Code: ' + le.PostalCode +
                    ' and Business Unit: ' + le.Business_Unit__c + 
                    '. No matching Territory Pincode Mapping or assigned user with role = Solution Consultant. ' +
                    'Checked on ' + System.now() + ' by Assignment Batch.';
            }
        }

        // Case 2: Specifier → Specification Consultant based on PostalCode only
        else if (le.Customer_Type__c == 'Specifier') {
            if (pinToRecordMap.containsKey(le.PostalCode)) {
                Territory_Pincode_Mapping__c mapRec = pinToRecordMap.get(le.PostalCode);
                if (mapRec.Assigned_To__c != null && !lidXassignedUserMap.containsKey(le.Id)) {
                    if (userIdToRoleMap.get(mapRec.Assigned_To__c) == 'Specification Consultant') {
                        lidXassignedUserMap.put(le.Id, mapRec.Assigned_To__c);
                        System.debug('Assigned Specification Consultant: ' + mapRec.Assigned_To__c + ' for Lead ' + le.Id);
                        assigned = true;
                    }
                }
            }

            // If not assigned, set failure info
            if (!assigned) {
                le.Assign_Lead_Owner_By_Pincode__c = true;
                le.Lead_Owner_Assignment_Status__c = 
                    'No Specification Consultant found for this Lead. ' +
                    'Checked based on Postal Code: ' + le.PostalCode +
                    '. No matching Territory Pincode Mapping or assigned user with role = Specification Consultant. ' +
                    'Checked on ' + System.now() + ' by Assignment Batch.';
            }
        }

        // Case 3: Other Customer Types (not handled)
        else {
            le.Assign_Lead_Owner_By_Pincode__c = true;
            le.Lead_Owner_Assignment_Status__c = 
                'Lead Owner not assigned. Customer Type not handled in assignment logic: ' + le.Customer_Type__c + 
                '. Checked on ' + System.now() + ' by Assignment Batch.';
        }
    }

    return lidXassignedUserMap;
}

*/




    

      /**
     * Use this method to assign territories basis Pincode of opportunity Object.
     */
    
     public static String assignOpportunityOwnerBasisPincode(String oppId, String visitId) {
        if (String.isBlank(oppId)) return null;

        List<Opportunity> oppList = QueryRepository.getOpportunitiesById(new Set<Id>{oppId});
        if (oppList.isEmpty()) return null;

        Opportunity opp = oppList[0];
        if (String.isBlank(opp.Billing_Address__PostalCode__s)) return null;

        String pincode = opp.Billing_Address__PostalCode__s;
        List<Territory_Pincode_Mapping__c> mappings =  QueryRepository.getMappingsByPincode(pincode, 'CTS');
        if (mappings.isEmpty()) return null;

        Territory_Pincode_Mapping__c mappingRec = mappings[0];
        if (mappingRec.Assigned_To__c == null)  return null;

        return mappingRec.Assigned_To__c;
    }

    /**
    * Use this method to assign territories basis Pincode of Sample on Visit Object.
    */
    public static Id assignSampleVisitOwner(String sampleId, String visitId) {
        if (String.isBlank(sampleId)) return null;

        List<Sample_Demo__c> sampleList = QueryRepository.getSamplesById(new Set<Id>{sampleId});
        if (sampleList.isEmpty()) return null;

        Sample_Demo__c sample = sampleList[0];
        if (String.isBlank(sample.Ship_To__PostalCode__s)) return null;

        String pincode = sample.Ship_To__PostalCode__s;
        List<Territory_Pincode_Mapping__c> mappings = QueryRepository.getMappingsByPincode(pincode, 'CTS');
        if (mappings.isEmpty()) return null;

        Territory_Pincode_Mapping__c mappingRec = mappings[0];
        if (mappingRec.Assigned_To__c == null) return null;

        return mappingRec.Assigned_To__c;
    }

    /** 
    * Update Visit Owner based on PinCode of Project 
    */
    public static Id assignProjectOwnerBasisPincode(String projectId, String visitId) {
        if (String.isBlank(projectId)) return null;

        List<Project__c> projectList = QueryRepository.getProjectsById(new Set<Id>{projectId});
        if (projectList.isEmpty()) return null;

        Project__c project = projectList[0];
        if (String.isBlank(project.Project_Location__PostalCode__s)) return null;

        String pincode = project.Project_Location__PostalCode__s;

        List<Territory_Pincode_Mapping__c> mappings = QueryRepository.getMappingsByPincode(pincode, 'CTS');
        if (mappings.isEmpty()) return null;

        Territory_Pincode_Mapping__c mappingRec = mappings[0];
        if (mappingRec.Assigned_To__c == null) return null;

        return mappingRec.Assigned_To__c;
    }

    private static void addAssociation(List<ObjectTerritory2Association> territoryAssociationsToInsert, Id accId, Id territoryId) {
        territoryAssociationsToInsert.add(new ObjectTerritory2Association(
            AssociationCause = 'Territory2Manual',
            ObjectId = accId,
            Territory2Id = territoryId
        ));
    }

}