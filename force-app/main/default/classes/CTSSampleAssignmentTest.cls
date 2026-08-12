@isTest
public class CTSSampleAssignmentTest {
    @isTest
    static void testAssignJourneyOwnerBasisPincode() {
        // Create test user (user context for System.runAs)
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User testUser = new User(
          Username='testuser@cts.com.test',
          LastName='Test',
          Email='testuser@cts.com',
          Alias='tuser',
          TimeZoneSidKey='Asia/Kolkata',
          LocaleSidKey='en_US',
          EmailEncodingKey='UTF-8',
          ProfileId=p.Id,
          LanguageLocaleKey='en_US'
        );
        insert testUser;

        Territory2Model tModel;
        Territory2Type tType;
        Territory2 t2;
        UserTerritory2Association uta;

        // All setup object operations run as testUser
        System.runAs(testUser) {
            tModel = new Territory2Model(Name = 'Test Territory Model',DeveloperName='dcgf');
            insert tModel;

            tType = [SELECT Id FROM Territory2Type LIMIT 1];
            t2 = new Territory2(
                Name='TestTerritoryZone',
                DeveloperName='TestZone',
                Territory2ModelId = tModel.Id,
                Territory2TypeId = tType.Id
            );
            insert t2;

            uta = new UserTerritory2Association(
                UserId = testUser.Id,
                Territory2Id = t2.Id
            );
            insert uta;
        }

        // Non-setup objects: Territory_Pincode_Mapping__c, Sample_Demo__c etc.
        Territory_Pincode_Mapping__c mapping = new Territory_Pincode_Mapping__c(
            Pincode__c = '123456',
            Territory_Zone_Name__c = 'TestZone',
            Business_Unit__c = 'CTS'
        );
        insert mapping;

        Sample_Demo__c sample = new Sample_Demo__c(
            Ship_To__PostalCode__s = '123456'
        );
        insert sample;

        CTSSampleAssignment.assignJourneyOwnerBasisPincode(new List<Sample_Demo__c>{sample});

        Sample_Demo__c updatedSample = [SELECT CTS_Assigned__c, CTS_Assignee__c FROM Sample_Demo__c WHERE Id = :sample.Id];
        System.assertEquals(true, updatedSample.CTS_Assigned__c);
        System.assertEquals(testUser.Id, updatedSample.CTS_Assignee__c);
    }
}