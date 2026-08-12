@isTest
public class UserProfileUpdaterTest {
    
    @isTest
    static void testUpdateUserProfiles() {
        String randomSuffix = String.valueOf(Math.random()).substring(2, 8);
        
        UserRole role = new UserRole(
            Name = 'Sales Head',
            DeveloperName = 'SalesHead' + randomSuffix
        );
        insert role;
        
        Profile standardProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        
        String orgId = UserInfo.getOrganizationId();
        Integer randomInt = Integer.valueOf(Math.rint(Math.random()*1000000));
        
        User testUser = new User(
            Username = 'testuser' + randomInt + '@' + orgId + '.test',
            Alias = 'tuser',
            Email = 'testuser@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'TestUser',
            FirstName = 'Test',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = standardProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserRoleId = role.Id
        );
        
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert testUser;
        }
        
        Test.startTest();
        UserProfileUpdater.updateUserProfiles();
        Test.stopTest();
    }
}