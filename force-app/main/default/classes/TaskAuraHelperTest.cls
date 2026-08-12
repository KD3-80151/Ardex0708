@isTest
public class TaskAuraHelperTest {
     @TestSetup
    static void setupTestData(){
        Contact con=new Contact(LastName='contact');
        insert con;
        Project__c pr=new Project__c(Name='pr');
        insert pr;
        Opportunity testOpportunity = new Opportunity(
            Name = 'Test Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            Project__c=pr.Id
        );
        insert testOpportunity;
        
        Task_Master__c tm=new Task_Master__c(Action_Type__c='Flow',Action_URL__c='https://inactive.com',Object_Type__c='Opportunity',IsActive__c=true,Task_Subject__c='Subject');
        insert tm;
        Task t=new Task(Subject='Call',Description='Description',Status='Open',WhoId=con.Id,WhatId=null,ActivityDate= Date.today(),Task_Master__c=tm.Id);
        insert t;
        
        
    }
    @isTest
    static void testgetCurrentTaskRecord(){
        Task testTask = [SELECT Id FROM Task LIMIT 1];
        
        Test.startTest();
        Task res=TaskAuraHelper.getCurrentTaskRecord(testTask.Id);
        Test.stoptest();
    
    }
    @isTest
    static void testgetCurrentTaskRecordNUll(){        
        Test.startTest();
        Task res=TaskAuraHelper.getCurrentTaskRecord(null);
        Test.stoptest();    
    }
    
}