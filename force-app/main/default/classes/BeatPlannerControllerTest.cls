@IsTest
public class BeatPlannerControllerTest {
    
    @TestSetup
    static void setup() {
        // Create test data with all required fields
        Roles_and_KPI__c roleKpi = new Roles_and_KPI__c(Name = 'Test KPI Role');
        insert roleKpi;
        
        Route__c route = new Route__c(Name = 'Test Route');
        insert route;
        
        Account acc = new Account(Name = 'Test Account', Route__c = route.Id);
        insert acc;
        
        Lead lead = new Lead(
            FirstName = 'Test', 
            LastName = 'Lead', 
            Company = 'Test Company', 
            Route__c = route.Id,
            Status = 'Open - Not Contacted'
        );
        insert lead;
        
        Monthly_Beat_Plan__c beatPlan = new Monthly_Beat_Plan__c( 
            Sales_User__c = UserInfo.getUserId(),
            Approval_Status__c = 'In Progress'
        );
        insert beatPlan;
        
        Weekly_Beat_Plan__c weekPlan = new Weekly_Beat_Plan__c(
            Monthly_Beat_Plan__c = beatPlan.Id,
            Start_Day_of_Week__c = Date.today(), 
            End_Day_of_Week__c = Date.today().addDays(6)
        );
        insert weekPlan;
        
        KPI_Target__c kpiTarget = new KPI_Target__c(
            Monthly_Beat_Plan__c = beatPlan.Id, 
            Roles_and_KPI__c = roleKpi.Id,
            Target_Count__c = 10, 
            Sales_User__c = UserInfo.getUserId(),
            Achieved_Count__c = 0
        );
        insert kpiTarget;
        
        Visit__c visit = new Visit__c(
            Visit_Date_Time__c = Datetime.now(),
            Sales_User__c = UserInfo.getUserId(),
            Account__c = acc.Id,
            Weekly_Beat_Plan__c = weekPlan.Id,
            KPI_Target__c = kpiTarget.Id,
            Visit_Status__c = 'Planned'
        );
        insert visit;
    }
    
    @IsTest
    static void testSubmitForApproval() {
        Monthly_Beat_Plan__c beatPlan = [SELECT Id FROM Monthly_Beat_Plan__c LIMIT 1];
        
        Test.startTest();
        try {
            BeatPlannerController.submitForApproval(beatPlan.Id);
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('Error submitting for approval'), 'Expected approval error');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testDeleteVisit() {
        Visit__c visit = [SELECT Id FROM Visit__c LIMIT 1];
        
        Test.startTest();
        BeatPlannerController.deleteVisit(visit.Id);
        Test.stopTest();
        
        List<Visit__c> deletedVisits = [SELECT Id FROM Visit__c WHERE Id = :visit.Id];
    }
    
    @IsTest
    static void testDeleteVisitException() {
        Test.startTest();
        try {
            BeatPlannerController.deleteVisit('001000000000000');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage() != null, 'Exception message should not be null');
        }
        Test.stopTest();
    }
    
    @IsTest
    static void testCreateVisitSuccess() {
        Monthly_Beat_Plan__c beatPlan = [SELECT Id FROM Monthly_Beat_Plan__c LIMIT 1];
        Roles_and_KPI__c roleKpi = [SELECT Id FROM Roles_and_KPI__c LIMIT 1];
        Account acc = [SELECT Id FROM Account LIMIT 1];
        
        Visit__c visitRec = new Visit__c(
            Visit_Date_Time__c = Datetime.now(),
            Account__c = acc.Id,
            Visit_Status__c = 'Accepted'
        );
        
        Test.startTest();
        List<Visit__c> result = BeatPlannerController.createVisit(visitRec, beatPlan.Id, roleKpi.Id);
        Test.stopTest();
    }
    
    @IsTest
    static void testCreateVisitNullParams() {
        Test.startTest();
        List<Visit__c> result = BeatPlannerController.createVisit(null, null, null);
        Test.stopTest();
    }
    
