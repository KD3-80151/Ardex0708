public with sharing class UserTriggerHandler {
     public static void afterInsert(List<User> userList) {
        List<Id> userIds = new List<Id>();
        for (User u : userList) {
            userIds.add(u.Id);
        }
        createAssignmentGroupMembers(userIds);
    }

    @future
    public static void createAssignmentGroupMembers(List<Id> userIds) {
        Map<Id, User> usersWithRoles = new Map<Id, User>([SELECT Id, UserRole.Name FROM User WHERE Id IN :userIds]);

        List<Assignment_Group__c> assGroupList = [SELECT Id FROM Assignment_Group__c WHERE Name = 'MarketingAssignment' LIMIT 1];
        Id assignmentGroupId = assGroupList.isEmpty() ? null : assGroupList[0].Id;
        if (assignmentGroupId == null) return;

        List<Assignment_Group_Member__c> lastAGM = [SELECT Assignment_Id__c FROM Assignment_Group_Member__c ORDER BY CreatedDate DESC LIMIT 1];
        Decimal lastAssignmentId = (lastAGM.isEmpty() || lastAGM[0].Assignment_Id__c == null)? 0 : lastAGM[0].Assignment_Id__c;

        List<Assignment_Group_Member__c> agmListToInsert = new List<Assignment_Group_Member__c>();

        for (User u : usersWithRoles.values()) {
            String roleName = (u.UserRole != null) ? u.UserRole.Name : null;

            if (roleName == 'Marketing Head' || roleName == 'Product Manager') {
                lastAssignmentId++;

                agmListToInsert.add(new Assignment_Group_Member__c(
                    Group_Member__c = u.Id,
                    Active__c = true,
                    Assignment_Group__c = assignmentGroupId,
                    Assignment_Id__c = lastAssignmentId
                ));
            }
        }

        if (!agmListToInsert.isEmpty()) {
            insert agmListToInsert;
        }
    }
}