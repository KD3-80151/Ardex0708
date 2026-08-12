public without sharing class NavigateToNewOppController {
    public class ShipAddress {
        @AuraEnabled public String Id { get; set; }
        @AuraEnabled public Address address { get; set; }
    }
    public class AddressWrapper {
        @AuraEnabled public Address billAddress { get; set; }
        @AuraEnabled public List<ShipAddress> shipAddresses { get; set; }
        @AuraEnabled public Map<String, String> stateMap { get; set; }
        @AuraEnabled public Map<String, String> countryMap { get; set; }
        @AuraEnabled public Account accRec { get; set; }
        @AuraEnabled public Lead convertedLead { get; set; }
        @AuraEnabled public Opportunity salesOppOfspecificationOpp { get; set; }
        @AuraEnabled public List<OpportunityLineItem> olis { get; set; }
        @AuraEnabled public Id opportunityRecordTypeId { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static AddressWrapper getAccountAddresses(Id accountId) {
        if (String.isBlank(accountId)) return null;

        AddressWrapper wrap = new AddressWrapper();
        wrap.shipAddresses = new List<ShipAddress>();
        wrap.convertedLead = new Lead();
        wrap.salesOppOfspecificationOpp = new Opportunity();
        wrap.olis = new List<OpportunityLineItem>();
        Map<String, String> stateCodeMap = new Map<String, String>();
        Map<String, String> countryCodeMap = new Map<String, String>();

        // Query Account compound addresses
        Account acc = [
            SELECT Id,Name, BillingAddress, ShippingAddress, Division_Code__c, RecordType.Id, RecordType.Name
            FROM Account
            WHERE Id = :accountId
            LIMIT 1
        ];

        List<Lead> convertedLead = [SELECT Id, IsConverted, ConvertedAccountId, Specification_Opportunity__c FROM Lead WHERE IsConverted = true AND ConvertedAccountId = :acc.Id];
        if(!convertedLead.isEmpty() && convertedLead[0].Specification_Opportunity__c != null) {
            wrap.convertedLead = convertedLead[0];
            List<Opportunity> salesOppOfspecificationOpp = [SELECT Id, Opportunity__c, RecordType.Name FROM Opportunity WHERE AccountId = :acc.Id AND Opportunity__c = :convertedLead[0].Specification_Opportunity__c AND RecordType.Name = 'Sales'];
            if(salesOppOfspecificationOpp.isEmpty()) {
                // wrap.salesOppOfspecificationOpp = salesOppOfspecificationOpp[0];
                List<OpportunityLineItem> olis = [SELECT ID, Product2Id, UnitPrice, ServiceDate, OpportunityId, Quantity, Product_Group__c, PricebookEntryId FROM OpportunityLineItem WHERE OpportunityId = :convertedLead[0].Specification_Opportunity__c];
                wrap.olis = olis;
            }
        }
        Id opportunityRecordTypeId;
        if(acc != null && acc.RecordType.Name == 'Specifier'){
            opportunityRecordTypeId = [ SELECT Id FROM RecordType WHERE SObjectType = 'Opportunity' AND Name = 'Specification' LIMIT 1 ].Id;
        }else{
            opportunityRecordTypeId = [ SELECT Id FROM RecordType WHERE SObjectType = 'Opportunity' AND Name = 'Sales' LIMIT 1 ].Id;
        }
        wrap.opportunityRecordTypeId = opportunityRecordTypeId;
        wrap.accRec = acc;
        // Sold To = Billing
        wrap.billAddress = acc.BillingAddress;

        // Ship To: Account Shipping
        if (acc.ShippingAddress != null) {
            ShipAddress accShip = new ShipAddress();
            accShip.Id = acc.Id; // unique row id
            accShip.address = acc.ShippingAddress;
            wrap.shipAddresses.add(accShip);
        }

        // Ship To: Address__c related list (assumes Shipping_Address__c is Address type)
        for (Address__c a : [
            SELECT Id, Shipping_Address__c, Account__c, CreatedDate
            FROM Address__c
            WHERE Account__c = :accountId
            ORDER BY CreatedDate
        ]) {
            if (a.Shipping_Address__c != null) {
                ShipAddress rel = new ShipAddress();
                rel.Id = a.Id;
                rel.address = a.Shipping_Address__c;
                wrap.shipAddresses.add(rel);
            }
        }

        Schema.DescribeFieldResult countryDfr = Account.BillingAddress.getDescribe();
        for (Schema.PicklistEntry p : countryDfr.getPicklistValues()) {
            if (!countryCodeMap.containsKey(p.getLabel())) {
                countryCodeMap.put(p.getLabel(), p.getValue());
            }
        }

        Schema.DescribeFieldResult stateDfr = Account.BillingAddress.getDescribe();
        for (Schema.PicklistEntry p : stateDfr.getPicklistValues()) {
            if (!stateCodeMap.containsKey(p.getLabel())) {
                stateCodeMap.put(p.getLabel(), p.getValue());
            }
        }

        wrap.stateMap = stateCodeMap;
        wrap.countryMap = countryCodeMap;
        return wrap;
    }

    @AuraEnabled
    public static String createOlis(List<OpportunityLineItem> olis, String oppId) {
        System.debug('oppId ===> ' + oppId);
        if(oppId == '' || oppId == null || olis.isEmpty()) {
            return 'Inputs are missing'; 
        }
        try{
            for(OpportunityLineItem oli : olis) {
                oli.Id = null;
                oli.OpportunityId = oppId;
            }
            insert olis;
            return 'success';
        }catch(Exception e) {
            System.debug('Error : ' + e.getMessage() + ' at Line: ' + e.getLineNumber() + ' Stack Trace: ' + e.getStackTraceString());
            return 'Error : ' + e.getMessage() + ' at Line: ' + e.getLineNumber() + ' Stack Trace: ' + e.getStackTraceString();
        }
    }

    public class ProjectAddressWrapper {
        @AuraEnabled public String Id { get; set; }
        @AuraEnabled public String street { get; set; }
        @AuraEnabled public String city { get; set; }
        @AuraEnabled public String state { get; set; }
        @AuraEnabled public String postalCode { get; set; }
        @AuraEnabled public String country { get; set; }
    }

    @AuraEnabled
    public static ProjectAddressWrapper getProjectAddress(String projectId){
        ProjectAddressWrapper wrap = new ProjectAddressWrapper();
        try {
            Project__c proj = [
                SELECT Id, Name,
                    Project_Location__Street__s,
                    Project_Location__City__s,
                    Project_Location__PostalCode__s,
                    Project_Location__StateCode__s,
                    Project_Location__CountryCode__s
                FROM Project__c
                WHERE Id = :projectId
                LIMIT 1
            ];
            
            wrap.Id = proj.Id;
            wrap.street = proj.Project_Location__Street__s;
            wrap.city = proj.Project_Location__City__s;
            wrap.state = proj.Project_Location__StateCode__s;
            wrap.postalCode = proj.Project_Location__PostalCode__s;
            wrap.country = proj.Project_Location__CountryCode__s;
            
            return wrap;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, List<Map<String, String>>> getAllPickListValForAddress(Map<String, String> ObjectByField) {
        Map<String, List<Map<String, String>>> picklistValByField = new Map<String, List<Map<String, String>>>();
        
        for (String field : ObjectByField.keySet()) {
            List<Map<String, String>> picklistValues = getPicklistValuesForAddress(ObjectByField.get(field), field);
            picklistValByField.put(field, picklistValues);
        }
        return picklistValByField;
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getPicklistValuesForAddress(String objName, String fieldName) {
        List<Map<String, String>> options = new List<Map<String, String>>();
        Schema.SObjectType objSobjectType = Schema.getGlobalDescribe().get(objName);
        Schema.DescribeSObjectResult objDescribeSobject = objSobjectType.getDescribe();
        Map<String, Schema.SObjectField> mapFields = objDescribeSobject.fields.getMap();
        List<Schema.PicklistEntry> lstPickListValues = mapFields.get(fieldName).getDescribe().getPickListValues();
        
        for (Schema.PicklistEntry picklistEntry : lstPickListValues) {
            Map<String, String> picklistItem = new Map<String, String>();
            picklistItem.put('label', picklistEntry.getLabel());
            picklistItem.put('value', picklistEntry.getValue());
            options.add(picklistItem);
        }
        return options;
    }
    

    @AuraEnabled(cacheable= true)
    public static Map<String, List<String>> getFieldDependencies(String objectName, String controllingField, String dependentField)
    {
        Map<String, List<String>> controllingInfo = new Map<String, List<String>>();
        Schema.SObjectType objType = Schema.getGlobalDescribe().get(objectName);
        Schema.DescribeSObjectResult describeResult = objType.getDescribe();
        Schema.DescribeFieldResult controllingFieldInfo = describeResult.fields.getMap().get(controllingField).getDescribe();
        Schema.DescribeFieldResult dependentFieldInfo = describeResult.fields.getMap().get(dependentField).getDescribe();
        List<Schema.PicklistEntry> controllingValues = controllingFieldInfo.getPicklistValues();
        List<Schema.PicklistEntry> dependentValues = dependentFieldInfo.getPicklistValues();
        for(Schema.PicklistEntry currControllingValue : controllingValues){
            controllingInfo.put(currControllingValue.getLabel(), new List<String>());
        }
        for(Schema.PicklistEntry currDependentValue : dependentValues){
            String jsonString = JSON.serialize(currDependentValue);
            MyPickListInfo info = (MyPickListInfo) JSON.deserialize(jsonString, MyPickListInfo.class);
            String hexString = EncodingUtil.convertToHex(EncodingUtil.base64Decode(info.validFor)).toUpperCase();
            Integer baseCount = 0;
            for(Integer curr : hexString.getChars())
            {
                Integer val = 0;
                if(curr >= 65){
                    val = curr - 65 + 10;
                }
                else{
                    val = curr - 48;
                }
                if((val & 8) == 8){
                    System.debug('Dependent Field: ' + currDependentValue.getLabel() + ' Partof ControllingField:' + controllingValues[baseCount + 0].getLabel());
                    controllingInfo.get(controllingValues[baseCount + 0].getLabel()).add(currDependentValue.getLabel());
                }
                if((val & 4) == 4){
                    System.debug('Dependent Field: ' + currDependentValue.getLabel() + ' Partof ControllingField:' + controllingValues[baseCount + 1].getLabel());
                    controllingInfo.get(controllingValues[baseCount + 1].getLabel()).add(currDependentValue.getLabel());                    
                }
                if((val & 2) == 2){
                    System.debug('Dependent Field: ' + currDependentValue.getLabel() + ' Partof ControllingField:' + controllingValues[baseCount + 2].getLabel());
                    controllingInfo.get(controllingValues[baseCount + 2].getLabel()).add(currDependentValue.getLabel());                    
                }
                if((val & 1) == 1){
                    System.debug('Dependent Field: ' + currDependentValue.getLabel() + ' Partof ControllingField:' + controllingValues[baseCount + 3].getLabel());
                    controllingInfo.get(controllingValues[baseCount + 3].getLabel()).add(currDependentValue.getLabel());                    
                }
                baseCount += 4;
            }            
        }        
        System.debug('controllingInfo ===> '+ controllingInfo);
        return controllingInfo;
    }
   @AuraEnabled(cacheable=true)
    public static Map<String,Map<String,String>> getFieldCountryDependencies(String objectName, String controllingField, String dependentField) {
    System.debug('objectName ===> '+ objectName);
    System.debug('controllingField ===> '+ controllingField);
    System.debug('dependentField ===> '+ dependentField);
    
    Map<String, Map<String,String>> controllingInfo = new Map<String, Map<String,String>>();
    
    try {
        // Get object and field describe information
        Schema.SObjectType objType = Schema.getGlobalDescribe().get(objectName);
        if(objType == null) {
            System.debug('Object not found: ' + objectName);
            return null;
        }
        
        Schema.DescribeSObjectResult describeResult = objType.getDescribe();
        
        // Check if fields exist
        if(!describeResult.fields.getMap().containsKey(controllingField)) {
            System.debug('Controlling field not found: ' + controllingField);
            return null;
        }
        
        if(!describeResult.fields.getMap().containsKey(dependentField)) {
            System.debug('Dependent field not found: ' + dependentField);
            return null;
        }
        
        Schema.DescribeFieldResult controllingFieldInfo = describeResult.fields.getMap().get(controllingField).getDescribe();
        Schema.DescribeFieldResult dependentFieldInfo = describeResult.fields.getMap().get(dependentField).getDescribe();
        
        // Get ALL picklist values (including inactive ones to match the dependency encoding)
        List<Schema.PicklistEntry> controllingValues = controllingFieldInfo.getPicklistValues();
        List<Schema.PicklistEntry> dependentValues = dependentFieldInfo.getPicklistValues();
        
        System.debug('Total Controlling Values Count: ' + controllingValues.size());
        System.debug('Total Dependent Values Count: ' + dependentValues.size());
        
        // Initialize map for each ACTIVE controlling value
        for(Schema.PicklistEntry currControllingValue : controllingValues) {
            if(currControllingValue.isActive()) {
                String controllingLabel = currControllingValue.getValue();
                // Create a new map instance for each country
                controllingInfo.put(controllingLabel, new Map<String,String>());
                System.debug('Initialized: ' + controllingLabel);
            }
        }
        
        System.debug('Total active controlling values initialized: ' + controllingInfo.size());
        
        // Process each dependent value
        for(Schema.PicklistEntry currDependentValue : dependentValues) {
            if(!currDependentValue.isActive()) {
                continue; // Skip inactive dependent values
            }
            
            String jsonString = JSON.serialize(currDependentValue);
            MyPickListInfo info = (MyPickListInfo) JSON.deserialize(jsonString, MyPickListInfo.class);
            
            // Check if validFor exists (dependency is set up)
            if(String.isBlank(info.validFor)) {
                System.debug('No dependency found for: ' + currDependentValue.getLabel());
                continue;
            }
            
            // Decode the dependency encoding
            String hexString = EncodingUtil.convertToHex(EncodingUtil.base64Decode(info.validFor)).toUpperCase();
            
            Integer baseCount = 0;
            
            // Parse the hex string to determine which controlling values this dependent value belongs to
            for(Integer curr : hexString.getChars()) {
                Integer val = 0;
                
                // Convert hex character to integer value
                if(curr >= 65) { // A-F
                    val = curr - 65 + 10;
                } else { // 0-9
                    val = curr - 48;
                }
                
                // Check each bit (each hex digit represents 4 controlling field values)
                if((val & 8) == 8 && baseCount + 0 < controllingValues.size()) {
                    Schema.PicklistEntry controllingEntry = controllingValues[baseCount + 0];
                    if(controllingEntry.isActive()) {
                        String controllingLabel = controllingEntry.getValue();
                        if(controllingInfo.containsKey(controllingLabel)) {
                            Map<String,String> statesMap = controllingInfo.get(controllingLabel);
                            statesMap.put(currDependentValue.getLabel(), currDependentValue.getValue());
                            System.debug('Added ' + currDependentValue.getLabel() + ' to ' + controllingLabel + ' | Map size now: ' + statesMap.size());
                        }
                    }
                }
                
                if((val & 4) == 4 && baseCount + 1 < controllingValues.size()) {
                    Schema.PicklistEntry controllingEntry = controllingValues[baseCount + 1];
                    if(controllingEntry.isActive()) {
                        String controllingLabel = controllingEntry.getValue();
                        if(controllingInfo.containsKey(controllingLabel)) {
                            Map<String,String> statesMap = controllingInfo.get(controllingLabel);
                            statesMap.put(currDependentValue.getLabel(), currDependentValue.getValue());
                        }
                    }
                }
                
                if((val & 2) == 2 && baseCount + 2 < controllingValues.size()) {
                    Schema.PicklistEntry controllingEntry = controllingValues[baseCount + 2];
                    if(controllingEntry.isActive()) {
                        String controllingLabel = controllingEntry.getValue();
                        if(controllingInfo.containsKey(controllingLabel)) {
                            Map<String,String> statesMap = controllingInfo.get(controllingLabel);
                            statesMap.put(currDependentValue.getLabel(), currDependentValue.getValue());
                        }
                    }
                }
                
                if((val & 1) == 1 && baseCount + 3 < controllingValues.size()) {
                    Schema.PicklistEntry controllingEntry = controllingValues[baseCount + 3];
                    if(controllingEntry.isActive()) {
                        String controllingLabel = controllingEntry.getValue();
                        if(controllingInfo.containsKey(controllingLabel)) {
                            Map<String,String> statesMap = controllingInfo.get(controllingLabel);
                            statesMap.put(currDependentValue.getLabel(), currDependentValue.getValue());
                        }
                    }
                }
                
                baseCount += 4;
            }
        }
        
        // Final debug: Show count of states for each country
        Integer countriesWithStates = 0;
        for(String country : controllingInfo.keySet()) {
            Integer stateCount = controllingInfo.get(country).size();
            if(stateCount > 0) {
                countriesWithStates++;
                System.debug('Country: ' + country + ' has ' + stateCount + ' states: ' + controllingInfo.get(country).keySet());
            }
        }
        System.debug('India=======>'+controllingInfo.get('India'));
        Map<String,String> finalVal = controllingInfo.get('India');
        System.debug('finalVal ===> '+ finalVal);
        return controllingInfo;
        // System.debug('Total countries with states: ' + countriesWithStates);
        // System.debug('Sample - United States states: ' + controllingInfo.get('United States'));
        
    } catch(Exception e) {
        System.debug('Error in getFieldCountryDependencies: ' + e.getMessage());
        System.debug('Stack Trace: ' + e.getStackTraceString());
        return null;
    }
    // System.debug('controllingInfo ===> '+ controllingInfo.values());
    // return controllingInfo;
}


    class MyPickListInfo {
        public String active {get; set;}
        public String defaultValue {get; set;}
        public String label {get; set;}
        public String value {get; set;}
        public String validFor {get; set;}
    }
    @AuraEnabled(cacheable=true)
    public static ProjectInfo getAllProjects(String accId){
        try {
            ProjectInfo wrp = new ProjectInfo();
            if(String.isNotBlank(accId)){
                List<Account> acc = [SELECT Id,Name,Type,RecordTypeId,Project__c,Project__r.Name,RecordType.Name From Account WHERE Id = :accId LIMIT 1];
                wrp.accRec = acc.size() > 0 ? acc[0] : null;
            }
            List<Project__c> projectList = [SELECT Id,Name From Project__c ORDER BY Name];
            wrp.projectList = projectList.isEmpty() ? new List<Project__c>() : projectList;
            System.debug('projectelist------>'+projectList);
            return wrp;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
    public class ProjectInfo{
        @AuraEnabled public List<Project__c> projectList {get; set;}
        @AuraEnabled public Account accRec {get; set;}
    }
}