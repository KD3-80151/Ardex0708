@isTest
public class sampleApprovalControllerTest {
    
    @testSetup
    static void setupTestData() {
        String orgId = UserInfo.getOrganizationId();
        String dateString = String.valueof(Datetime.now()).replace(' ','').replace(':','').replace('-','');
        Integer randomInt = Integer.valueOf(Math.rint(Math.random()*1000000));
        String uniqueName = orgId + dateString + randomInt;
        
        System.runAs(new User(Id = UserInfo.getUserId())) {
            User manager = new User(
                Username = 'testmanager' + uniqueName + '@test.com',
                Alias = 'tmgr',
                Email = 'testmanager' + uniqueName + '@test.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'TestManager',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1].Id,
                TimeZoneSidKey = 'America/Los_Angeles'
            );
            insert manager;
            
            User testUser = new User(
                Username = 'testuser' + uniqueName + '@test.com',
                Alias = 'tuser',
                Email = 'testuser' + uniqueName + '@test.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'TestUser',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1].Id,
                TimeZoneSidKey = 'America/Los_Angeles',
                ManagerId = manager.Id
            );
            insert testUser;
            
            User userNoManager = new User(
                Username = 'usernomgr' + uniqueName + '@test.com',
                Alias = 'nomgr',
                Email = 'usernomgr' + uniqueName + '@test.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'UserNoManager',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1].Id,
                TimeZoneSidKey = 'America/Los_Angeles'
            );
            insert userNoManager;
        }
        
        List<User> users = [SELECT Id FROM User WHERE LastName IN ('TestUser', 'UserNoManager', 'TestManager')];
        
        Sample_Demo__c sample1 = new Sample_Demo__c(
            Name = 'Test Sample 1',
            OwnerId = users[1].Id,
            Sample_Asignee__c = 'Sales',
            Ship_To__Street__s = '123 Test St',
            Ship_To__City__s = 'Test City',
            Ship_To__StateCode__s = 'CA',
            Ship_To__PostalCode__s = '12345',
            Ship_To__CountryCode__s = 'US'
        );
        
        Sample_Demo__c sample2 = new Sample_Demo__c(
            Name = 'Test Sample 2',
            OwnerId = users[2].Id,
            Sample_Asignee__c = 'CTS',
            CTS_Assignee__c = users[0].Id,
            Ship_To__Street__s = '456 Test Ave',
            Ship_To__City__s = 'Test City 2'
        );
        
        insert new List<Sample_Demo__c>{sample1, sample2};
    }
    
    @isTest
    static void testSubmitApprovalSuccess() {
        Sample_Demo__c sample = [SELECT Id FROM Sample_Demo__c WHERE Name = 'Test Sample 1' LIMIT 1];
        
        Test.startTest();
        String result = sampleApprovalController.submitApproval(sample.Id);
        Test.stopTest();
    }
    
    @isTest
    static void testSubmitApprovalNoManager() {
        Sample_Demo__c sample = [SELECT Id FROM Sample_Demo__c WHERE Name = 'Test Sample 2' LIMIT 1];
        
        Test.startTest();
        String result = sampleApprovalController.submitApproval(sample.Id);
        Test.stopTest();
    }
    
    @isTest
    static void testSubmitApprovalValidation() {
        Test.startTest();
        String result1 = sampleApprovalController.submitApproval(null);
        String result2 = sampleApprovalController.submitApproval('');
        Test.stopTest();
    }
    
    @isTest
    static void testUpdateSampleCTSAccepted() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'TestUser' LIMIT 1];
        
        List<Sample_Demo__c> existingSamples = new List<Sample_Demo__c>();
        for(Integer i = 0; i < 3; i++) {
            existingSamples.add(new Sample_Demo__c(
                Name = 'Existing Sample ' + i,
                Sample_Asignee__c = 'CTS',
                CTS_Assigned__c = true,
                CTS_Assignment_Date__c = System.today(),
                CTS_Assignee__c = testUser.Id,
                Ship_To__PostalCode__s = '11111'
            ));
        }
        insert existingSamples;
        
        Sample_Demo__c sample = [SELECT Id, Logistic_Approval__c, Sample_Asignee__c FROM Sample_Demo__c WHERE Name = 'Test Sample 2' LIMIT 1];
        sample.Logistic_Approval__c = 'Accepted';
        sample.Sample_Asignee__c = 'CTS';
        
        Test.startTest();
        String result = sampleApprovalController.updateSample(sample);
        Test.stopTest();
    }
    
    @isTest
    static void testUpdateSampleSalesRejected() {
        Sample_Demo__c sample = [SELECT Id, Logistic_Approval__c, Sample_Asignee__c FROM Sample_Demo__c WHERE Name = 'Test Sample 1' LIMIT 1];
        sample.Logistic_Approval__c = 'Rejected';
        sample.Logistic_Rejection_Reason__c = 'Test Reason';
        sample.Sample_Asignee__c = 'Sales';
        
        Test.startTest();
        String result = sampleApprovalController.updateSample(sample);
        Test.stopTest();
    }
    
    @isTest
    static void testUpdateSampleWithNull() {
        Test.startTest();
        String result = sampleApprovalController.updateSample(null);
        Test.stopTest();
    }
}