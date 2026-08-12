public without sharing class ManagerCaseAssignmentAcceptController {
    
    public static String Id {get;set;}
    public static String Status {get;set;}
    public static String message {get;set;}

    public ManagerCaseAssignmentAcceptController() {
        Id = ApexPages.currentPage().getParameters().get('Id');
        Status = ApexPages.currentPage().getParameters().get('Status');
    }

    public void updateCaseStatus() {
        try {
            // Only update when status = Accepted
            if(Status == 'Accepted') {
                
                List<Case> cases = [
                    SELECT Id, RecordType.DeveloperName, Visit_Date_Time__c 
                    FROM Case WHERE Id = :Id LIMIT 1
                ];

                if(!cases.isEmpty()) {
                    Case c = cases[0];
                    c.Status = 'Accepted';
                    c.Is_Accepted__c = true;
                    update c;
                }

                message = 'Thank You for Accepting the case';
            }
        } 
        catch(Exception e) {
            System.debug('Error: ' + e.getMessage());
            message = 'Failed to Update Case Status';
        }
    }
}