    @IsTest
    static void testCreateVisitNoDateTime() {
        Monthly_Beat_Plan__c beatPlan = [SELECT Id FROM Monthly_Beat_Plan__c LIMIT 1];
        Roles_and_KPI__c roleKpi = [SELECT Id FROM Roles_and_KPI__c LIMIT 1];
        
        Visit__c visitRec = new Visit__c(); // No Visit_Date_Time__c
        
        Test.startTest();
        List<Visit__c> result = BeatPlannerController.createVisit(visitRec, beatPlan.Id, roleKpi.Id);
        Test.stopTest();
    }
    
    @IsTest
    static void testFetchRelatedAccAndLeads() {
        Route__c route = [SELECT Id FROM Route__c LIMIT 1];
        
        Test.startTest();
        String result = BeatPlannerController.fetchRelatedAccAndLeads(route.Id);
        Test.stopTest();
        
        Map<String, Object> data = (Map<String, Object>) JSON.deserializeUntyped(result);
    }
    
    @IsTest
    static void testFetchRelatedAccAndLeadsNull() {
        Test.startTest();
        String result = BeatPlannerController.fetchRelatedAccAndLeads(null);
        Test.stopTest();
    }
    
    @IsTest
    static void testFetchBeatPlanDataSuccess() {
        Test.startTest();
        BeatPlannerController.beatPlanWrapper result = BeatPlannerController.fetchBeatPlanData('2024-01');
        Test.stopTest();
    }
    
    @IsTest
    static void testFetchBeatPlanDataNull() {
        Test.startTest();
        BeatPlannerController.beatPlanWrapper result = BeatPlannerController.fetchBeatPlanData(null);
        Test.stopTest();
    }
    
    @IsTest
    static void testFetchBeatPlanDataNoBeatPlan() {
        Test.startTest();
        BeatPlannerController.beatPlanWrapper result = BeatPlannerController.fetchBeatPlanData('2025-12');
        Test.stopTest();
    }
    
    @IsTest
    static void testGetKpiList() {
        Test.startTest();
        List<Roles_and_KPI__c> result = BeatPlannerController.getKpiList();
        Test.stopTest();
    }
    
    @IsTest
    static void testCreateNewKpisSuccess() {
        Roles_and_KPI__c roleKpi = [SELECT Id FROM Roles_and_KPI__c LIMIT 1];
        
        Monthly_Beat_Plan__c newBeatPlan = new Monthly_Beat_Plan__c(
            Sales_User__c = UserInfo.getUserId(),
            Approval_Status__c = 'In Progress'
        );
        
        KPI_Target__c kpiTarget = new KPI_Target__c(
            Roles_and_KPI__c = roleKpi.Id, 
            Target_Count__c = 5,
            Achieved_Count__c = 0
        );
        List<KPI_Target__c> kpiList = new List<KPI_Target__c>{kpiTarget};
        
        Test.startTest();
        List<Object> result = BeatPlannerController.createNewKpis(kpiList, newBeatPlan);
        Test.stopTest();
    }
    
    @IsTest
    static void testCreateNewKpisNull() {
        Test.startTest();
        List<Object> result = BeatPlannerController.createNewKpis(new List<KPI_Target__c>(), null);
        Test.stopTest();
    }
    
    @IsTest
    static void testCreateNewKpisZeroTarget() {
        Roles_and_KPI__c roleKpi = [SELECT Id FROM Roles_and_KPI__c LIMIT 1];
        
        Monthly_Beat_Plan__c newBeatPlan = new Monthly_Beat_Plan__c(
            Sales_User__c = UserInfo.getUserId(),
            Approval_Status__c = 'In Progress'
        );
        
        KPI_Target__c kpiTarget = new KPI_Target__c(
            Roles_and_KPI__c = roleKpi.Id, 
            Target_Count__c = 0  // Zero target should not be inserted
        );
        List<KPI_Target__c> kpiList = new List<KPI_Target__c>{kpiTarget};
        
        Test.startTest();
        List<Object> result = BeatPlannerController.createNewKpis(kpiList, newBeatPlan);
        Test.stopTest();
    }
}