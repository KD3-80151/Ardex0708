public without sharing class QuestionnaireMasterAndResp {
    
    public class QMWrap {
        @AuraEnabled public String masterId { get; set; }
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String question { get; set; }
        @AuraEnabled public String answer { get; set; }
        @AuraEnabled public String fieldType { get; set; }
        @AuraEnabled public String picklistValues { get; set; }
        @AuraEnabled public String lookupObject { get; set; }
        @AuraEnabled public Boolean required { get; set; }
        @AuraEnabled public String responseId { get; set; }
    }

    public class shipAddress {
        @AuraEnabled public String Id { get; set; }
        @AuraEnabled public Address address { get; set; }
    }

    public class DataWrapper {
        @AuraEnabled public List<QMWrap> questionResponse { get; set; }
        @AuraEnabled public List<PricebookEntry> priceBookEntries { get; set; }
        @AuraEnabled public List<shipAddress> shipAddresses { get; set; }
        @AuraEnabled public List<Product2> pdts { get; set; }
        @AuraEnabled public Map<String, String> stateMap {get; set;}
        @AuraEnabled public Map<String, String> countryMap {get; set;}
        @AuraEnabled public Opportunity opp { get; set;}
        @AuraEnabled public List<Contact> contacts{get; set;}
        @AuraEnabled public List<Associated_Account__c > associateAccountAddress { get; set; }
        @AuraEnabled public  List<String> filteredProjectFields { get; set; }
        @AuraEnabled public Boolean isLoggedUserisOppOwner { get; set; }

    }

    @AuraEnabled
    public static DataWrapper getQuestionnaireAndOppData(String opportunityId) {
        System.debug('opportunityId ====> '+opportunityId);
        DataWrapper wrapper = new DataWrapper();
        Map<String,List<String>> allProjectFields = new Map<String, List<String>>();
        wrapper.shipAddresses = new List<shipAddress>();
        List<String> filteredProjectFields = new List<String>();
        wrapper.opp = new Opportunity();

        if(String.isBlank(opportunityId)) {
            System.debug('Opportunity id is blank');
            return wrapper;
        }
        try{
            List<Opportunity> oppList = [SELECT Id, Name,Hide_Buttons__c,OwnerId, AccountId,Account.ShippingAddress,Shipping_Address__c ,Billing_Address__c, Billing_Address__City__s, Shipping_Address__City__s, Billing_Address__CountryCode__s, Shipping_Address__CountryCode__s, Billing_Address__StateCode__s, Shipping_Address__StateCode__s,Project__c,Project__r.Project_Location__Street__s,Project__r.Project_Location__StateCode__s,Project__r.Project_Location__City__s,Project__r.Project_Location__CountryCode__s,Project__r.Project_Location__PostalCode__s,Account.Proposed_division_code__c,Account.Business_Unit__c,Project__r.Project_Stage__c,Project__r.Project_Purpose__c,  
                                            Billing_Address__PostalCode__s, Shipping_Address__PostalCode__s, Billing_Address__Street__s, Shipping_Address__Street__s, Division_Code__c, CurrencyIsoCode FROM Opportunity WHERE Id =: opportunityId];
                                            System.debug('oppList==>'+oppList);
            List<Product2> pdts = [SELECT Id, Name, QuantityUnitOfMeasure,ProductCode FROM Product2 ORDER BY Name DESC];
            List<PricebookEntry> priceBookEntries = new List<PricebookEntry>();
            if(oppList[0].Project__c != null){
                 allProjectFields = getFieldDependencies('Project__c','Project_Purpose__c','Project_Stage__c');
                 String projectPurpose = oppList[0].Project__r.Project_Purpose__c;

                 if (allProjectFields.containsKey(projectPurpose)) {
                    filteredProjectFields = allProjectFields.get(projectPurpose);
                }

                 wrapper.filteredProjectFields  = filteredProjectFields;
            }
            
            wrapper.opp = oppList[0];
            
            wrapper.associateAccountAddress = [select Id,Associated_Account__c,Account__c,Account__r.ShippingStreet,Account__r.ShippingState,Account__r.ShippingCountry,Account__r.ShippingPostalCode,Account__r.ShippingCity,Opportunity__c from Associated_Account__c where Opportunity__c =:opportunityId];
            wrapper.contacts=[SELECT Id,Name,Phone FROM Contact WHERE AccountId =:oppList[0].AccountId];
            if(!oppList.isEmpty() && oppList[0].Division_Code__c !=null && oppList[0].Division_Code__c !='' && oppList[0].CurrencyIsoCode !=null && oppList[0].CurrencyIsoCode !=''){
                priceBookEntries = [ SELECT Id, Product2Id,Product2.ProductCode, Pricebook2.Name, UnitPrice FROM PricebookEntry WHERE Pricebook2.Name =: oppList[0].Division_Code__c AND CurrencyIsoCode =: oppList[0].CurrencyIsoCode AND IsActive = true];
            }
            Map<String, String> stateCodeMap = new Map<String, String>();
            Map<String, String> countryCodeMap = new Map<String, String>();
            Schema.DescribeFieldResult F1 = Sample_Demo__c.Ship_To__CountryCode__s.getDescribe();
            List<Schema.PicklistEntry> P1 = F1.getPicklistValues();
            System.debug('P1 ---> ' + P1);
            for(Schema.PicklistEntry p: P1) {
                // System.debug('p ---> ' + p);
                // System.debug('p.getLabel() ---> ' + p.getLabel());
                // System.debug('p.getValue() ---> ' + p.getValue());
                if(!countryCodeMap.containskey(p.getLabel())){
                    countryCodeMap.put(p.getLabel(), p.getValue());
                }
            }
            System.debug('countryCodeMap ---> ' + countryCodeMap);

            Schema.DescribeFieldResult F2 = Sample_Demo__c.Ship_To__StateCode__s.getDescribe();
            List<Schema.PicklistEntry> P2 = F2.getPicklistValues();
            System.debug('P2 ---> ' + P2);
            for(Schema.PicklistEntry p: P2) {
                if(!stateCodeMap.containsKey(p.getLabel())) {
                    stateCodeMap.put(p.getLabel(), p.getValue());
                }
            }
            System.debug('stateCodeMap ---> ' + stateCodeMap);
            if(!oppList.isEmpty()){
                 if(oppList[0].Shipping_Address__c !=null){
                    shipAddress sipAdd = new shipAddress();
                    String rId=oppList[0].Id;
                    sipAdd.Id = rId+''+1;
                    sipAdd.address = oppList[0].Shipping_Address__c;
                    wrapper.shipAddresses.add(sipAdd);
                }
                 if(oppList[0].Billing_Address__c !=null){
                    shipAddress sipAdd = new shipAddress();
                    sipAdd.Id = oppList[0].Id;
                    sipAdd.address = oppList[0].Billing_Address__c;
                    wrapper.shipAddresses.add(sipAdd);
                }
                // if(oppList[0].Account.ShippingAddress !=null){
                //     shipAddress sipAdd = new shipAddress();
                //     sipAdd.Id = oppList[0].AccountId;
                //     sipAdd.address = oppList[0].Account.ShippingAddress;
                //     wrapper.shipAddresses.add(sipAdd);
                // }
                // List<Address__c> addList = [SELECT Id, Name, Account__c, Shipping_Address__c, CreatedDate FROM Address__c WHERE Account__c =: oppList[0].AccountId ORDER BY CreatedDate];
                // System.debug('addList ---> ' + addList);
                // for (Address__c add : addList) {
                //     if (add?.Shipping_Address__c != null) {
                //         shipAddress sipAdd = new shipAddress();
                //         sipAdd.Id = add.Id;
                //         sipAdd.address = add.Shipping_Address__c;
                //         wrapper.shipAddresses.add(sipAdd);
                //         System.debug('Shipping Address ===> ' + add.Shipping_Address__c);
                //     }
                // }
            }
            List<Questionnaire_Master__c> masters = [SELECT Id, Name, Question__c, Field_Type__c, Lookup_Object__c, Picklist_Values__c, Required__c FROM Questionnaire_Master__c WHERE Active__c = true ORDER BY CreatedDate ASC];
            System.debug('active qM ===> ' + masters);

            Map<String, Questionnaire_Response__c> existingResponses = new Map<String, Questionnaire_Response__c>();
            for (Questionnaire_Response__c resp : [
                SELECT Id, Questionnaire_Master__c, Answer__c FROM Questionnaire_Response__c WHERE Opportunity__c = :opportunityId
            ]) {
                existingResponses.put(resp.Questionnaire_Master__c, resp);
            }

            System.debug('existingResponses ===> ' + existingResponses);

            List<QMWrap> finalList = new List<QMWrap>();
            for (Questionnaire_Master__c qm : masters) {
                QMWrap wrap = new QMWrap();
                wrap.masterId = qm.Id;
                wrap.name = qm.Name;
                wrap.question = qm.Question__c != null ? qm.Question__c : '';
                wrap.fieldType = qm.Field_Type__c != null ? qm.Field_Type__c : '';
                wrap.picklistValues = qm.Picklist_Values__c != null ? qm.Picklist_Values__c : '';
                wrap.lookupObject = qm.Lookup_Object__c != null ? qm.Lookup_Object__c : '';
                wrap.required = qm.Required__c != null ? qm.Required__c : false;
                if (existingResponses.containsKey(qm.Id)) {
                    Questionnaire_Response__c resp = existingResponses.get(qm.Id);
                    wrap.answer = resp.Answer__c;
                    //wrap.hasResponse = true;
                    wrap.responseId = resp.Id;
                } else {
                    wrap.answer = '';
                    //wrap.hasResponse = false;
                    wrap.responseId = null;
                }
                finalList.add(wrap);
            }
            System.debug('finalList ===> ' + finalList + 'size::>>'+finalList.size());
            wrapper.isLoggedUserisOppOwner=false;
            if(oppList.size()>0){
                wrapper.isLoggedUserisOppOwner=oppList[0].OwnerId==UserInfo.getUserId() && oppList[0].Hide_Buttons__c==false;
            }
            wrapper.stateMap = stateCodeMap;
            wrapper.countryMap = countryCodeMap;
            wrapper.pdts = pdts;
            wrapper.questionResponse = finalList;
            wrapper.priceBookEntries = priceBookEntries;
            return wrapper;
        } catch(Exception e) {
            System.debug('Error ---> '+e.getMessage() +' at Line Number ---> '+e.getLineNumber());
            return wrapper;
        }
    }

    //  @AuraEnabled
    // public static DataWrapper getSpecQuestionnaireAndOppData(String opportunityId) {
    //     System.debug('opportunityId ====> '+opportunityId);
    //     DataWrapper wrapper = new DataWrapper();
    //     Map<String,List<String>> allProjectFields = new Map<String, List<String>>();
    //     wrapper.shipAddresses = new List<shipAddress>();
    //     List<String> filteredProjectFields = new List<String>();
    //     wrapper.opp = new Opportunity();

    //     if(String.isBlank(opportunityId)) {
    //         System.debug('Opportunity id is blank');
    //         return wrapper;
    //     }
    //     Id specOppId = [SELECT Opportunity__c FROM Opportunity WHERE Id = :opportunityId LIMIT 1].Opportunity__c;
        
    //     system.debug('specOppId :::>>>' + specOppId);
    //     if (specOppId == null) {
    //         return null;
    //     }

    //     try{
    //         List<Opportunity> oppList = [SELECT Id, Name,Hide_Buttons__c,OwnerId, AccountId,Account.ShippingAddress,Shipping_Address__c ,Billing_Address__c, Billing_Address__City__s, Shipping_Address__City__s, Billing_Address__CountryCode__s, Shipping_Address__CountryCode__s, Billing_Address__StateCode__s, Shipping_Address__StateCode__s,Project__c,Project__r.Project_Location__Street__s,Project__r.Project_Location__StateCode__s,Project__r.Project_Location__City__s,Project__r.Project_Location__CountryCode__s,Project__r.Project_Location__PostalCode__s,Account.Proposed_division_code__c,Account.Business_Unit__c,Project__r.Project_Stage__c,Project__r.Project_Purpose__c,  
    //                                         Billing_Address__PostalCode__s, Shipping_Address__PostalCode__s, Billing_Address__Street__s, Shipping_Address__Street__s, Division_Code__c, CurrencyIsoCode FROM Opportunity WHERE Id =: specOppId];
    //                                         System.debug('oppList==>'+oppList);
    //         List<Product2> pdts = [SELECT Id, Name, QuantityUnitOfMeasure,ProductCode FROM Product2 ORDER BY Name DESC];
    //         List<PricebookEntry> priceBookEntries = new List<PricebookEntry>();
    //         if(oppList[0].Project__c != null){
    //              allProjectFields = getFieldDependencies('Project__c','Project_Purpose__c','Project_Stage__c');
    //              String projectPurpose = oppList[0].Project__r.Project_Purpose__c;

    //              if (allProjectFields.containsKey(projectPurpose)) {
    //                 filteredProjectFields = allProjectFields.get(projectPurpose);
    //             }

    //              wrapper.filteredProjectFields  = filteredProjectFields;
    //         }
            
    //         wrapper.opp = oppList[0];
            
    //         wrapper.associateAccountAddress = [select Id,Associated_Account__c,Account__c,Account__r.ShippingStreet,Account__r.ShippingState,Account__r.ShippingCountry,Account__r.ShippingPostalCode,Account__r.ShippingCity,Opportunity__c from Associated_Account__c where Opportunity__c =:opportunityId];
    //         wrapper.contacts=[SELECT Id,Name,Phone FROM Contact WHERE AccountId =:oppList[0].AccountId];
    //         if(!oppList.isEmpty() && oppList[0].Division_Code__c !=null && oppList[0].Division_Code__c !='' && oppList[0].CurrencyIsoCode !=null && oppList[0].CurrencyIsoCode !=''){
    //             priceBookEntries = [ SELECT Id, Product2Id,Product2.ProductCode, Pricebook2.Name, UnitPrice FROM PricebookEntry WHERE Pricebook2.Name =: oppList[0].Division_Code__c AND CurrencyIsoCode =: oppList[0].CurrencyIsoCode AND IsActive = true];
    //         }
    //         Map<String, String> stateCodeMap = new Map<String, String>();
    //         Map<String, String> countryCodeMap = new Map<String, String>();
    //         Schema.DescribeFieldResult F1 = Sample_Demo__c.Ship_To__CountryCode__s.getDescribe();
    //         List<Schema.PicklistEntry> P1 = F1.getPicklistValues();
    //         System.debug('P1 ---> ' + P1);
    //         for(Schema.PicklistEntry p: P1) {
    //             // System.debug('p ---> ' + p);
    //             // System.debug('p.getLabel() ---> ' + p.getLabel());
    //             // System.debug('p.getValue() ---> ' + p.getValue());
    //             if(!countryCodeMap.containskey(p.getLabel())){
    //                 countryCodeMap.put(p.getLabel(), p.getValue());
    //             }
    //         }
    //         System.debug('countryCodeMap ---> ' + countryCodeMap);

    //         Schema.DescribeFieldResult F2 = Sample_Demo__c.Ship_To__StateCode__s.getDescribe();
    //         List<Schema.PicklistEntry> P2 = F2.getPicklistValues();
    //         System.debug('P2 ---> ' + P2);
    //         for(Schema.PicklistEntry p: P2) {
    //             if(!stateCodeMap.containsKey(p.getLabel())) {
    //                 stateCodeMap.put(p.getLabel(), p.getValue());
    //             }
    //         }
    //         System.debug('stateCodeMap ---> ' + stateCodeMap);
    //         if(!oppList.isEmpty()){
    //              if(oppList[0].Shipping_Address__c !=null){
    //                 shipAddress sipAdd = new shipAddress();
    //                 String rId=oppList[0].Id;
    //                 sipAdd.Id = rId+''+1;
    //                 sipAdd.address = oppList[0].Shipping_Address__c;
    //                 wrapper.shipAddresses.add(sipAdd);
    //             }
    //              if(oppList[0].Billing_Address__c !=null){
    //                 shipAddress sipAdd = new shipAddress();
    //                 sipAdd.Id = oppList[0].Id;
    //                 sipAdd.address = oppList[0].Billing_Address__c;
    //                 wrapper.shipAddresses.add(sipAdd);
    //             }
    //             // if(oppList[0].Account.ShippingAddress !=null){
    //             //     shipAddress sipAdd = new shipAddress();
    //             //     sipAdd.Id = oppList[0].AccountId;
    //             //     sipAdd.address = oppList[0].Account.ShippingAddress;
    //             //     wrapper.shipAddresses.add(sipAdd);
    //             // }
    //             // List<Address__c> addList = [SELECT Id, Name, Account__c, Shipping_Address__c, CreatedDate FROM Address__c WHERE Account__c =: oppList[0].AccountId ORDER BY CreatedDate];
    //             // System.debug('addList ---> ' + addList);
    //             // for (Address__c add : addList) {
    //             //     if (add?.Shipping_Address__c != null) {
    //             //         shipAddress sipAdd = new shipAddress();
    //             //         sipAdd.Id = add.Id;
    //             //         sipAdd.address = add.Shipping_Address__c;
    //             //         wrapper.shipAddresses.add(sipAdd);
    //             //         System.debug('Shipping Address ===> ' + add.Shipping_Address__c);
    //             //     }
    //             // }
    //         }
    //         List<Questionnaire_Master__c> masters = [SELECT Id, Name, Question__c, Field_Type__c, Lookup_Object__c, Picklist_Values__c, Required__c FROM Questionnaire_Master__c WHERE Active__c = true ORDER BY CreatedDate ASC];
    //         System.debug('active qM ===> ' + masters);

    //         Map<String, Questionnaire_Response__c> existingResponses = new Map<String, Questionnaire_Response__c>();
    //         for (Questionnaire_Response__c resp : [
    //             SELECT Id, Questionnaire_Master__c, Answer__c FROM Questionnaire_Response__c WHERE Opportunity__c = :specOppId
    //         ]) {
    //             existingResponses.put(resp.Questionnaire_Master__c, resp);
    //         }

    //         System.debug('existingResponses ===> ' + existingResponses);

    //         List<QMWrap> finalList = new List<QMWrap>();
    //         for (Questionnaire_Master__c qm : masters) {
    //             QMWrap wrap = new QMWrap();
    //             wrap.masterId = qm.Id;
    //             wrap.name = qm.Name;
    //             wrap.question = qm.Question__c != null ? qm.Question__c : '';
    //             wrap.fieldType = qm.Field_Type__c != null ? qm.Field_Type__c : '';
    //             wrap.picklistValues = qm.Picklist_Values__c != null ? qm.Picklist_Values__c : '';
    //             wrap.lookupObject = qm.Lookup_Object__c != null ? qm.Lookup_Object__c : '';
    //             wrap.required = qm.Required__c != null ? qm.Required__c : false;
    //             if (existingResponses.containsKey(qm.Id)) {
    //                 Questionnaire_Response__c resp = existingResponses.get(qm.Id);
    //                 wrap.answer = resp.Answer__c;
    //                 //wrap.hasResponse = true;
    //                 wrap.responseId = resp.Id;
    //             } else {
    //                 wrap.answer = '';
    //                 //wrap.hasResponse = false;
    //                 wrap.responseId = null;
    //             }
    //             finalList.add(wrap);
    //         }
    //         System.debug('finalList ===> ' + finalList + 'size::>>'+finalList.size());
    //         wrapper.isLoggedUserisOppOwner=false;
    //         if(oppList.size()>0){
    //             wrapper.isLoggedUserisOppOwner=oppList[0].OwnerId==UserInfo.getUserId() && oppList[0].Hide_Buttons__c==false;
    //         }
    //         wrapper.stateMap = stateCodeMap;
    //         wrapper.countryMap = countryCodeMap;
    //         wrapper.pdts = pdts;
    //         wrapper.questionResponse = finalList;
    //         wrapper.priceBookEntries = priceBookEntries;
    //         return wrapper;
    //     } catch(Exception e) {
    //         System.debug('Error ---> '+e.getMessage() +' at Line Number ---> '+e.getLineNumber());
    //         return wrapper;
    //     }
    // }


    

    public class responseWrap {
        @AuraEnabled public String status;
        @AuraEnabled public String nextStage;
    }

    @AuraEnabled
    public static Map<String, List<String>> getFieldDependencies(String objectName, String controllingField, String dependentField)
    {
        Map<String, List<String>> controllingInfo = new Map<String, List<String>>();
        
        Schema.SObjectType objType = Schema.getGlobalDescribe().get(objectName);
        
        Schema.DescribeSObjectResult describeResult = objType.getDescribe();
        Schema.DescribeFieldResult controllingFieldInfo = describeResult.fields.getMap().get(controllingField).getDescribe();
        Schema.DescribeFieldResult dependentFieldInfo = describeResult.fields.getMap().get(dependentField).getDescribe();
        
        List<Schema.PicklistEntry> controllingValues = controllingFieldInfo.getPicklistValues();
        List<Schema.PicklistEntry> dependentValues = dependentFieldInfo.getPicklistValues();
        
        for(Schema.PicklistEntry currControllingValue : controllingValues)
        {
            System.debug('ControllingField: Label:' + currControllingValue.getLabel());
            controllingInfo.put(currControllingValue.getLabel(), new List<String>());
        }
        
        for(Schema.PicklistEntry currDependentValue : dependentValues)
        {
            String jsonString = JSON.serialize(currDependentValue);
            
            MyPickListInfo info = (MyPickListInfo) JSON.deserialize(jsonString, MyPickListInfo.class);
            
            String hexString = EncodingUtil.convertToHex(EncodingUtil.base64Decode(info.validFor)).toUpperCase();
            
            System.debug('DependentField: Label:' + currDependentValue.getLabel() + ' ValidForInHex:' + hexString + ' JsonString:' + jsonString);
            
            Integer baseCount = 0;
            
            for(Integer curr : hexString.getChars())
            {
                Integer val = 0;
                
                if(curr >= 65)
                {
                    val = curr - 65 + 10;
                }
                else
                {
                    val = curr - 48;
                }
                
                if((val & 8) == 8)
                {
                    System.debug('Dependent Field: ' + currDependentValue.getLabel() + ' Partof ControllingField:' + controllingValues[baseCount + 0].getLabel());
                    controllingInfo.get(controllingValues[baseCount + 0].getLabel()).add(currDependentValue.getLabel());
                }
                if((val & 4) == 4)
                {
                    System.debug('Dependent Field: ' + currDependentValue.getLabel() + ' Partof ControllingField:' + controllingValues[baseCount + 1].getLabel());
                    controllingInfo.get(controllingValues[baseCount + 1].getLabel()).add(currDependentValue.getLabel());                    
                }
                if((val & 2) == 2)
                {
                    System.debug('Dependent Field: ' + currDependentValue.getLabel() + ' Partof ControllingField:' + controllingValues[baseCount + 2].getLabel());
                    controllingInfo.get(controllingValues[baseCount + 2].getLabel()).add(currDependentValue.getLabel());                    
                }
                if((val & 1) == 1)
                {
                    System.debug('Dependent Field: ' + currDependentValue.getLabel() + ' Partof ControllingField:' + controllingValues[baseCount + 3].getLabel());
                    controllingInfo.get(controllingValues[baseCount + 3].getLabel()).add(currDependentValue.getLabel());                    
                }
                
                baseCount += 4;
            }            
        } 
        
        System.debug('ControllingInfo: ' + controllingInfo);
        
        return controllingInfo;
    }

    class MyPickListInfo {
        public String active {get; set;}
        public String defaultValue {get; set;}
        public String label {get; set;}
        public String value {get; set;}
        public String validFor {get; set;}
    } 

    @AuraEnabled
    public static responseWrap saveResponses(String opportunityId, List<ResponseWrapper> questionResponses, Sample_Demo__c sampleDemoRec, List<Sample_Line_Item__c> SLIs, Sample_Demo__c sampleObj) {
        System.debug('sampleDemoRec --> ' + sampleDemoRec);
        System.debug('case data ===> ' + sampleObj);

        if(sampleObj.Case_Visit_Date_Time__c == null){
                sampleObj.Case_Visit_Date_Time__c = System.now().addDays(1);
            }
        
        List<Questionnaire_Response__c> toInsert = new List<Questionnaire_Response__c>();
        List<Questionnaire_Response__c> toUpdate = new List<Questionnaire_Response__c>();
        List<Opportunity> oppList = new List<Opportunity>();
        List<Contact> conList = new List<Contact>();
        List<Task> taskList = new List<Task>();
        responseWrap wrap = new responseWrap();
        try {
            System.debug('Responses for Questionnaire Form ---> ' + questionResponses);
            System.debug('Opportunity Id ---> ' + opportunityId);
            System.debug('Sample/Demo Record ---> ' + sampleDemoRec);
            System.debug('SLIs ---> ' + SLIs);
            String newStage = '';
            String projectStage;
            String hasTenderDocument;
            if (!String.isBlank(opportunityId)) {
                oppList = [SELECT Id, Name, StageName, AccountId,Project__c,Project__r.Project_Stage__c,Project__r.Project_Purpose__c,RecordType.DeveloperName 
                        FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
                       if(sampleDemoRec!=null){
                        sampleDemoRec.Opportunity__c = oppList.size()>0?oppList[0].Id:null;
                       } 
            }
            for (ResponseWrapper resp : questionResponses) {
                System.debug('resp==>'+resp);
                if (resp.question == 'Is training/sampling required?') {
                    if (resp.answer != null && (resp.answer == 'Sampling' || resp.answer == 'Training') && oppList[0] != null && oppList[0].RecordType.DeveloperName != 'Specification') {
                        newStage = 'Sampling';  
                    }
                }
                if(resp.question == 'What is the stage of the project?'){
                    projectStage = resp.answer;
                }
                if(resp.question == 'Do you have tender document?'){
                   hasTenderDocument=resp.answer; 
                }
            }
            if(hasTenderDocument!=null && String.isNotBlank(hasTenderDocument)){
                Opportunity opp=new Opportunity();
                opp.Id=opportunityId;
                opp.Tender_Upload__c=hasTenderDocument;

                update opp;
            }

            if (!String.isBlank(opportunityId)) {
                taskList = [
                    SELECT Id, WhatId, Subject, Status, CreatedDate 
                    FROM Task 
                    WHERE WhatId = :opportunityId 
                    AND Subject = 'Fill the Questionnaire Form' 
                    AND Status = 'Open' 
                    ORDER BY CreatedDate 
                    LIMIT 1
                ];
                if (oppList[0].AccountId != null) {
                    conList = [
                        SELECT Id 
                        FROM Contact 
                        WHERE AccountId = :oppList[0].AccountId 
                        ORDER BY CreatedDate 
                        LIMIT 1
                    ];
                }
                if (!oppList.isEmpty() && oppList[0].Project__c != null) {
                    Project__c projToUpdate = new Project__c(
                        Id = oppList[0].Project__c,
                        Project_Stage__c = projectStage
                    );
                    System.debug('projToUpdate-->beforeUpdate'+ projToUpdate);
                    update projToUpdate;
                     System.debug('projToUpdate-->afterUpdate'+ projToUpdate);
                }

                
            }
            if (!questionResponses.isEmpty()) {
                for (ResponseWrapper r : questionResponses) {
                    if (r.responseId != null) {
                        toUpdate.add(new Questionnaire_Response__c(
                            Id = r.responseId,
                            Answer__c = r.answer
                        ));
                    } else {
                        toInsert.add(new Questionnaire_Response__c(
                            Opportunity__c = opportunityId,
                            Questionnaire_Master__c = r.masterId,
                            Answer__c = r.answer,
                            Question__c = r.question
                        ));
                    }
                }
                if (!toInsert.isEmpty()) insert toInsert;
                if (!toUpdate.isEmpty()) update toUpdate;
            }
            if (sampleDemoRec != null) {
                sampleDemoRec.Contact__c = !conList.isEmpty() ? conList[0].Id : null;
                sampleDemoRec.Account__c = oppList[0].AccountId;
                if(sampleDemoRec.Case_no__c != null){
                    Date d = Date.valueOf(sampleDemoRec.Sample_Required_Date__c);
                    System.debug('d==>' + d);

                    DateTime startDt = DateTime.newInstance(d, Time.newInstance(0, 0, 0, 0));
                    DateTime endDt   = startDt.addDays(1);

                    Integer assignedCases = [
                        SELECT COUNT()
                        FROM Case
                        WHERE OwnerId = :sampleDemoRec.Case_no__c
                        AND CreatedDate >= :startDt
                        AND CreatedDate < :endDt
                    ];
                // List<Case> assignedCases = [select Id,OwnerId from Case where CreatedDate = TODAY  and OwnerId =: sampleDemoRec.Case_no__c];
                List<User> ctsUser = [select Id,Name,ManagerId,Manager.Name from User Where Id =: sampleDemoRec.Case_no__c Limit 1];
                if(assignedCases >= 2){
                    sampleDemoRec.Case_no__c = ctsUser[0].ManagerId;
                    sampleDemoRec.Case_Owner_name__c = ctsUser[0].Manager.Name;
                }else{
                    sampleDemoRec.Case_no__c = ctsUser[0].Id;
                    sampleDemoRec.Case_Owner_name__c = ctsUser[0].Name;
                }
            }
                insert sampleDemoRec;
                if (!SLIs.isEmpty()) {
                    for (Sample_Line_Item__c sli : SLIs) {
                        sli.Sample_Demo__c = sampleDemoRec.Id;
                    }
                    insert SLIs;
                }
                if (sampleObj != null) {
                    sampleObj.Id = sampleDemoRec.Id;
                    sampleObj.Account__c = oppList[0].AccountId;
                    update sampleObj;
                }
            }
            // if (newStage != '') {
            //     oppList[0].StageName = newStage;
            //     update oppList;
            // }
            if (!taskList.isEmpty()) {
                taskList[0].Status = 'Completed';
                update taskList;
            }
            wrap.nextStage = newStage;
            wrap.status = 'Success';
            return wrap;
        } catch (Exception e) {
            System.debug('Error ===> ' + e.getMessage() + ' at Line ===> ' + e.getLineNumber());
            wrap.nextStage = '';
            wrap.status = 'Error ===> ' + e.getMessage() + ' at Line ===> ' + e.getLineNumber();
            return wrap;
        }
    }

    @AuraEnabled
    public static String updateOpp(String oppId, String nextStage) {
        System.debug('Opportunity Id ---> ' + oppId);
        System.debug('next stage ---> ' + nextStage);
        if(oppId == null || oppId == '') {
            System.debug('No opp Id found!');
        }
        try {
            Opportunity opp = new Opportunity(
                Id = oppId,
                StageName = nextStage
            );
            update opp;
            return 'Success';
        } catch(Exception e) {
            System.debug('Error ===> ' + e.getMessage() + ' at Line ===> ' + e.getLineNumber());
            return 'Error ===> ' + e.getMessage() + ' at Line ===> ' + e.getLineNumber();
        }
    }

    public class ResponseWrapper {
        @AuraEnabled public String responseId { get; set; }
        @AuraEnabled public String masterId { get; set; }
        @AuraEnabled public String answer { get; set; }
        @AuraEnabled public String question { get; set; }
    }

    // Chenchhu Lakshmi Bojja
    // 2025-10-14
    @AuraEnabled(cacheable=true)
    public static List<RecordType> getCaseRecordTypes(){
        try {
            List<RecordType> caseRecordTypes = [SELECT Id, Name,DeveloperName FROM RecordType WHERE SobjectType = 'Case' AND IsActive = true];
            return caseRecordTypes;
        } catch (Exception e) {
            System.debug('Error occurred while fetching the case record types. Error message ---> ' + e.getMessage() + ' at Line ---> ' + e.getLineNumber());
            throw new AuraHandledException(e.getMessage());
        }
    }
    public class CasePicklistValuesWrapper{
        @AuraEnabled public List<String> productSegmentValues { get; set; }
        @AuraEnabled public List<String> productSubSegmentValues { get; set; }
        @AuraEnabled public List<String> areaOfApplicationValues { get; set; }
        @AuraEnabled public List<String> sampleExecutedByValues { get; set; }
        @AuraEnabled public List<String> applicatorTrainingValues { get; set; }
        @AuraEnabled public List<String> sampleApprovalStatusValues { get; set; }
        @AuraEnabled public List<String> isMaterialAvailableValues { get; set; }
        @AuraEnabled public List<String> testingCategoryValues { get; set; }
        @AuraEnabled public List<String> availabilityOfCutTilesValues { get; set; }
        @AuraEnabled public List<String> getBusinessUnit { get; set; }
        @AuraEnabled public List<String> proposedDivisionCode { get; set; }
        @AuraEnabled public List<User> trainingRequestedByValues { get; set; }
        @AuraEnabled public List<Contact> contactList { get; set; }
        
    }
    @AuraEnabled(cacheable=true)
    public static CasePicklistValuesWrapper getPicklistValuesOfCase(){
        try {
            CasePicklistValuesWrapper warp=new CasePicklistValuesWrapper();
            warp.productSegmentValues = new List<String>();
            warp.productSubSegmentValues = new List<String>();
            warp.areaOfApplicationValues = new List<String>();
            warp.sampleExecutedByValues = new List<String>();
            warp.applicatorTrainingValues = new List<String>();
            warp.sampleApprovalStatusValues = new List<String>();
            warp.isMaterialAvailableValues = new List<String>();
            warp.testingCategoryValues = new List<String>();
            warp.availabilityOfCutTilesValues = new List<String>();
            warp.getBusinessUnit = new List<String>();
            warp.proposedDivisionCode = new List<String>();
            warp.trainingRequestedByValues = [SELECT Id,Name,FirstName,LastName FROM User WHERE IsActive = true ORDER BY Name ASC];
            warp.contactList = [SELECT Id, Name, Phone, Email FROM Contact];

            List<Schema.PicklistEntry> productSegmentValues = Case.Product_Segement__c.getDescribe().getPicklistValues();
            System.debug('productSegmentValues ---> ' + productSegmentValues);
            for(Schema.PicklistEntry value : productSegmentValues){
                warp.productSegmentValues.add(value.getValue());
            }
            System.debug('warp.productSegmentValues ---> ' + warp.productSegmentValues);

            List<Schema.PicklistEntry> productSubSegmentValues = Case.Product_Sub_Segement__c.getDescribe().getPicklistValues();
            for(Schema.PicklistEntry value : productSubSegmentValues){
                warp.productSubSegmentValues.add(value.getValue());
            }

            List<Schema.PicklistEntry> areaOfApplicationValues = Case.Area_of_Application__c.getDescribe().getPicklistValues();
            for(Schema.PicklistEntry value : areaOfApplicationValues){
                warp.areaOfApplicationValues.add(value.getValue());
            }

            List<Schema.PicklistEntry> sampleExecutedByValues = Case.Sample_Executed_By__c.getDescribe().getPicklistValues();
            for(Schema.PicklistEntry value : sampleExecutedByValues){
                warp.sampleExecutedByValues.add(value.getValue());
            }

            List<Schema.PicklistEntry> applicatorTrainingValues = Case.Applicator_Training_Status__c.getDescribe().getPicklistValues();
            for(Schema.PicklistEntry value : applicatorTrainingValues){
                warp.applicatorTrainingValues.add(value.getValue());
            }

            List<Schema.PicklistEntry> sampleApprovalStatusValues = Case.Sample_Approval_status__c.getDescribe().getPicklistValues();
            for(Schema.PicklistEntry value : sampleApprovalStatusValues){
                warp.sampleApprovalStatusValues.add(value.getValue());
            }

            List<Schema.PicklistEntry> isMaterialAvailableValues = Case.Is_Material_Available_On_Site__c.getDescribe().getPicklistValues();
            for(Schema.PicklistEntry value : isMaterialAvailableValues){
                warp.isMaterialAvailableValues.add(value.getValue());
            }
            List<Schema.PicklistEntry> testingCategoryValues = Case.Testing_Category__c.getDescribe().getPicklistValues();
            for(Schema.PicklistEntry value : testingCategoryValues){
                warp.testingCategoryValues.add(value.getValue());
            }

            List<Schema.PicklistEntry> availabilityOfCutTilesValues = Case.Availability_of_cut_tile_and_stone_at_si__c.getDescribe().getPicklistValues();
            for(Schema.PicklistEntry value : availabilityOfCutTilesValues){
                warp.availabilityOfCutTilesValues.add(value.getValue());
            }

            List<Schema.PicklistEntry> getBusinessUnit = Account.Business_Unit__c.getDescribe().getPicklistValues();
            for(Schema.PicklistEntry value : getBusinessUnit){
                warp.getBusinessUnit.add(value.getValue());
            }

            List<Schema.PicklistEntry> proposedDivisionCode = Account.Proposed_division_code__c.getDescribe().getPicklistValues();
            for(Schema.PicklistEntry value : proposedDivisionCode){
                warp.proposedDivisionCode.add(value.getValue());
            }
            System.debug('warp ---> ' + warp.productSubSegmentValues);
            
            return warp;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
    
}