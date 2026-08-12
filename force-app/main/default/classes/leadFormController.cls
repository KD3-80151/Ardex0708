public without sharing class leadFormController {
    
    @AuraEnabled(cacheable=true)
    public static List<Product2> getAllProducts() {
        return [SELECT Id, Name FROM Product2 LIMIT 1000];
    }

    public class CampaignStatus {
        @AuraEnabled public Boolean isClosed;
        @AuraEnabled public Date startDate;
        @AuraEnabled public Date endDate;
        @AuraEnabled public String message;
    }


    @AuraEnabled(cacheable=true)
    public static CampaignStatus getCampaignStatus(Id campaignId) {
        CampaignStatus result = new CampaignStatus();
        if (campaignId == null) {
            result.isClosed = false;
            result.message = 'No Campaign Id provided';
            return result;
        }

        Campaign c = [SELECT Id, StartDate, EndDate, Name FROM Campaign WHERE Id = :campaignId LIMIT 1];
        result.startDate = c.StartDate;
        result.endDate = c.EndDate;

        // If no EndDate set, treat as not closed (you can change this behavior)
        if (c.EndDate == null) {
            result.isClosed = false;
            result.message = 'No end date set';
            return result;
        }

        Date today = Date.today(); // uses server date
        if (c.EndDate < today) {
            result.isClosed = true;
            result.message = 'Campaign has closed';
        } else {
            result.isClosed = false;
            result.message = 'Campaign is active';
        }
        return result;
    }



    
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getDependentStates(String objectName, String controllingField, String dependentField, String selectedCountryCode) {
        System.debug('objectName ===> ' + objectName);
        System.debug('controllingField ===> ' + controllingField);
        System.debug('dependentField ===> ' + dependentField);
        System.debug('selectedCountryCode ===> ' + selectedCountryCode);
        List<Map<String, String>> stateList = new List<Map<String, String>>();

        Schema.SObjectType objType = Schema.getGlobalDescribe().get(objectName);
        Schema.DescribeSObjectResult describeResult = objType.getDescribe();
        Schema.DescribeFieldResult controllingFieldInfo = describeResult.fields.getMap().get(controllingField).getDescribe();
        Schema.DescribeFieldResult dependentFieldInfo = describeResult.fields.getMap().get(dependentField).getDescribe();

        List<Schema.PicklistEntry> controllingValues = controllingFieldInfo.getPicklistValues();
        List<Schema.PicklistEntry> dependentValues = dependentFieldInfo.getPicklistValues();

        // Build a map of index to controlling field value
        Map<Integer, String> indexToCtrlVal = new Map<Integer, String>();
        for (Integer i = 0; i < controllingValues.size(); i++) {
            indexToCtrlVal.put(i, controllingValues[i].getValue());
        }

        for (Schema.PicklistEntry depVal : dependentValues) {
            String jsonString = JSON.serialize(depVal);
            MyPickListInfo info = (MyPickListInfo) JSON.deserialize(jsonString, MyPickListInfo.class);

            if (String.isBlank(info.validFor)) continue;

            Blob decoded = EncodingUtil.base64Decode(info.validFor);
            String hexString = EncodingUtil.convertToHex(decoded).toUpperCase();

            Integer baseCount = 0;

            for (Integer j = 0; j < hexString.length(); j++) {
                String hexChar = hexString.substring(j, j + 1);
                Integer val = getHexCharAsInt(hexChar);

                for (Integer k = 0; k < 4; k++) {
                    if ((val & (1 << (3 - k))) != 0) {
                        Integer ctrlIndex = baseCount + k;
                        if (indexToCtrlVal.containsKey(ctrlIndex) && indexToCtrlVal.get(ctrlIndex) == selectedCountryCode) {
                            stateList.add(new Map<String, String>{
                                'label' => depVal.getLabel(),
                                'value' => depVal.getValue()
                            });
                        }
                    }
                }
                baseCount += 4;
            }
        }

        return stateList;
    }

    private static Integer getHexCharAsInt(String hexChar) {
        if (hexChar.length() != 1) return 0;
        String chars = '0123456789ABCDEF';
        return chars.indexOf(hexChar.toUpperCase());
    }
    
    
    public class MyPickListInfo {
        public String active {get; set;}
        public String defaultValue {get; set;}
        public String label {get; set;}
        public String value {get; set;}
        public String validFor {get; set;}
    }
    
    
    @AuraEnabled(cacheable=true)
    public static Map<String, List<Map<String, String>>> getAllPickListValForAddress(Map<String, String> ObjectByField) {
        Map<String, List<Map<String, String>>> picklistValByField = new Map<String, List<Map<String, String>>>();
        for (String field : ObjectByField.keySet()) {
            List<Map<String, String>> picklistValues = getPicklistValuesForAddress(ObjectByField.get(field), field);
            picklistValByField.put(field, picklistValues);
            System.debug('picklistValByField ===> ' + picklistValByField);
             System.debug('ObjectByField: ' + ObjectByField);
        }
        return picklistValByField;
    }
    
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getPicklistValuesForAddress(String objName, String fieldName) {
        List<Map<String, String>> options = new List<Map<String, String>>();
        Schema.SObjectType objSobjectType = Schema.getGlobalDescribe().get(objName);
        if(objSobjectType == null) {
        System.debug('Invalid object API name: ' + objName);
    
       }
        Schema.DescribeSObjectResult objDescribeSobject = objSobjectType.getDescribe();
        Map<String, Schema.SObjectField> mapFields = objDescribeSobject.fields.getMap();
       if (mapFields.containsKey(fieldName)) {
        List<Schema.PicklistEntry> lstPickListValues = mapFields.get(fieldName).getDescribe().getPickListValues();
        for (Schema.PicklistEntry picklistEntry : lstPickListValues) {
            Map<String, String> picklistItem = new Map<String, String>();
            picklistItem.put('label', picklistEntry.getLabel());
            picklistItem.put('value', picklistEntry.getValue());
            options.add(picklistItem);
           
        }
    } else {
        System.debug('Field not found: ' + fieldName + ' in object ' + objName);
    }
        return options;
    }
    
    // @AuraEnabled
    // public static void insertLead(Lead leadRec,  String campaignId) {// List<Product_Interested_In__c> interestedProducts,
    //     System.debug('leadRec ===> ' + leadRec);
    //   //  System.debug('journeyRec ===> ' + journeyRec);
    //    // System.debug('interestedProducts ===> ' + interestedProducts);
    //     // List<Lead> duplicateLeads;
    //     // List<Contact> duplicateContacts;
    //     try {
    //         if(leadRec != null){
    //             // duplicateLeads = [SELECT Id FROM Lead WHERE (Email = :leadRec.Email OR Phone =: leadRec.Phone) AND IsConverted = false ORDER BY CreatedDate DESC LIMIT 1];
    //             // duplicateContacts = [SELECT Id FROM Contact WHERE (Email = :leadRec.Email OR Phone =: leadRec.Phone) ORDER BY CreatedDate DESC LIMIT 1];
    //             // System.debug('duplicateLeads ===> ' + duplicateLeads);
    //             // System.debug('duplicateContacts ===> ' + duplicateContacts);
    //             // if(duplicateLeads.size() > 0) {
    //             //     journeyRec.Lead__c = duplicateLeads[0].Id;
    //             // }else if(duplicateContacts.size() > 0){
    //             //     journeyRec.Contact__c = duplicateContacts[0].Id;
    //             // }else{
    //                 insert leadRec;
    //                 CampaignMember campaignMember = new CampaignMember(CampaignId = campaignId, LeadId = leadRec.Id);
    //                 insert campaignMember;
    //                 System.debug('CampaignMember created with Id: ' + campaignMember.Id);
    //                 // if(leadRec.Id != null) {
    //                 //     journeyRec.Lead__c = leadRec.Id;
    //                 // }
    //             }
    //             // if(journeyRec != null) {
    //             //     insert journeyRec;
    //             //     if(interestedProducts != null && interestedProducts.size() > 0) {
    //             //         for(Product_Interested_In__c product : interestedProducts) {
    //             //             product.Journey__c = journeyRec.Id;
    //             //         }
    //             //         insert interestedProducts;
    //             //     }
    //             // }
    //         }
    //     catch (Exception e) {
    //         System.debug('Error ===> ' + e.getLineNumber() + ' ' + e.getMessage());
    //     }
    // }

    @AuraEnabled
    public static Lead insertLead(Lead leadRec, String campaignId) {
        try {
            if (leadRec != null) {
                insert leadRec;
                if (campaignId != null) {
                    insert new CampaignMember(CampaignId = campaignId, LeadId = leadRec.Id);
                }
            }
            return leadRec;
        } catch (Exception e) {
            System.debug('Error ===> ' + e.getLineNumber() + ' ' + e.getMessage());
             throw new AuraHandledException('Lead insert failed: ' + e.getMessage());
        }
    }

    
    @future(callout=true)
    public static void generateAndAttachQRCode(Id campaignId) {
        String qrLink = System.Label.QR_Code_Link + campaignId;
        String qrApiUrl = 'https://api.qrserver.com/v1/create-qr-code/?data=' + EncodingUtil.urlEncode(qrLink, 'UTF-8') + '&size=300x300';
        Http http = new Http();
        HttpRequest req = new HttpRequest();
        req.setEndpoint(qrApiUrl);
        req.setMethod('GET');
        
        try {
            HttpResponse res = http.send(req);
            if (res.getStatusCode() == 200) {
                System.debug('successfully generated QR code for campaign: ' + campaignId);
                System.debug('QR Code URL: ' + qrApiUrl);
                System.debug('QR Code Response: ' + res.getBody());
                Blob imageBlob = res.getBodyAsBlob();
                System.debug('Image Blob Size: ' + imageBlob.size());
                ContentVersion cv = new ContentVersion();
                cv.Title = 'Campaign_QR_' + campaignId;
                cv.PathOnClient = 'CampaignQRCode.png';
                cv.VersionData = imageBlob;
                insert cv;
                System.debug('ContentVersion created with Id: ' + cv.Id);
                
                Campaign cmp = new Campaign(Id = campaignId);
                cmp.QR_Code_Id__c = cv.Id;
                cmp.Lead_Form_Link__c = qrLink;
                update cmp;
                
                ContentDocumentLink cdl = new ContentDocumentLink();
                cdl.ContentDocumentId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id].ContentDocumentId;
                cdl.LinkedEntityId = campaignId;
                cdl.ShareType = 'V';
                insert cdl;
                System.debug('ContentDocumentLink created with Id: ' + cdl.Id);
            } else {
                System.debug('QR Code API call failed. Status: ' + res.getStatus());
            }
        } catch (Exception e) {
            System.debug('Error generating QR code: ' + e.getMessage());
        }
    }
}