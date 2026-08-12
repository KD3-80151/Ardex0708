public class TaskOverDueController {


    public class TaskIdWrapper {
        @InvocableVariable(required=true)
        public Id taskId;
    }


    
    @InvocableMethod(label='Send Overdue Email and Notification')
    public static void processTasks(List<TaskIdWrapper> requestList) {
        Set<Id> taskIds = new Set<Id>();
        for (TaskIdWrapper t : requestList) {
            taskIds.add(t.taskId);
        }

        if (taskIds.isEmpty()) return;

        List<Task> tasks = [
            SELECT Id, Subject, OwnerId, WhatId, WhoId, Description, ActivityDate, CreatedDate 
            FROM Task 
            WHERE Id IN :taskIds
        ];

        sendEmailToManagers(tasks);
        sendCustomNotifications(tasks);
    }


    

    
    
    private static void sendEmailToManagers(List<Task> tasks) {
        if (tasks.isEmpty()) return;

        EmailTemplate template = [SELECT Id  FROM EmailTemplate WHERE DeveloperName = 'Task_Overdue_Notification' LIMIT 1];
        OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
        Set<Id> ownerIds = new Set<Id>();
        for (Task t : tasks) {
            if (t.OwnerId != null) {
                ownerIds.add(t.OwnerId);
            }
        }

        Map<Id, User> ownerToUserMap = new Map<Id, User>(
            [SELECT Id, ManagerId, Manager.Email 
            FROM User 
            WHERE Id IN :ownerIds]
        );

        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();

        for (Task t : tasks) {
            User owner = ownerToUserMap.get(t.OwnerId);

            if (owner != null && owner.ManagerId != null && owner.Manager.Email != null) {
                Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
                email.setTargetObjectId(owner.ManagerId);
                email.setTemplateId(template.Id);
                email.setOrgWideEmailAddressId(oweaList[0].Id);
                email.setWhatId(t.Id); 
                email.setSaveAsActivity(true);
                emails.add(email);
            }
        }

        if (!emails.isEmpty()) {
            Messaging.sendEmail(emails, false); 
        }
    }

    
    private static void sendCustomNotifications(List<Task> tasks) {
        if (tasks.isEmpty()) return;
    
        CustomNotificationType notificationType = [SELECT Id FROM CustomNotificationType  WHERE DeveloperName = 'Task_Reminder'  LIMIT 1];

        Set<Id> ownerIds = new Set<Id>();
        for (Task t : tasks) {
            if (t.OwnerId != null) {
                ownerIds.add(t.OwnerId);
            }
        }

        Map<Id, User> ownerMap = new Map<Id, User>(
            [SELECT Id, ManagerId FROM User WHERE Id IN :ownerIds]
        );

        Map<Id, List<Messaging.CustomNotification>> notificationsPerManager = new Map<Id, List<Messaging.CustomNotification>>();

        Id senderId = UserInfo.getUserId();

        for (Task t : tasks) {
            User owner = ownerMap.get(t.OwnerId);
            if (owner != null && owner.ManagerId != null) {
                Messaging.CustomNotification notif = new Messaging.CustomNotification();
                notif.setBody('Task "' + t.Subject + '" is due. Please take necessary action (Accept / Reject).');
                notif.setTitle('Task Due Reminder');
                notif.setNotificationTypeId(notificationType.Id);
                notif.setSenderId(senderId);
                notif.setTargetId(t.Id);

    
                if (!notificationsPerManager.containsKey(owner.ManagerId)) {
                    notificationsPerManager.put(owner.ManagerId, new List<Messaging.CustomNotification>());
                }
                notificationsPerManager.get(owner.ManagerId).add(notif);
            }
        }


        for (Id managerId : notificationsPerManager.keySet()) {
            for (Messaging.CustomNotification notif : notificationsPerManager.get(managerId)) {
                notif.send(new Set<String>{managerId}); 
            }
        }
    }

}