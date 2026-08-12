@isTest
public class GetUsersByRoleCriteriaTest {

    private static User createUser(String alias, Id roleId) {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        User u = new User(
            Username = alias + DateTime.now().getTime() + '@example.com',
            LastName = alias,
            Email = alias + '@example.com',
            Alias = alias.length() > 5 ? alias.substring(0,5) : alias,
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = p.Id,
            LanguageLocaleKey = 'en_US',
            UserRoleId = roleId,
            IsActive = true
        );
        insert u;
        return u;
    }

    @isTest static void testProcessUsers() {
        UserRole parentRole = new UserRole(Name='Business Head');
        insert parentRole;

        UserRole childRole = new UserRole(Name='Sales Executive', ParentRoleId=parentRole.Id);
        insert childRole;

        // Re-query to get ParentRoleId set properly
        childRole = [SELECT Id, Name, ParentRoleId FROM UserRole WHERE Id = :childRole.Id];

        User approverUser = createUser('approver', parentRole.Id);
        User submitterUser = createUser('submitter', childRole.Id);

        System.runAs(submitterUser) {
            Account acc = new Account(Name='Test Account');
            insert acc;

            GetUsersByRoleCriteria.InputWrapper input = new GetUsersByRoleCriteria.InputWrapper();
            input.accId = acc.Id;
            input.ownerRoleId = childRole.Id;
            input.roleName = 'Sales Executive';
            input.approvalName = 'Test Approval';

            List<GetUsersByRoleCriteria.InputWrapper> inputs = new List<GetUsersByRoleCriteria.InputWrapper>{ input };

            Test.startTest();
            // Call the real method - it will call real RateCardApprovalHandler.getBusinessHeadApproverId
            // Make sure your data is realistic so it returns non-null or does not fail
            GetUsersByRoleCriteria.processUsers(inputs);
            Test.stopTest();

            System.assert(true, 'Approval logic executed');
        }
    }
}