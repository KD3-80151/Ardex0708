trigger triggerOnProject on Project__c (after insert, after update, before insert, before update) {
    
    if (Trigger.isAfter && Trigger.isInsert){
        projectHandler.afterInsert(Trigger.new);
    }
    
    if (Trigger.isAfter && (Trigger.isInsert || Trigger.isUpdate)) {
        Set<Id> projectIds = new Set<Id>();
        for (Project__c proj : Trigger.new) {
            Project__c oldP = Trigger.isUpdate ? Trigger.oldMap.get(proj.Id) : null;
            Boolean addressChangedOrPresent = oldP == null || (
                proj.Project_Location__Street__s != oldP.Project_Location__Street__s ||
                proj.Project_Location__City__s  != oldP.Project_Location__City__s ||
                proj.Project_Location__StateCode__s != oldP.Project_Location__StateCode__s ||
                proj.Project_Location__PostalCode__s != oldP.Project_Location__PostalCode__s ||
                proj.Project_Location__CountryCode__s != oldP.Project_Location__CountryCode__s
            );
            if (addressChangedOrPresent) {
                system.debug('projectIds ===> ' + projectIds);
                projectIds.add(proj.Id);
            }
        }
        if (!projectIds.isEmpty()) {
            System.enqueueJob(new queueableToUpdateGeoLocation(new List<Id>(projectIds), 'Project__c'));
        }
    }
}