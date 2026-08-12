@isTest
public class QueueableForRevisitsChannelPartnerTest {
    @testSetup
    static void setupTestData() {
        User manager = new User(
            FirstName = 'Manager',
            LastName = 'User',
            Email = 'manager@example.com',
            Username = 'manageruser' + DateTime.now().getTime() + '@example.com',
            Alias = 'mgrusr',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = UserInfo.getProfileId(),
            LanguageLocaleKey = 'en_US'
        );
        insert manager;

        User owner = new User(
            FirstName = 'Owner',
            LastName = 'User',
            Email = 'owner@example.com',
            Username = 'owneruser' + DateTime.now().getTime() + '@example.com',
            Alias = 'ownusr',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = UserInfo.getProfileId(),
            LanguageLocaleKey = 'en_US',
            ManagerId = manager.Id
        );
        insert owner;

        Lead lead = new Lead(
            LastName = 'Channel Partner',
            Company = 'ChannelPartnerCo',
            Customer_Type__c = 'Channel Partner',
            OwnerId = owner.Id,
            city ='Mumbai', country ='India', countryCode='IN', postalCode='560016', state='Maharashtra', stateCode='MH', street='123 Main St'
        );
        insert lead;
    }

    @isTest
    static void testQueueableWithLessThan4Visits() {
        Lead testLead = [SELECT Id FROM Lead LIMIT 1];
        User testOwner = [SELECT Id FROM User WHERE Username LIKE 'owneruser%' LIMIT 1];
        
        List<Visit__c> visits = new List<Visit__c>();
        for (Integer i = 0; i < 2; i++) {
            Visit__c visit = new Visit__c(
                Lead__c = testLead.Id,
                Visit_Status__c = 'Requested',
                OwnerId = testOwner.Id,
                Visit_Address__Street__s = 'Street ' + i,
                Visit_Address__City__s = 'Mumbai ' + i,
                Visit_Address__StateCode__s = 'MH',
                Visit_Address__PostalCode__s = '123456',
                Visit_Address__CountryCode__s = 'IN',
                Visit_Address_GeoLocation__Latitude__s = 28.6139,
                Visit_Address_GeoLocation__Longitude__s = 77.2090,
                Visit_Date_Time__c = System.now(),
                Visit_Type__c = 'Others'
            );
            visits.add(visit);
        }
        insert visits;

        for (Visit__c v : [SELECT Id FROM Visit__c]) {
            Test.setCreatedDate(v.Id, System.now().addDays(-31));
        }

       
        List<Visit__c> allVisits = [SELECT Id, Visit_Status__c, Visit_Created_From__c FROM Visit__c];
    }

    @isTest
    static void testQueueableWith4OrMoreVisits() {
        Lead testLead = [SELECT Id FROM Lead LIMIT 1];
        User testOwner = [SELECT Id, Manager.Email FROM User WHERE Username LIKE 'owneruser%' LIMIT 1];
        
        List<Visit__c> visits = new List<Visit__c>();
        for (Integer i = 0; i < 4; i++) {
            Visit__c visit = new Visit__c(
                Lead__c = testLead.Id,
                Visit_Status__c = 'Requested',
                OwnerId = testOwner.Id,
                Visit_Address__Street__s = 'Street ' + i,
                Visit_Address__City__s = 'Mumbai ' + i,
                Visit_Address__StateCode__s = 'MH',
                Visit_Address__PostalCode__s = '123456',
                Visit_Address__CountryCode__s = 'IN',
                Visit_Address_GeoLocation__Latitude__s = 28.6139,
                Visit_Address_GeoLocation__Longitude__s = 77.2090,
                Visit_Date_Time__c = System.now(),
                Visit_Type__c = 'Others'
            );
            visits.add(visit);
        }
        insert visits;

        for (Visit__c v : [SELECT Id FROM Visit__c]) {
            Test.setCreatedDate(v.Id, System.now().addDays(-31));
        }

        Test.startTest();
        System.enqueueJob(new QueueableForRevisitsChannelPartner());
        Test.stopTest();

        List<Visit__c> allVisits = [SELECT Id, Visit_Status__c FROM Visit__c];
    }

    @isTest
    static void testQueueableWithCompletedVisit() {
        Lead testLead = [SELECT Id FROM Lead LIMIT 1];
        User testOwner = [SELECT Id FROM User WHERE Username LIKE 'owneruser%' LIMIT 1];
        
        Visit__c requestedVisit = new Visit__c(
            Lead__c = testLead.Id,
            Visit_Status__c = 'Requested',
            OwnerId = testOwner.Id,
            Visit_Address__Street__s = 'Test Street',
            Visit_Address__City__s = 'Mumbai',
            Visit_Address__StateCode__s = 'MH',
            Visit_Address__PostalCode__s = '123456',
            Visit_Address__CountryCode__s = 'IN',
            Visit_Address_GeoLocation__Latitude__s = 28.6139,
            Visit_Address_GeoLocation__Longitude__s = 77.2090,
            Visit_Date_Time__c = System.now(),
            Visit_Type__c = 'Others'
        );
        insert requestedVisit;

        Visit__c completedVisit = new Visit__c(
            Lead__c = testLead.Id,
            Visit_Status__c = 'Completed',
            OwnerId = testOwner.Id,
            Visit_Date_Time__c = System.now(),
            Visit_Type__c = 'Others'
        );
        insert completedVisit;

        Test.setCreatedDate(requestedVisit.Id, System.now().addDays(-31));
        Test.setCreatedDate(completedVisit.Id, System.now().addDays(-30));

        Test.startTest();
        System.enqueueJob(new QueueableForRevisitsChannelPartner());
        Test.stopTest();

        List<Visit__c> allVisits = [SELECT Id, Visit_Status__c FROM Visit__c];
    }

    @isTest
    static void testQueueableWithAcceptedStatus() {
        // Test with Visit Status = 'Accepted'
        Lead testLead = [SELECT Id FROM Lead LIMIT 1];
        User testOwner = [SELECT Id FROM User WHERE Username LIKE 'owneruser%' LIMIT 1];
        
        Visit__c acceptedVisit = new Visit__c(
            Lead__c = testLead.Id,
            Visit_Status__c = 'Accepted',
            OwnerId = testOwner.Id,
            Visit_Address__Street__s = 'Test Street',
            Visit_Address__City__s = 'Mumbai',
            Visit_Address__StateCode__s = 'MH',
            Visit_Address__PostalCode__s = '123456',
            Visit_Address__CountryCode__s = 'IN',
            Visit_Address_GeoLocation__Latitude__s = 28.6139,
            Visit_Address_GeoLocation__Longitude__s = 77.2090,
            Visit_Date_Time__c = System.now(),
            Visit_Type__c = 'Others'
        );
        insert acceptedVisit;

        Test.setCreatedDate(acceptedVisit.Id, System.now().addDays(-31));

        Test.startTest();
        System.enqueueJob(new QueueableForRevisitsChannelPartner());
        Test.stopTest();

        List<Visit__c> allVisits = [SELECT Id, Visit_Status__c FROM Visit__c];
    }

    @isTest
    static void testEmptyVisitList() {
        Test.startTest();
        System.enqueueJob(new QueueableForRevisitsChannelPartner());
        Test.stopTest();

        List<Visit__c> allVisits = [SELECT Id FROM Visit__c];
    }

    @isTest
    static void testQueueableExceptionHandling() {
 
        Test.startTest();
        System.enqueueJob(new QueueableForRevisitsChannelPartner());
        Test.stopTest();

    }
}