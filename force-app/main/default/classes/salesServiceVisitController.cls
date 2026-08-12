public with sharing class salesServiceVisitController {
    
    @AuraEnabled(cacheable=false)
    public static Integer validateNoOfVisit(Datetime visitDateTime, String OwnerId){
        System.debug('visitDateTime ---> ' + visitDateTime + ' OwnerId ---> ' + OwnerId);
        Integer visitCount = 0;
        try {
            OwnerId = String.isNotBlank(OwnerId) ? OwnerId : UserInfo.getUserId();
            Date visitDate = visitDateTime.date();
            Datetime startOfDay = Datetime.newInstance(visitDate, Time.newInstance(0, 0, 0, 0));
            Datetime endOfDay = Datetime.newInstance(visitDate, Time.newInstance(23, 59, 59, 999));
            List<User> userList=[SELECT Id,Name,UserRole.DeveloperName FROM User WHERE Id = :OwnerId AND UserRole.DeveloperName != 'Service_Consultant' LIMIT 1];
            if(!userList.isEmpty()){
                return visitCount;
            }
            visitCount = [SELECT COUNT() FROM Visit__c WHERE OwnerId = : OwnerId AND Visit_Date_Time__c >= :startOfDay AND Visit_Date_Time__c <= :endOfDay AND Visit_Status__c != 'Cancelled'];
            System.debug('visitCount ---> ' + visitCount);
        } catch (Exception e) {
            System.debug('Error in validateNoOfVisit: ' + e.getMessage() + ' at line number: ' + e.getLineNumber());
        }
        return visitCount;
    }
    
    @AuraEnabled
    public static User getOwnerIdBasedOnTerritory(Visit__c visitRecord, String selectedObject){
        List<User> userList;
        try {
            String ownerId;
            if(String.isNotBlank(selectedObject) && visitRecord != null){
                if(selectedObject == 'Opportunity'){
                    ownerId = TerritoryAssignmentUtility.assignOpportunityOwnerBasisPincode(visitRecord.Opportunity__c, visitRecord.Id);
                } else if(selectedObject == 'Sample__c') {
                    ownerId = TerritoryAssignmentUtility.assignSampleVisitOwner(visitRecord.Sample_Demo__c, visitRecord.Id);
                } else if(selectedObject == 'Lead') {
                  //  ownerId = TerritoryAssignmentUtility.assignJourneyOwnerBasisPincode(visitRecord.Lead__c, visitRecord.Id);
                } else if(selectedObject == 'Project__c') {
                    ownerId = TerritoryAssignmentUtility.assignProjectOwnerBasisPincode(visitRecord.Project__c, visitRecord.Id);
                } else if(selectedObject == 'Case') {
                    // Logic for Case can be added here
                }
            }
            if(String.isNotBlank(ownerId)){
                userList = [SELECT Id, FirstName,LastName FROM User WHERE Id = :ownerId];
            } 
        } catch (Exception e) {
            System.debug(' error line ===> ' + e.getLineNumber() + ' error message ===> ' + e.getMessage());
        }
        return userList.isEmpty() ? null : userList[0];
    }
    
    @AuraEnabled
    public static void createVisit(Visit__c visitRecord, Boolean sendForApproval){
        System.debug('visitRecord ---> ' + visitRecord);
        System.debug('sendForApproval ---> ' + sendForApproval);
        try {
            insert visitRecord;
            if(sendForApproval){
                sendForVisitApproval(visitRecord.Id);
            }
        }
        catch (Exception e) {
            system.debug('Error in createVisit: '+e.getMessage()+ ' at line number: '+e.getLineNumber());
        }
    }
    
    @AuraEnabled
    public static void sendForVisitApproval(Id visitId){
        try {
            List<Visit__c> visit = [ SELECT Id, Name, OwnerId FROM Visit__c WHERE Id = :visitId LIMIT 1 ];
            List<User> ownerUser = [ SELECT Id, ManagerId FROM User WHERE Id = :visit[0].OwnerId LIMIT 1 ];
            if(!visit.isEmpty() && ownerUser[0].ManagerId != null){
                Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
                req.setObjectId(visit[0].Id);
                req.setSubmitterId(UserInfo.getUserId());
                req.setNextApproverIds(new Id[] { ownerUser[0].ManagerId });
                Approval.ProcessResult result = Approval.process(req);
            }
        } catch (Exception e) {
            System.debug('ERROR :: ' + e.getMessage() + ' AT LINE NUMBER :: ' + e.getLineNumber());
        }
    }
    
    @AuraEnabled(cacheable=true)
    public static User getRoleName(){
        List<User> currentUser;
        try {
            currentUser = [SELECT UserRole.Name,Id,FirstName,LastName FROM User WHERE Id = :UserInfo.getUserId()];
        } catch (Exception e) {
            System.debug('Error retrieving profile name: ' + e.getLineNumber() + e.getMessage());
        }
        return currentUser.isEmpty() ? null : currentUser[0];
    }
    
    @AuraEnabled(cacheable = true)
    public static List<UserTerritory2Association> getUsersList(String accId){
        List<UserTerritory2Association> territoryUsers;
        try {
            List<Account> accList = [SELECT Id,Name from Account WHERE Id =: accId];
            if(!accList.isEmpty()){
                List<ObjectTerritory2Association> territoryList = [SELECT Id, Territory2Id, Territory2.Name FROM ObjectTerritory2Association where ObjectId =: accList[0].Id];
                Set<Id> territoryIds = new Set<Id>();
                for(ObjectTerritory2Association objTerritory : territoryList){
                    territoryIds.add(objTerritory.Territory2Id);
                }
                if(!territoryList.isEmpty()){
                    territoryUsers = [SELECT UserId, User.Name, Territory2Id FROM UserTerritory2Association WHERE Territory2Id IN :territoryIds];
                }
            }
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
        return territoryUsers.isEmpty() ? null : territoryUsers;
    }
    
    public class AddressWrapper {
        @AuraEnabled public Set<Address> address { get; set; }
        @AuraEnabled public Set<Address> addressBill { get; set; }
        @AuraEnabled public Map<String, String> stateMap {get; set;}
        @AuraEnabled public Map<String, String> countryMap {get; set;}
    }
    
    @AuraEnabled
    public static AddressWrapper getAdresses(String objectName, String recordId) {
        System.debug('recordId ---> ' + recordId);
        System.debug('objectName ---> ' + objectName);
        AddressWrapper wrap = new AddressWrapper();
        Map<String, String> stateCodeMap = new Map<String, String>();
        Map<String, String> countryCodeMap = new Map<String, String>();
        Set<Address> addressSet = new Set<Address>();
        Set<Address> addressBillSet=new Set<Address>();
        try {
            Schema.DescribeFieldResult F1 = Visit__c.Visit_Address__CountryCode__s.getDescribe();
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
            // Populate State Map
            Schema.DescribeFieldResult F2 = Visit__c.Visit_Address__StateCode__s.getDescribe();
            List<Schema.PicklistEntry> P2 = F2.getPicklistValues();
            System.debug('P2 ---> ' + P2);
            for(Schema.PicklistEntry p: P2) {
                if(!stateCodeMap.containsKey(p.getLabel())) {
                    stateCodeMap.put(p.getLabel(), p.getValue());
                }
            }
            System.debug('stateCodeMap ---> ' + stateCodeMap);
            switch on objectName {
                when 'Account__c' {
                    List<Account> acc = [SELECT Id, BillingAddress, ShippingAddress FROM Account WHERE Id =: recordId LIMIT 1];
                    List<Address__c> addressList = [SELECT Id, Shipping_Address__c, Account__c, CreatedDate FROM Address__c WHERE Account__c =: recordId ORDER BY CreatedDate];
                    if(!acc.isEmpty()){
                        if(acc[0].BillingAddress != null){
                            // addressSet.add(acc[0].BillingAddress);
                            addressBillSet.add(acc[0].BillingAddress);
                        }
                        if(acc[0].ShippingAddress != null){
                            addressSet.add(acc[0].ShippingAddress);
                        }
                        if(!addressList.isEmpty()){
                            for(Address__c addr : addressList){
                                if(addr.Shipping_Address__c != null){
                                    addressSet.add(addr.Shipping_Address__c);
                                }
                            }
                        }
                    }
                }
                when 'Opportunity__c' {
                    List<Opportunity> opp = [SELECT Id, Billing_Address__c, Shipping_Address__c FROM Opportunity WHERE Id =: recordId LIMIT 1];
                    if(opp[0].Billing_Address__c != null){
                        //  addressSet.add(opp[0].Billing_Address__c);
                        addressBillSet.add(opp[0].Billing_Address__c);
                    }
                    if(opp[0].Shipping_Address__c != null){
                        addressSet.add(opp[0].Shipping_Address__c);
                    }
                }
                when 'Sample_Demo__c' {
                    List<Sample_Demo__c> sample = [SELECT Id, Ship_To__c FROM Sample_Demo__c WHERE Id =: recordId LIMIT 1];
                    if(sample[0].Ship_To__c != null){
                        addressSet.add(sample[0].Ship_To__c);
                    }
                }
                when 'Lead__c' {
                    List<Lead> lead = [SELECT Id, Address FROM Lead WHERE Id =: recordId LIMIT 1];
                    if(lead[0].Address != null){
                        addressSet.add(lead[0].Address);
                    }
                }
                when 'Project__c' {
                    List<Project__c> proj = [SELECT Id, Project_Location__c FROM Project__c WHERE Id =: recordId LIMIT 1];
                    if(proj[0].Project_Location__c != null){
                        addressSet.add(proj[0].Project_Location__c);
                    }
                }                when 'Case' {
                    List<Case> cas = [SELECT Id, Address__c FROM Case WHERE Id =: recordId LIMIT 1];
                    if(cas[0].Address__c != null){
                        addressSet.add(cas[0].Address__c);
                    }
                }
            }
            wrap.address = addressSet;
            wrap.addressBill = addressBillSet;
            wrap.countryMap = countryCodeMap;
            wrap.stateMap = stateCodeMap;
            return wrap;
        }catch(Exception e) {
            System.debug('Error in getAdresses: ' + e.getMessage() + ' at line number: ' + e.getLineNumber());
            return wrap;
        }
    }
}