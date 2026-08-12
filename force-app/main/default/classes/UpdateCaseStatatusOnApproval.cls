public without sharing class UpdateCaseStatatusOnApproval {
    public static String Id{get;set;}
    public static String Status{get;set;}
    public static String message{set;get;}
    public UpdateCaseStatatusOnApproval() {
        Id = ApexPages.currentPage().getParameters().get('Id');
        Status = ApexPages.currentPage().getParameters().get('Status');
    }
    public void updateCaseStatus(){
        try{
            Case c = new Case(Id = Id, Status = Status);
            List<Case> cases=[SELECT Id,RecordType.DeveloperName,Visit_Date_Time__c FROM Case WHERE Id=:Id LIMIT 1 ];
            update c;
            // List<Visit__c> visitList = [SELECT Id,Name,Visit_Status__c,Case__c FROM Visit__c WHERE Case__c =:cases[0].Id ];
            // if(!visitList.isEmpty()){
            //     visitList[0].Visit_Status__c='Accepted';
            //     update visitList[0];
            // }
            if(Status=='Accepted'){
                message='Thank You for Accepting the case';
                if(!cases.isEmpty()){
                   /* if(cases[0].RecordTypeId !=null){
                        if(cases[0].RecordType.DeveloperName=='On_site_Sampling'){
                            visit.Visit_Type__c='Sampling';
                        }
                        else if(cases[0].RecordType.DeveloperName=='On_site_Testing'){
                            visit.Visit_Type__c='Testing';
                        }
                        else if(cases[0].RecordType.DeveloperName=='On_site_Training'){
                            visit.Visit_Type__c='Training';
                        }
                    }
                    visit.Visit_Date_Time__c=cases[0].Visit_Date_Time__c;
                    visit.Case__c =cases[0].Id;
                    insert visit;*/

					cases[0].Status = 'Accepted';
                    cases[0].Is_Accepted__c = true;
                    update cases;
                }
            }
            else if(Status=='Rejected'){
                message='Thanks for the response';
            }
        }catch(Exception e){
            System.debug('Error has Occured: '+e.getMessage()+' at Line: '+e.getLineNumber());
            message='Failed to Update Case Status ';
        }
    }
}