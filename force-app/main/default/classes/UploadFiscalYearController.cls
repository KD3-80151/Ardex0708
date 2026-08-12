public with sharing class UploadFiscalYearController {
    @AuraEnabled(cacheable=true)
    public static DataWrapperr getDataOnLoad(){
        try {
            DataWrapperr wrap  =new DataWrapperr();
            List<Fiscal_Year__c> fiscalYears = new List<Fiscal_Year__c>();
            fiscalYears = [SELECT Id,Start_Date__c,End_Date__c FROM Fiscal_Year__c WHERE Start_Date__c != null AND End_Date__c != null];
            wrap.fiscalYears = fiscalYears;
            wrap.months = new List<String>();
            wrap.userNames = new List<String>();
            wrap.busUntByUName = new Map<String,Set<String>>();
            wrap.divCodesByBU = new Map<String,String>();
            
            Schema.DescribeFieldResult  fieldResult = Schema.SObjectType.Monthly_Target__c.fields.Month__c;
            for(Schema.PicklistEntry f : fieldResult.getPicklistValues()){
                wrap.months.add(f.getLabel());
            }
            wrap.divisionCodes = new List<String>();
            Schema.DescribeFieldResult  fieldResult1 = Schema.SObjectType.Monthly_Target__c.fields.Division_Code__c;
            for(Schema.PicklistEntry f : fieldResult1.getPicklistValues()){
                wrap.divisionCodes.add(f.getLabel());
            }
            for(User user:[SELECT Id,Name,Username FROM User ]){
                wrap.userNames.add(user.Username);
            }
            for(Territory_Pincode_Mapping__c tpm:[SELECT Id,Assigned_To__c,Assigned_To__r.Username,Business_Unit__c FROM Territory_Pincode_Mapping__c WHERE (Business_Unit__c ='Infrastructure and Industrial' or Business_Unit__c ='Retail and Institutional') AND Assigned_To__c !=null]){
                if(wrap.busUntByUName.containsKey(tpm.Assigned_To__r.Username)){
                    wrap.busUntByUName.get(tpm.Assigned_To__r.Username).add(tpm.Business_Unit__c);
                }else{
                    wrap.busUntByUName.put(tpm.Assigned_To__r.Username,new Set<String>{tpm.Business_Unit__c});
                }
            }
            Map<String,List<String>> divByBusUnit = NavigateToNewOppController.getFieldDependencies('Lead','Business_Unit__c','Proposed_division_code__c');
            for(String busUnit : divByBusUnit.keySet()){
                for(String dC : divByBusUnit.get(busUnit)){
                    wrap.divCodesByBU.put(dC,busUnit);
                }
            }
            return wrap;
        } catch (Exception e) {
            System.debug('Error occured while loading the data--->'+e.getMessage());
            return null;
        }
    }
    public class DataWrapperr {
        @AuraEnabled public List<String> divisionCodes {get;set;} 
        @AuraEnabled public List<String> months {get;set;}
        @AuraEnabled public List<Fiscal_Year__c> fiscalYears {get;set;}
        @AuraEnabled public List<String> userNames {get;set;}
        @AuraEnabled public Map<String,Set<String>> busUntByUName {get;set;}
        @AuraEnabled public Map<String,String> divCodesByBU {get;set;}
    }
    public class FYInsertWrapper {
        @AuraEnabled public Fiscal_Year__c fiscalYear {get;set;}
        @AuraEnabled public List<MonthlyTargetDTO> monthlyTargets {get;set;}
    }

    public class MonthlyTargetDTO {
        @AuraEnabled public String username {get;set;}
        @AuraEnabled public String month {get;set;}
        @AuraEnabled public String divisionCode {get;set;}
        @AuraEnabled public Decimal targetAmount {get;set;}
        @AuraEnabled public String businessUnit {get;set;}
    }

    @AuraEnabled
    public static void saveFiscalYearsAndMonthlyTargets(List<FYInsertWrapper> payload) {
        try{
            System.debug('Data to insert----->'+payload);
             Map<String,String> userNamesById = new Map<String,String>();
            if (payload == null || payload.isEmpty()) {
                throw new AuraHandledException('Payload is empty. Nothing to insert.');
            }
        for(User user:[SELECT Id,Name,Username FROM User ]){
                userNamesById.put(user.Username,user.Id);
            }
        List<Fiscal_Year__c> fyToInsert = new List<Fiscal_Year__c>();

        for (FYInsertWrapper w : payload) {
            fyToInsert.add(w.fiscalYear);
            System.debug('wwwwwwwwww===>'+w);
        }

        if(!fyToInsert.isEmpty()){
            insert fyToInsert;
        }else{
            return ;
        }

        Map<String, Id> fyKeyToId = new Map<String, Id>();
        for (Fiscal_Year__c fy : fyToInsert) {
            String key = String.valueOf(fy.Start_Date__c) + '|' + String.valueOf(fy.End_Date__c);
            fyKeyToId.put(key, fy.Id);
        }

        List<Monthly_Target__c> mtsToInsert = new List<Monthly_Target__c>();

        for (FYInsertWrapper w : payload) {
            String key =String.valueOf(w.fiscalYear.Start_Date__c) + '|' + String.valueOf(w.fiscalYear.End_Date__c);
            Id fyId = fyKeyToId.get(key);

            for (MonthlyTargetDTO dto : w.monthlyTargets) {
                Monthly_Target__c mt = new Monthly_Target__c();
                mt.Fiscal_Year__c = fyId;
                mt.Month__c = dto.month;
                mt.Division_Code__c = dto.divisionCode;
                mt.Target_Amount__c = dto.targetAmount;
                mt.User__c = userNamesById.get(dto.username);
                mt.Business_Unit__c = dto.businessUnit;

                mtsToInsert.add(mt);
            }
        }

        insert mtsToInsert;

        }catch(Exception e){
            System.debug('Error Occured While Inserting Fiscal Years---->'+e.getMessage()+'at line number--->'+e.getLineNumber());
            throw new AuraHandledException(e.getMessage()+' '+e.getLineNumber());
        }
    }
    public class DivWrapper{
        @InvocableVariable
        public String divisionCode;
    }

    @InvocableMethod(label='get business unit ')
    public static List<String>  getBsUnitByDivCode(List<DivWrapper> input){
        try{
            String divCode = input[0].divisionCode;
            Map<String,String> divCodeByBU = new Map<String,String>();
            Map<String,List<String>> divByBusUnit = NavigateToNewOppController.getFieldDependencies('Lead','Business_Unit__c','Proposed_division_code__c');
            for(String busUnit : divByBusUnit.keySet()){
                for(String dC : divByBusUnit.get(busUnit)){
                    divCodeByBU.put(dC,busUnit);
                }
            }
            String res= divCodeByBU.containsKey(divCode)?divCodeByBU.get(divCode):null;
            return new List<String>{res};
        }catch(Exception e){
            System.debug('Error========>'+e.getMessage());
            return null;
        }
    }

}