public without sharing class convertJourneyController {

    @AuraEnabled(cacheable=true)
    public static List<Project__c> getAllProjects(String searchedProject) {
        try {
            List<Project__c> projectList;
            System.debug('searchedProject ===> ' + searchedProject);
            if(String.isNotBlank(searchedProject)){
                searchedProject = '%' + searchedProject + '%';
                projectList = [SELECT Id, Name, Project_Category__c, Project_Sub_Category__c, Project_Types__c, Project_Construction_Start_Date__c, Project_Construction_End_Date__c, Project_Cost__c,Project_Location__City__s,Project_Location__PostalCode__s,Project_Location__StateCode__s,Project_Location__CountryCode__s,Project_Location__Street__s FROM Project__c WHERE Name LIKE :searchedProject];
            }else{
                projectList = [SELECT Id, Name, Project_Category__c, Project_Sub_Category__c, Project_Types__c, Project_Construction_Start_Date__c, Project_Construction_End_Date__c, Project_Cost__c,Project_Location__City__s,Project_Location__PostalCode__s,Project_Location__StateCode__s,Project_Location__CountryCode__s,Project_Location__Street__s FROM Project__c];
            }
            return projectList.isEmpty() ? new List<Project__c>() : projectList;
        } catch (Exception e) {
            System.debug('Error ===> ' + e.getLineNumber() + '--->' + e.getMessage());
        }
        return null;
    }

    @AuraEnabled(cacheable=false)
    public static Account checkForAccApproval(Id accId){
        try {
            if(String.isNotBlank(accId)){
                List<Account> accList = [SELECT Id, Name,GST_Number__c,RecordType.Name, Finance_Approval_Status__c, BillingAddress, ShippingAddress, (SELECT Id, Shipping_Address__c FROM Addresses__r) FROM Account WHERE Id = :accId];
                return accList.isEmpty() ? null : accList[0];
            }
            return null;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled
    public static Id createNewAccount(Account accRec, String leadId){
        System.debug('accRec ===> ' + accRec);
        System.debug('leadId ===> ' + leadId);
        try {
            if(accRec != null && String.isNotBlank(leadId) && String.isNotBlank(accRec.Name)){
                insert accRec;
                List<Lead> leadList = [SELECT Id,FirstName,LastName,Email,Phone from Lead WHERE Id = :leadId LIMIT 1];
                System.debug('leadList ===> ' + leadList);
                if (!leadList.isEmpty()) {
                    Contact con = new Contact();
                    con.FirstName = leadList[0].FirstName;
                    con.LastName = String.isNotBlank(leadList[0].LastName) ? leadList[0].LastName : accRec.Name;
                    con.Email = leadList[0].Email;
                    con.Phone = leadList[0].Phone;
                    con.AccountId = accRec.Id;
                    insert con;
                    System.debug('New Contact ID: ' + con.Id);
                }
                return accRec.Id;
            }
            return null;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
    
    @AuraEnabled(cacheable=false)
    public static List<Project__c> getProjectDetails(String accId) {
        System.debug('accId ===> ' + accId);
        List<Project__c> projectList = new List<Project__c>();
        try {
            if (String.isNotBlank(accId)) {
                projectList = [SELECT Id, Name, Project_Category__c, Project_Sub_Category__c, Project_Types__c, Project_Construction_Start_Date__c, Project_Construction_End_Date__c, Project_Cost__c FROM Project__c WHERE Account__c = :accId];
            } 
        } catch (Exception e) {
            System.debug('Exception caught: ' + e.getMessage());
            System.debug('Exception caught at line: ' + e.getLineNumber());
        }
        return projectList;
    }
    
    @AuraEnabled
    public static accOppWrapper createAccountRecord(Account accRec, Opportunity oppRec, Project__c projectRec, String leadId, String selectedAccountId, String selectedProjectId, Boolean createOpp, String visitId) {
        System.debug('Account Record: ' + accRec);
        System.debug('projectRec: ' + projectRec);
        System.debug('selectedAccountId Record: ' + selectedAccountId + '  selectedProjectId Record: ' + selectedProjectId);
        System.debug('leadId Record: ' + leadId + ' ---> visitId + ' + visitId);
        try {
            String accId = '';
            String projectId = '';
            String oppId = '';
            List<User> ownerUser;
            Boolean isDealerUser = false;
            if(leadId != null){
                List<Lead> leadList = [SELECT Id, IsConverted, Project__c, OwnerId, Owner.Profile.Name, Specification_Opportunity__c, Specification_Opportunity__r.Pricebook2Id, Specification_Opportunity__r.Product_Expiration_Date__c, Specification_Opportunity__r.Product_Type__c, Proposed_division_code__c,Campaign__c FROM Lead WHERE Id = :leadId LIMIT 1];
                List<OpportunityLineItem> olis = new List<OpportunityLineItem>();
                if(!leadList.isEmpty()){
                    if(leadList[0].Specification_Opportunity__c != null) {
                        olis = [SELECT ID, Product2Id, UnitPrice, ServiceDate, OpportunityId, Quantity, Product_Group__c, PricebookEntryId FROM OpportunityLineItem WHERE OpportunityId = :leadList[0].Specification_Opportunity__c];
                    }

                    ownerUser = [SELECT Id, ContactId, Contact.AccountId FROM User WHERE Id = :leadList[0].OwnerId LIMIT 1];
                    System.debug('ownerUser ===> ' + ownerUser);
                }
                isDealerUser = leadList[0].Owner.Profile.Name.contains('Partner Community');
                System.debug('isDealerUser ===> ' + isDealerUser);
                if (!leadList.isEmpty() && !leadList[0].IsConverted) {
                    System.debug('main condition');
                    Database.LeadConvert lc = new Database.LeadConvert();
                    lc.setLeadId(leadList[0].Id);
                    lc.setDoNotCreateOpportunity(true);
                    lc.setConvertedStatus('Convert');
                    
                    if (String.isNotBlank(selectedAccountId)){
                        if(String.isBlank(selectedProjectId) && projectRec != null && String.isNotBlank(projectRec.Name)){
                            // projectRec.Account__c = selectedAccountId;
                            accId = selectedAccountId;
                            projectRec.OwnerId = leadList[0].OwnerId;
                            insert projectRec;
                            projectId = projectRec.Id;
                            System.debug('projectRec ===> ' + projectRec + ' projectId ===> ' + projectId);
                        }
                        lc.setAccountId(selectedAccountId);
                    }else if(accRec != null && String.isNotBlank(accRec.Name)){
                        accRec.OwnerId = leadList[0].OwnerId;
                        accRec.Visit__c = String.isNotBlank(visitId) ? visitId : null;
                        accRec.Project__c = leadList[0].Project__c != null ? leadList[0].Project__c : null;
                        insert accRec;
                        accId = accRec.Id;
                        System.debug('accId ===> ' + accId);
                        lc.setAccountId(accRec.Id);
                        if(String.isBlank(selectedProjectId) && projectRec != null && String.isNotBlank(projectRec.Name)){
                            // projectRec.Account__c = accId;
                            projectRec.OwnerId = leadList[0].OwnerId;
                            insert projectRec;
                            projectId = projectRec.Id;
                            System.debug('projectRec ===> ' + projectRec + ' projectId ===> ' + projectId);
                        }
                    }
                    system.debug('accId ===> ' + accId);
                    Database.LeadConvertResult lcr = Database.convertLead(lc);
                    if (lcr.isSuccess()) {
                        if(createOpp == true){
                            if(leadList[0].Specification_Opportunity__c != null) {
                                oppRec.Opportunity__c = leadList[0].Specification_Opportunity__c;
                                oppRec.Product_Type__c = leadList[0].Specification_Opportunity__r.Product_Type__c;
                                oppRec.Product_Expiration_Date__c = leadList[0].Specification_Opportunity__r.Product_Expiration_Date__c;
                                Decimal initialQuatity = 0;
                                Decimal initialAmount = 0;
                                if (!olis.isEmpty()) {
                                    for (OpportunityLineItem oli : olis) {
                                        initialQuatity += oli.Quantity;
                                        initialAmount += oli.Quantity * oli.UnitPrice;
                                    }
                                    oppRec.Initial_Quantity__c = initialQuatity;
                                    oppRec.Initial_Amount__c = initialAmount;
                                }
                                // oppRec.Pricebook2Id = leadList[0].Specification_Opportunity__r.Pricebook2Id;
                            }
                            oppRec.Division_Code__c = leadList[0].Proposed_division_code__c;
                            oppRec.StageName = 'Discovery';
                            oppRec.Project__c = String.isBlank(projectId) ? selectedProjectId : projectId ;
                            oppRec.AccountId = lcr.getAccountId();
                            oppRec.CloseDate = Date.today().addMonths(6);
                            oppRec.OwnerId = leadList[0].OwnerId;
                            oppRec.Visit__c = String.isNotBlank(visitId) ? visitId : null;
                            oppRec.CampaignId = leadList[0].Campaign__c !=null ? leadList[0].Campaign__c : null;
                            insert oppRec;
                            oppId = oppRec.Id;
                            if (!olis.isEmpty()) {
                                List<OpportunityLineItem> newOlis = new List<OpportunityLineItem>();

                                for (OpportunityLineItem oldOli : olis) {
                                    OpportunityLineItem newOli = new OpportunityLineItem();
                                    newOli.OpportunityId = oppId; // allowed on NEW record
                                    newOli.PricebookEntryId = oldOli.PricebookEntryId;
                                    newOli.Quantity = oldOli.Quantity;
                                    newOli.UnitPrice = oldOli.UnitPrice;
                                    newOli.Product2Id = oldOli.Product2Id;
                                    newOli.ServiceDate = oldOli.ServiceDate;
                                    newOli.Product_Group__c = oldOli.Product_Group__c;
                                    newOlis.add(newOli);
                                }

                                insert newOlis;
                            }
                            
                            System.debug('New Account ID: ' + lcr.getAccountId());
                            System.debug('New Opportunity ID: ' + oppRec.Id);
                            System.debug('New Contact ID: ' + lcr.getContactId());
                            // leadList[0].Contact__c = lcr.getContactId();
                            leadList[0].Status = 'Convert';
                            update leadList[0];
                            accId = lcr.getAccountId();
                        }else{
                            // leadList[0].Contact__c = lcr.getContactId();
                            // update leadList[0];
                        }
                    } else {
                        System.debug('Conversion failed: ' + lcr.getErrors()[0].getMessage());
                    }
                }else{
                    System.debug('else condition - selectedProjectId ---> ' + selectedProjectId + ' selectedAccountId ---> ' + selectedAccountId);
                    oppRec.StageName = 'New';
                    if(String.isBlank(selectedAccountId) && accRec != null && String.isNotBlank(accRec.Name)){
                        accRec.OwnerId = leadList[0].OwnerId;
                        insert accRec;
                        accId = accRec.Id;
                        System.debug('accId ===> ' + accId);
                    }
                    oppRec.AccountId = selectedAccountId != null ? selectedAccountId : accId;
                    accId = selectedAccountId != null ? selectedAccountId : oppRec.AccountId;
                    if(String.isBlank(selectedProjectId) && projectRec != null && String.isNotBlank(projectRec.Name)){
                        // projectRec.Account__c = accId;
                        projectRec.OwnerId = leadList[0].OwnerId;
                        insert projectRec;
                        projectId = projectRec.Id;
                        System.debug('projectRec ===> ' + projectRec + ' projectId ===> ' + projectId);
                    }
                    oppRec.Project__c = String.isNotBlank(selectedProjectId) ? selectedProjectId : projectId;
                    oppRec.OwnerId = leadList[0].OwnerId;
                    oppRec.Visit__c = String.isNotBlank(visitId) ? visitId : null;
                    oppRec.CampaignId = leadList[0].Campaign__c !=null ? leadList[0].Campaign__c : null;
                    insert oppRec;
                    oppId = oppRec.Id;
                    System.debug('oppId ===> ' + oppId);
                    leadList[0].Status = 'Convert';
                    update leadList[0];
                }
                System.debug('accId ===> ' + accId);
                if (String.isBlank(selectedAccountId) && accId != null && leadList[0].Specification_Opportunity__c != null) {

                    Account accToUpdate = new Account(
                        Id                = accId,
                        BillingStreet     = null,
                        BillingCity       = null,
                        BillingState      = null,
                        BillingPostalCode = null,
                        BillingCountry    = null
                    );
                    update accToUpdate;
                }

                if(accId != null && isDealerUser == true && !ownerUser.isEmpty() && ownerUser[0].Contact.AccountId != null){
                    Account acc = new Account(Id = accId, Dealer__c = ownerUser[0].Contact.AccountId);
                    update acc;
                    System.debug('dealer acc ===> ' + acc);
                }
                if(String.isNotBlank(visitId)){
                    Visit__c visit = new Visit__c(Id = visitId, Account__c = accId);
                    update visit;
                }
                List<Opportunity> oppList = [SELECT Id, Name, StageName, CloseDate, Amount,Type,LeadSource FROM Opportunity WHERE AccountId =: accId];
                System.debug('oppList ===> ' + oppList);
                System.debug('oppList size ===> ' + oppList.size());
                accOppWrapper wrp = new accOppWrapper();
                wrp.oppList = oppList.isEmpty() ? new List<Opportunity>() : oppList;
                wrp.selectedAccId = accId;
                wrp.oppId = oppId;
                return wrp;
            }
            return null;
        } catch (Exception e) {
            System.debug('Exception caught: ' + e.getMessage());
            System.debug('Exception caught: ' + e.getLineNumber());
            return null;
        }
    }

    public class accOppWrapper{
        @AuraEnabled public List<Opportunity> oppList {get; set;}
        @AuraEnabled public String selectedAccId {get; set;}
        @AuraEnabled public String oppId {get; set;}
    }
    
    @AuraEnabled(cacheable=false)
    public static leadOppWrapper getleadDetails(String leadId) {
        try {
            leadOppWrapper wrp = new leadOppWrapper();
            Map<String, String> stateCodeMap = new Map<String, String>();
            Map<String, String> countryCodeMap = new Map<String, String>();
            List<Lead> leadList = [SELECT Id, Name,Customer_type__c,Domain_Name__c,RecordType.Name, StateCode, Proposed_division_code__c,Business_Unit__c,Owner.Name, LastName,FirstName,Company,Email,Phone, Nature_of_Business__c, Principal_Suppliers__c,Project__c FROM Lead WHERE Id = :leadId LIMIT 1 ];
            wrp.leadList = leadList.isEmpty() ? new List<Lead>() : leadList;
            List<RecordType> accRecTypeList = [SELECT Id, Name FROM RecordType WHERE SObjectType = 'Account' AND IsActive = true];
            wrp.accRecTypeList = accRecTypeList.isEmpty() ? new List<RecordType>() : accRecTypeList;
            if(!leadList.isEmpty()) {
                List<Opportunity> oppList = [SELECT Id, Name, StageName, CloseDate, Amount,Type,LeadSource FROM Opportunity WHERE Account.Name Like: leadList[0].Company];
                wrp.oppList = oppList.isEmpty() ? new List<Opportunity>() : oppList;
            }
            if(leadList[0].Company != null || leadList[0].Domain_Name__c != null) {
                String companyName = '%' + leadList[0].Company + '%';
                String domainName = '%' + leadList[0].Domain_Name__c + '%';
                System.debug('companyName ===> ' + companyName);
                List<Account> accList = [SELECT Id, Name,Type,Division_Code__c, Phone,RecordType.Name,RecordTypeId FROM Account WHERE (Name LIKE: companyName OR Name LIKE: domainName) AND Finance_Approval_Status__c != 'Rejected'];
                System.debug('accList ===> ' + accList);
                wrp.accList = accList.isEmpty() ? new List<Account>() : accList;
            }
            Schema.DescribeFieldResult F1 = Opportunity.Shipping_Address__CountryCode__s.getDescribe();
            List<Schema.PicklistEntry> P1 = F1.getPicklistValues();
            System.debug('P1 ---> ' + P1);
            for(Schema.PicklistEntry p: P1) {
                if(!countryCodeMap.containskey(p.getLabel())){
                    countryCodeMap.put(p.getLabel(), p.getValue());
                }
            }
            System.debug('countryCodeMap ---> ' + countryCodeMap);
            Schema.DescribeFieldResult F2 = Opportunity.Shipping_Address__StateCode__s.getDescribe();
            List<Schema.PicklistEntry> P2 = F2.getPicklistValues();
            System.debug('P2 ---> ' + P2);
            for(Schema.PicklistEntry p: P2) {
                if(!stateCodeMap.containsKey(p.getLabel())) {
                    stateCodeMap.put(p.getLabel(), p.getValue());
                }
            }
            System.debug('stateCodeMap ---> ' + stateCodeMap);
            wrp.stateMap = stateCodeMap;
            wrp.countryMap = countryCodeMap;
            return wrp;
        } catch (Exception e) {
            throw new AuraHandledException('Error occurred while fetching lead details' + e.getMessage());
        }
    }
    
    public class leadOppWrapper{
        @AuraEnabled public List<Lead> leadList {get; set;}
        @AuraEnabled public List<Opportunity> oppList {get; set;}
        @AuraEnabled public List<Account> accList {get; set;}
        @AuraEnabled public List<RecordType> accRecTypeList {get;set;}
        @AuraEnabled public Map<String, String> stateMap {get; set;}
        @AuraEnabled public Map<String, String> countryMap {get; set;}
    }
    
    @AuraEnabled(cacheable= true)
    public static Map<String, List<String>> getAllPickListVal(Map<String, String> ObjectByField){
        Map<String, List<String>> picklistValByField = new Map<String, List<String>>();
        for(String fields : ObjectByField.keySet()){
            picklistValByField.put(fields, getPicklistValues(ObjectByField.get(fields), fields));
        }
        return picklistValByField;
    }
    
    @AuraEnabled(cacheable= true)
    public static List<String> getPicklistValues(String objName, String fieldName){
        List<String> options = new List<String>();
        Map<String, String> mapPickListValues = new Map<String, String>();
        Schema.SObjectType objSobjectType = Schema.getGlobalDescribe().get(objName);
        Schema.DescribeSObjectResult objDescribeSobject = objSobjectType.getDescribe();
        Map<String, Schema.SObjectField> mapFields = objDescribeSobject.fields.getMap();
        List<Schema.PicklistEntry> lstPickListValues = mapFields.get(fieldName).getDescribe().getPickListValues();
        for (Schema.PicklistEntry objPickList : lstPickListValues) {
            options.add(objPickList.getValue());
        }
        return options;
    }

    @AuraEnabled(cacheable= true)
    public static Map<String, List<String>> getFieldDependencies(String objectName, String controllingField, String dependentField){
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
            System.debug('hexString====>'+hexString);
            Integer baseCount = 0;
            for(Integer curr : hexString.getChars()){
                Integer val = 0;
                if(curr >= 65){
                    val = curr - 65 + 10;
                }else{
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
        return controllingInfo;
    }
    class MyPickListInfo {
        public String active {get; set;}
        public String defaultValue {get; set;}
        public String label {get; set;}
        public String value {get; set;}
        public String validFor {get; set;}
    }

}