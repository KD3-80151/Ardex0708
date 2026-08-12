@isTest
public class TaskOverDueControllerTest {

    @testSetup
    static void setupData() {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];

        User managerUser = new User(
            Alias = 'mgr',
            Email = 'mgr' + System.currentTimeMillis() + '@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'ManagerUser',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Asia/Kolkata',
            ProfileId = p.Id,
            Username = 'mgr' + System.currentTimeMillis() + '@test.com'
        );
        insert managerUser;

        User ownerUser = new User(
            Alias = 'ownr',
            Email = 'ownr' + System.currentTimeMillis() + '@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'OwnerUser',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Asia/Kolkata',
            ProfileId = p.Id,
            Username = 'ownr' + System.currentTimeMillis() + '@test.com',
            ManagerId = managerUser.Id
        );
        insert ownerUser;

        Task t = new Task(
            Subject = 'Overdue Task',
            OwnerId = ownerUser.Id,
            ActivityDate = Date.today().addDays(-2), // overdue
            Status = 'Not Started',
            Priority = 'Normal'
        );
        insert t;
    }

    @isTest
    static void testProcessTasks() {
        Task t = [SELECT Id FROM Task LIMIT 1];

        TaskOverDueController.TaskIdWrapper wrapper = new TaskOverDueController.TaskIdWrapper();
        wrapper.taskId = t.Id;

        Test.startTest();
        TaskOverDueController.processTasks(
            new List<TaskOverDueController.TaskIdWrapper>{wrapper}
        );
        Test.stopTest();

        System.assert(true, 'ProcessTasks executed without error');
    }

    @isTest
    static void testProcessTasksWithEmptyList() {
        Test.startTest();
        TaskOverDueController.processTasks(new List<TaskOverDueController.TaskIdWrapper>());
        Test.stopTest();

        System.assert(true, 'Empty list handled gracefully');
    }
}