public with sharing class FieldVisitTableController {

    public class AccProjectData{
        @Auraenabled public List<Account> accList{get;set;}
        @Auraenabled public List<Project__c> projectList{get;set;}
        @AuraEnabled public Boolean isSalesOrCTSLogged{get;set;}
    }

    @AuraEnabled 
    public static AccProjectData getAccProjectData(){
        try {
            List<Account> accList = [SELECT Id,Name,BillingLatitude, BillingLongitude FROM Account WHERE BillingLatitude != null AND BillingLongitude != null];
            List<Project__c> projectList = [SELECT Id,Name,Project_GeoLocation__Latitude__s,Project_Location__Longitude__s from Project__c WHERE Project_GeoLocation__Latitude__s != null AND Project_Location__Longitude__s != null];
            List<User> users = [
                SELECT Id, Profile.Name
                FROM User
                WHERE Id = :UserInfo.getUserId()
                AND (Profile.Name = 'Service Consultant' 
                    OR Profile.Name = 'Solution Consultant')
                LIMIT 1
            ];
            Boolean isSalesOrCTSLogged = users.isEmpty() ? false : true;
            System.debug('UserInfo.getUserId()'+UserInfo.getUserId());
            System.debug('isSalesOrCTSLogged ===> ' + isSalesOrCTSLogged);

            AccProjectData accProjectObj = new AccProjectData();
            accProjectObj.accList = accList.isEmpty() ? null : accList;
            accProjectObj.projectList = projectList.isEmpty() ? null : projectList;
            accProjectObj.isSalesOrCTSLogged = isSalesOrCTSLogged;
            return accProjectObj;
        } catch (Exception e) {
            System.debug('Error ===> ' + e.getMessage() + ' at Line ===>' + e.getLineNumber());
            return null;
        }
    }

    public class OpportunityDataWrapper {
        @AuraEnabled public String Name { get; set; }
        @AuraEnabled public String AccountName { get; set; }
        @AuraEnabled public String Stage { get; set; }
        @AuraEnabled public String CloseDate { get; set; }
        @AuraEnabled public String Amount { get; set; }       
    }
    public class JourneyDataWrapper{
        @AuraEnabled public String Name { get; set; }
        @AuraEnabled public String Mobile { get; set; }
        @AuraEnabled public String Stage { get; set; }
        @AuraEnabled public String Status { get; set; }
        @AuraEnabled public String CustomerType { get; set; }    
    }
    public class LeadDataWrapper{
        @AuraEnabled public String Name { get; set; }
        @AuraEnabled public String Email { get; set; }
        @AuraEnabled public String Phone { get; set; }
        @AuraEnabled public String Company { get; set; }
        @AuraEnabled public String CustomerType { get; set; }
        @AuraEnabled public String Website { get; set; }    
    }
    public class LostOpportunityDataWrapper {
        @AuraEnabled public String Name { get; set; }
        @AuraEnabled public String AccountName { get; set; }
        @AuraEnabled public String Stage { get; set; }
        @AuraEnabled public String CloseDate { get; set; }
        @AuraEnabled public String Amount { get; set; }
        @AuraEnabled public String LossReason { get; set; }       
    }
    public class CaseWrapper{
        @AuraEnabled public String CaseNumber {get;set;}
        @AuraEnabled public String Subject {get;set;}
        @AuraEnabled public String Status {get;set;}
        @AuraEnabled public String CaseDate {get;set;}
        @AuraEnabled public String Priority {get;set;}
        @AuraEnabled public String RecordType {get;set;}
    }

    @AuraEnabled
    public static List<Object> getFullData(String category) {
        
        try {
            System.debug('category ===>'+category);
            if (category == 'Total Opportunities') {

                List<OpportunityDataWrapper> dwList = new List<OpportunityDataWrapper>();
                String fields = String.join(new List<String>(Opportunity.SObjectType.getDescribe().fields.getMap().keySet()), ',')+', Account.Name';
                List<Opportunity> lostList = Database.query('SELECT ' + fields + ' FROM Opportunity ');


                for (Opportunity opp : lostList) {
                    OpportunityDataWrapper wrap = new OpportunityDataWrapper();
                    wrap.Name = opp.Name;
                    wrap.AccountName = opp.Account != null ? opp.Account.Name : '';
                    wrap.Stage = opp.StageName != null ? opp.StageName : '';
                    wrap.CloseDate = String.valueOf(opp.CloseDate);
                    wrap.Amount =String.valueOf(opp.Amount) !=null? String.valueOf(opp.Amount):'0';
                    
                    dwList.add(wrap);
                }
                return dwList;

            } else if (category == 'Converted Leads') {
                List<JourneyDataWrapper> dwList = new List<JourneyDataWrapper>();
               String fields = String.join(new List<String>(Lead.SObjectType.getDescribe().fields.getMap().keySet()), ',');
               List<Lead> jourList = Database.query('SELECT ' + fields + ' FROM Lead WHERE Status = \'Convert\'');

                for (Lead lead : jourList) {
                    JourneyDataWrapper wrap = new JourneyDataWrapper();
                    String FullName=lead.FirstName!=null?lead.FirstName:''+' '+lead.LastName!=null?lead.LastName:'';
                   
                    wrap.Name = FullName!=null?FullName.trim():'';
                    wrap.Mobile = lead.MobilePhone!=null?lead.MobilePhone:'';
                    wrap.Stage =lead.LeadSource!=null?lead.LeadSource:'';
                    wrap.Status = lead.Status!=null?lead.Status:'';
                    wrap.CustomerType =lead.Customer_type__c!=null?lead.Customer_type__c:'';
                    dwList.add(wrap);
                }
              return dwList;
            } else if (category == 'New Leads') {
                List<LeadDataWrapper> dwList = new List<LeadDataWrapper>();
               String fields = String.join(new List<String>(Lead.SObjectType.getDescribe().fields.getMap().keySet()), ',')+',RecordType.Name';
               List<Lead> ldList = Database.query('SELECT ' + fields + ' FROM Lead WHERE RecordType.Name = \'MQL\' OR RecordType.Name=\'FTC\'');


                for (Lead lead : ldList) {
                    LeadDataWrapper wrap = new LeadDataWrapper();
                    String FullName=lead.LastName!=null?lead.LastName:''+' '+lead.FirstName!=null?lead.FirstName:'';
                    wrap.Name = FullName;
                    wrap.Email = lead.Email!=null?lead.Email:'';
                    wrap.Phone = lead.Phone!=null?lead.phone:'';
                    wrap.Company = lead.Company;
                    wrap.CustomerType = lead.Customer_type__c!=null?lead.Customer_type__c:'';
                    wrap.Website = lead.Website != null ? lead.Website.toString() : '';
                    dwList.add(wrap);
                }
                return dwList;
            } else if (category == 'Lost Opportunities') {
                List<LostOpportunityDataWrapper> dwList = new List<LostOpportunityDataWrapper>();
                String fields = String.join(new List<String>(Opportunity.SObjectType.getDescribe().fields.getMap().keySet()), ',')+', Account.Name';
                List<Opportunity> lostList = Database.query('SELECT ' + fields + ' FROM Opportunity WHERE StageName = \'Closed Lost\'');


                for (Opportunity opp : lostList) {
                    LostOpportunityDataWrapper wrap = new LostOpportunityDataWrapper();
                    wrap.Name = opp.Name;
                    wrap.AccountName = opp.Account != null ? opp.Account.Name : '';
                    wrap.Stage = opp.StageName != null ? opp.StageName : '';
                    wrap.CloseDate = String.valueOf(opp.CloseDate);
                    wrap.Amount =String.valueOf(opp.Amount) !=null? String.valueOf(opp.Amount):'0';
                    wrap.LossReason = opp.Loss_Reason__c!= null ?opp.Loss_Reason__c: '';
                    dwList.add(wrap);
                }
                return dwList;
            }
            else if(category == 'Total Cases' || category == 'Sampling Cases' || category == 'Training Cases' || category == 'Testing Cases')  {
                System.debug('category'+category);
                List<CaseWrapper> dwList = new List<CaseWrapper>();
                String fields = String.join(new List<String>(Case.SObjectType.getDescribe().fields.getMap().keySet()), ',')+', RecordType.DeveloperName';
                List<Case> caseList = Database.query('SELECT ' + fields + ' FROM Case WHERE OwnerId = \''+UserInfo.getUserId()+'\'');
                for(Case cs : caseList){
                    CaseWrapper wrap = new CaseWrapper();
                    wrap.CaseNumber = cs.CaseNumber;
                    wrap.Status = cs.Status;
                    wrap.Priority = cs.Priority;
                    wrap.Subject = cs.Subject;
                    wrap.RecordType = cs.RecordType.DeveloperName;
                    dwList.add(wrap);
                }
                System.debug('dwList'+dwList);
                return dwList;
            }

            return null;         
        } catch (Exception e) {
            throw new AuraHandledException('Error: ' + e.getMessage());
        }
    }
}