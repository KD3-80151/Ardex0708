public with sharing class TechnicalApprovalController {

    // Wrapper class for picklist values
    public class PicklistValue {
        @AuraEnabled public String label;
        @AuraEnabled public String value;

        public PicklistValue(String label, String value) {
            this.label = label;
            this.value = value;
        }
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, List<PicklistValue>> getPicklistValues() {
        Map<String, List<PicklistValue>> picklistMap = new Map<String, List<PicklistValue>>();
        List<String> fields = new List<String>{'Sub_Stage__c'};
        for (String fieldName : fields) {
            List<PicklistValue> values = new List<PicklistValue>();
            Schema.DescribeFieldResult fieldResult = Opportunity.getSObjectType().getDescribe().fields.getMap().get(fieldName).getDescribe();
            List<Schema.PicklistEntry> ple = fieldResult.getPicklistValues();
            for (Schema.PicklistEntry p : ple) {
                values.add(new PicklistValue(p.getLabel(), p.getValue()));
            }
            picklistMap.put(fieldName, values);
        }
        return picklistMap;
    }

    @AuraEnabled(cacheable=false)
    public static Map<String, Object> getOpportunityDetails(Id opportunityId) {
        Map<String, Object> result = new Map<String, Object>();
        System.debug('recordId'+opportunityId);
        try {
            List<Opportunity> opp = [ SELECT Id, Name, AccountId, StageName,Sub_Stage__c,Contractor_Details__c, (SELECT Product2.Name FROM OpportunityLineItems),(SELECT Id From Samples__r) FROM Opportunity WHERE Id = :opportunityId LIMIT 1 ];
            result.put('opportunity', !opp.isEmpty() ? opp[0] : null);
            List<Contact> contacts = [ SELECT Id, FirstName, LastName, Phone FROM Contact WHERE AccountId = :opp[0].AccountId ];
            result.put('contacts', contacts);
        } catch (Exception ex) {
            System.debug('Failed to fetch Opportunity details: '+ex.getMessage());
            throw new AuraHandledException(
                'Failed to fetch Opportunity details: ' + ex.getMessage()
            );
        }
        return result;
    }

    @AuraEnabled
    public static void createLeadAndUpdateOpportunity(String opportunityId, String selectedContactId) {
        Integer productCount = [SELECT count() FROM OpportunityLineItem WHERE OpportunityId = :opportunityId];
        if (productCount == 0) {
            throw new AuraHandledException('Error: Opportunity must have related products to proceed with Technical Approval.');
        }
        List<Opportunity> opp = [SELECT Id, Name, Division_Code__c, Amount, StageName, Shipping_Address__c, Shipping_Address__Street__s, Shipping_Address__City__s,Project__c,
                Shipping_Address__StateCode__s, Shipping_Address__PostalCode__s, Shipping_Address__CountryCode__s,
                (SELECT Id,Name,(SELECT Id,File_Url__c,Name FROM Sub_Documents__r WHERE Tender_Uploaded_From__c = 'Specification Opportunity') FROM Documents__r WHERE Name = 'Tender Document') FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
        List<Contact> c = [ SELECT Id, FirstName, LastName, Phone FROM Contact WHERE Id = :selectedContactId LIMIT 1];
        List<OpportunityLineItem> relatedProducts = [SELECT Product2Id,Product2.Name FROM OpportunityLineItem WHERE OpportunityId = :opportunityId];
        
        List<String> productNameList = new List<String>();
        String productNames = '';
        if(!relatedProducts.isEmpty()){
            for (OpportunityLineItem oli : relatedProducts) {
                productNameList.add(oli.Product2.Name);
            }
            productNames = String.join(productNameList, '; ');
        }

        Id leadRtId = Schema.SObjectType.Lead.getRecordTypeInfosByDeveloperName().get('SQL').getRecordTypeId();
        Lead newLead = new Lead(
            RecordTypeId = leadRtId,
            Customer_type__c = 'Client',
            Project__c = opp[0].Project__c,
            Specification_Opportunity__c = opp[0].Id,
            Specification_Opportunity_Amount__c = opp[0].Amount,
            Proposed_division_code__c = opp[0].Division_Code__c,
            Business_Unit__c = getFirstControllingValueForDependentValue(
                'Lead', 
                'Business_Unit__c', 
                'Proposed_division_code__c', 
                opp[0].Division_Code__c
            ),
            Marketing_Qualified__c = true,
            Street = opp[0].Shipping_Address__Street__s,
            City = opp[0].Shipping_Address__City__s,
            StateCode = opp[0].Shipping_Address__StateCode__s,
            PostalCode = opp[0].Shipping_Address__PostalCode__s,
            CountryCode = opp[0].Shipping_Address__CountryCode__s,
            Opportunity_Specification_Product_Names__c = productNames,
            FirstName = c[0].FirstName,
            LastName = c[0].LastName,
            Phone = c[0].Phone,
            Status = 'New',
            Bypass_Validation__c = true,
            Company = '<' + opp[0].Name + '>'
        );
        insert newLead;
        leadController.createVisitForJourney(new List<Id> { newLead.Id });

        List<Product_Interested_In__c> productsToInsert = new List<Product_Interested_In__c>();
        for (OpportunityLineItem oli : relatedProducts) {
            Product_Interested_In__c productInterest = new Product_Interested_In__c(Lead__c = newLead.Id, Product__c = oli.Product2Id);
            productsToInsert.add(productInterest);
        }

        if (!productsToInsert.isEmpty()) {
            insert productsToInsert;
        }

        List<Lead> leadList = new List<Lead>{newLead};
        Map<Id, Id> ownerMap = TerritoryAssignmentUtility.getLeadOwnerBasisPincode(leadList);
        if (ownerMap.containsKey(newLead.Id)) {
            newLead.OwnerId = ownerMap.get(newLead.Id);
            update newLead;
        }

        opp[0].StageName = 'Technical Approval'; 
        opp[0].Sub_Stage__c = 'Accepted';
        opp[0].Technical_Approved_Date__c = Date.today();
        update opp[0];
        // if(newLead.Id != null){
        //     List<Lead> newleadList = [SELECT Id,Name,(SELECT Id FROM Documents__r WHERE Name = 'Tender Document') FROM Lead WHERE Id =: newLead.Id LIMIT 1];
        //     if(!opp.isEmpty() && opp[0].Documents__r.size() > 0 && opp[0].Documents__r[0].Sub_Documents__r.size() > 0 && !newleadList.isEmpty() && newleadList[0].Documents__r.size() > 0){
        //         Sub_Document__c tenderDocForLead = new Sub_Document__c();
        //         tenderDocForLead.Name = opp[0].Documents__r[0].Sub_Documents__r[0].Name;
        //         tenderDocForLead.File_Url__c = opp[0].Documents__r[0].Sub_Documents__r[0].File_Url__c;
        //         tenderDocForLead.Document__c = newleadList[0].Documents__r[0].Id;
        //         insert tenderDocForLead;
        //     }
        // }
    }
    
    @AuraEnabled
    public static void updateSubStageOnly(Id opportunityId, String subStageValue) {
        Opportunity opp = new Opportunity( Id = opportunityId, Sub_Stage__c = subStageValue );
        update opp;
    }

    public static String getFirstControllingValueForDependentValue(
        String objectName, 
        String controllingFieldName, 
        String dependentFieldName, 
        String dependentValue
    ) {
        Set<String> controllingValues = getControllingValuesForDependentValue(
            objectName, controllingFieldName, dependentFieldName, dependentValue
        );
        
        if (!controllingValues.isEmpty()) {
            return new List<String>(controllingValues)[0];
        }
        return null;
    }

    public static Set<String> getControllingValuesForDependentValue(
        String objectName, 
        String controllingFieldName, 
        String dependentFieldName, 
        String dependentValue
    ) {
        Set<String> controllingValues = new Set<String>();
        
        // Get the object describe
        Schema.SObjectType objType = Schema.getGlobalDescribe().get(objectName);
        
        if (objType != null) {
            // Get the dependent field describe
            Schema.DescribeFieldResult dependentFieldDescribe = objType.getDescribe()
                .fields.getMap()
                .get(dependentFieldName)
                .getDescribe();
            
            // Get the controlling field describe
            Schema.DescribeFieldResult controllingFieldDescribe = objType.getDescribe()
                .fields.getMap()
                .get(controllingFieldName)
                .getDescribe();
            
            // Get all valid dependent picklist values
            List<Schema.PicklistEntry> dependentPicklistValues = dependentFieldDescribe.getPicklistValues();
            
            // Get field dependency
            Schema.sObjectField controllingField = controllingFieldDescribe.getSObjectField();
            Schema.sObjectField dependentField = dependentFieldDescribe.getSObjectField();
            
            // Get the dependent picklist entries
            List<Schema.PicklistEntry> controllingPicklistValues = controllingFieldDescribe.getPicklistValues();
            
            // Iterate through valid combinations
            for (Schema.PicklistEntry controllingEntry : controllingPicklistValues) {
                String controllingValue = controllingEntry.getValue();
                
                // Get valid dependent values for this controlling value
                List<Schema.PicklistEntry> validDependentValues = getDependentOptions(
                    controllingField, 
                    dependentField, 
                    controllingValue
                );
                
                // Check if our dependent value is valid for this controlling value
                for (Schema.PicklistEntry dependentEntry : validDependentValues) {
                    if (dependentEntry.getValue() == dependentValue) {
                        controllingValues.add(controllingValue);
                        break;
                    }
                }
            }
        }
        
        return controllingValues;
    }
    
    /**
     * Helper method to get dependent options for a controlling value
     */
    private static List<Schema.PicklistEntry> getDependentOptions(
        Schema.sObjectField controllingField, 
        Schema.sObjectField dependentField, 
        String controllingValue
    ) {
        List<Schema.PicklistEntry> dependentValues = new List<Schema.PicklistEntry>();
        
        // Get the controlling field name
        String controllingFieldName = controllingField.getDescribe().getName();
        
        // Get all dependent options
        Map<String, List<Schema.PicklistEntry>> dependentOptionsMap = getDependentPicklistOptions(
            controllingField, 
            dependentField
        );
        
        // Return the list for the specific controlling value
        if (dependentOptionsMap.containsKey(controllingValue)) {
            return dependentOptionsMap.get(controllingValue);
        }
        
        return dependentValues;
    }
    
    /**
     * Gets all dependent picklist options mapped by controlling values
     */
    private static Map<String, List<Schema.PicklistEntry>> getDependentPicklistOptions(
        Schema.sObjectField controllingField, 
        Schema.sObjectField dependentField
    ) {
        Map<String, List<Schema.PicklistEntry>> dependentOptionsMap = new Map<String, List<Schema.PicklistEntry>>();
        
        // Get the dependent picklist values
        List<Schema.PicklistEntry> dependentEntries = dependentField.getDescribe().getPicklistValues();
        
        // Get valid for each controlling value
        for (Schema.PicklistEntry dependentEntry : dependentEntries) {
            if (dependentEntry.isActive()) {
                // Get the valid controlling values for this dependent value
                String jsonString = JSON.serialize(dependentEntry);
                Map<String, Object> entryMap = (Map<String, Object>)JSON.deserializeUntyped(jsonString);
                
                if (entryMap.containsKey('validFor')) {
                    String validFor = (String)entryMap.get('validFor');
                    List<String> controllingValues = getControllingValuesFromValidFor(
                        controllingField, 
                        validFor
                    );
                    
                    for (String controllingValue : controllingValues) {
                        if (!dependentOptionsMap.containsKey(controllingValue)) {
                            dependentOptionsMap.put(controllingValue, new List<Schema.PicklistEntry>());
                        }
                        dependentOptionsMap.get(controllingValue).add(dependentEntry);
                    }
                }
            }
        }
        
        return dependentOptionsMap;
    }
    
    /**
     * Decodes the validFor string to get controlling values
     */
    private static List<String> getControllingValuesFromValidFor(
        Schema.sObjectField controllingField, 
        String validFor
    ) {
        List<String> controllingValues = new List<String>();
        
        if (String.isNotBlank(validFor)) {
            // Get controlling picklist values
            List<Schema.PicklistEntry> controllingEntries = controllingField.getDescribe().getPicklistValues();
            
            // Decode the validFor string
            List<Integer> bits = base64ToBits(validFor);
            
            for (Integer i = 0; i < bits.size(); i++) {
                if (bits[i] == 1 && i < controllingEntries.size()) {
                    controllingValues.add(controllingEntries[i].getValue());
                }
            }
        }
        
        return controllingValues;
    }
    
    /**
     * Converts base64 string to bit array
     */
    private static List<Integer> base64ToBits(String validFor) {
        if (validFor == null) return new List<Integer>();
        
        List<Integer> bits = new List<Integer>();
        String alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
        
        for (Integer i = 0; i < validFor.length(); i++) {
            String currentChar = validFor.substring(i, i + 1);
            Integer val = alphabet.indexOf(currentChar);
            
            for (Integer bit = 5; bit >= 0; bit--) {
                bits.add((val & (1 << bit)) != 0 ? 1 : 0);
            }
        }
        
        return bits;
    }
}