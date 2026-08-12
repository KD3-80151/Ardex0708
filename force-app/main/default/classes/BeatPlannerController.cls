public class BeatPlannerController {

    @AuraEnabled
    public static void submitForApproval(Id monthlyBeatPlanId) {
        try {
            Monthly_Beat_Plan__c plan = [
                SELECT Id, Name, Approval_Status__c, Start_Date__c, End_Date__c,
                       Sales_User__c, Sales_User__r.Name, Month__c, Year__c
                FROM Monthly_Beat_Plan__c
                WHERE Id = :monthlyBeatPlanId
                LIMIT 1
            ];

            Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
            req.setObjectId(plan.Id);
            req.setProcessDefinitionNameOrId('Monthly_Beat_Plan_Visits_Approval');
            req.setSubmitterId(UserInfo.getUserId());
            req.setSkipEntryCriteria(false);

            Approval.ProcessResult result = Approval.process(req);

            if (result.isSuccess()) {
                System.debug('Approval process started. Instance Id: ' + result.getInstanceId());

                // Find out who the approval process actually assigned as approver
                List<ProcessInstanceWorkitem> workItems = [
                    SELECT Id, ActorId, Actor.Name, Actor.Email
                    FROM ProcessInstanceWorkitem
                    WHERE ProcessInstanceId = :result.getInstanceId()
                ];

                if (!workItems.isEmpty()) {
                    sendApprovalEmail(plan, workItems[0].ActorId, 'Monthly_Beat_Plan_Visits_Approval');
                } else {
                    System.debug('No pending work item found to notify.');
                }
            }
        } catch (Exception e) {
            throw new AuraHandledException('Error submitting for approval: ' + e.getMessage());
        }
    }

    public static void sendApprovalEmail(Monthly_Beat_Plan__c plan, Id approverId, String processName) {
        try {
            OrgWideEmailAddress[] oweaList = [
                SELECT Id
                FROM OrgWideEmailAddress
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];

            if (oweaList.isEmpty()) {
                System.debug('No OrgWideEmailAddress found.');
                return;
            }

            EmailTemplate tmpl = [
                SELECT Id, HtmlValue
                FROM EmailTemplate
                WHERE DeveloperName = 'Monthly_Beat_Plan_Approval'   // <-- update to your actual template API name
                LIMIT 1
            ];

            User approver = [
                SELECT Id, Name, Email
                FROM User
                WHERE Id = :approverId
                LIMIT 1
            ];

            String body = tmpl.HtmlValue;

            body = body.replace('{!User.Name}', approver.Name);
            body = body.replace('{!Plan.Name}', plan.Name);
            body = body.replace('{!Plan.StartDate}', plan.Start_Date__c != null ? plan.Start_Date__c.format() : '');
            body = body.replace('{!Plan.EndDate}', plan.End_Date__c != null ? plan.End_Date__c.format() : '');
            body = body.replace('{!Plan.SalesUser}', plan.Sales_User__r != null ? plan.Sales_User__r.Name : '');
            body = body.replace('{!Plan.Month}', plan.Month__c != null ? String.valueOf(plan.Month__c) : '');
            body = body.replace('{!Plan.Year}', plan.Year__c != null ? String.valueOf(plan.Year__c) : '');

            String vfBaseUrl = System.Label.Approval_Site_Base_Url + '/ApprovalCommentPage';
            String approveUrl = vfBaseUrl + '?id=' + plan.Id + '&action=Approve' + '&status=' + EncodingUtil.urlEncode(processName, 'UTF-8');
            String rejectUrl  = vfBaseUrl + '?id=' + plan.Id + '&action=Reject' + '&status=' + EncodingUtil.urlEncode(processName, 'UTF-8');
            String viewUrl    = System.URL.getOrgDomainUrl().toExternalForm() + '/lightning/r/Monthly_Beat_Plan__c/' + plan.Id + '/view';

            body = body.replace('{!ApproveUrl}', approveUrl);
            body = body.replace('{!RejectUrl}', rejectUrl);
            body = body.replace('{!ViewUrl}', viewUrl);

            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setToAddresses(new String[] { approver.Email });
            mail.setSubject('Approval Needed: Monthly Beat Plan ' + plan.Name);
            mail.setOrgWideEmailAddressId(oweaList[0].Id);
            mail.setHtmlBody(body);
            mail.setWhatId(plan.Id);
            mail.setSaveAsActivity(false);   // must be false — recipient is a User

            Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
            System.debug('Monthly Beat Plan approval email sent to ' + approver.Email);

            // Manually log as an activity since saveAsActivity(true) isn't allowed for User recipients
            Task logTask = new Task(
                WhatId = plan.Id,
                Subject = 'Approval email sent to ' + approver.Name,
                Status = 'Completed',
                ActivityDate = Date.today(),
                Description = 'Monthly Beat Plan approval notification sent to: ' + approver.Email
            );
            insert logTask;

        } catch (Exception e) {
            System.debug('@@@Exception in sendApprovalEmail: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static void deleteVisit(String visitId){
        try {
            delete [select id from Visit__c where Id =: visitId];
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled
    public static List<Visit__c> createVisit(Visit__c visitRec, String monthlyBeatPlanId, String rolesAndKpiId){
        try {
            System.debug('visitRec ===> ' + visitRec);
            System.debug('monthlyBeatPlanId ===> ' + monthlyBeatPlanId);
            System.debug('rolesAndKpiId ===> ' + rolesAndKpiId);
            if(visitRec != null && visitRec.Visit_Date_Time__c != null && monthlyBeatPlanId != null){
                List<Weekly_Beat_Plan__c> weekList = [SELECT Id,Name,Week_Format__c FROM Weekly_Beat_Plan__c WHERE Monthly_Beat_Plan__c =: monthlyBeatPlanId AND Start_Day_of_Week__c <=: Date.valueOf(visitRec.Visit_Date_Time__c) AND End_Day_of_Week__c >=: Date.valueOf(visitRec.Visit_Date_Time__c) LIMIT 1];
                List<KPI_Target__c> kpiTargetList = [SELECT Id,Name from KPI_Target__c WHERE Monthly_Beat_Plan__c =: monthlyBeatPlanId AND Roles_And_Kpi__c =: rolesAndKpiId LIMIT 1];
                if(!weekList.isEmpty() && !kpiTargetList.isEmpty()){
                    visitRec.Weekly_Beat_Plan__c = weekList[0].Id;
                    visitRec.Sales_User__c = UserInfo.getUserId();
                    visitRec.KPI_Target__c = kpiTargetList[0].Id;
                    insert visitRec;
                    System.debug('visitRec ===> ' + visitRec);
                    if(visitRec.Id != null){
                        List<Visit__c> visitList = [SELECT Id,Visit_Status__c,KPI_Target__r.Roles_and_KPI__r.Name,Month__c,Year__c,Visit_Date_Time__c,Route__r.Name,Sales_User__r.Name,Visit_Description__c,Visit_Duration__c,Weekly_Beat_Plan__r.Week_Format__c,Account__r.Name,Lead__r.LastName,Lead__r.FirstName from Visit__c WHERE Id = :visitRec.Id ];
                        System.debug('visitList ===> ' + visitList);
                        return visitList.isEmpty() ? new List<Visit__c>() : visitList;
                    }
                }
            }
            return null;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static String fetchRelatedAccAndLeads(String selectedRoute) {
        try {
            if(selectedRoute != null){
                System.debug('selectedRoute ===> ' + selectedRoute);
                List<Account> accList = [SELECT Id, Name FROM Account WHERE Route__c =: selectedRoute ];
                List<Lead> leadList = [SELECT Id, Name,FirstName,LastName FROM Lead WHERE IsConverted = false and Route__c =: selectedRoute];
                List<Route__c> routeList = [SELECT Id, Name FROM Route__c WHERE Id =: selectedRoute LIMIT 1];
                String data = JSON.serialize(new Map<String, List<SObject>>{
                    'accList' => accList.isEmpty() ? new List<Account>() : accList,
                    'leadList' => leadList.isEmpty() ? new List<Lead>() : leadList,
                    'routeList' => routeList.isEmpty() ? new List<Route__c>() : routeList
                });
                System.debug('data ===> ' + data);
                return data;
            }
            return null;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
    
    @AuraEnabled(cacheable=false)
    public static beatPlanWrapper fetchBeatPlanData(String selectedMonth){
        try {
            System.debug('selectedMonth ===> ' + selectedMonth);
            if(selectedMonth != null){
                String[] parts = selectedMonth.split('-');
                String beatYear = parts[0].trim();
                String beatMonth = String.valueOf(Integer.valueOf(parts[1].trim())); 
                System.debug('month ===> ' + beatMonth + ' year ===> ' + beatYear);
        
                List<Monthly_Beat_Plan__c> beatPlanList = [SELECT Id,Name,Approval_Status__c,Month__c,Year__c,Sales_User__c,Sales_User__r.Name,CreatedDate ,(SELECT Id,Name,Week_Format__c from Weekly_Beat_Plans__r), (SELECT Id,Name,Target_Count__c,Sales_User__c,Roles_and_KPI__r.Name,Roles_and_KPI__c,Achieved_Count__c from KPI_Targets__r) FROM Monthly_Beat_Plan__c WHERE Month__c =: beatMonth AND Year__c =: beatYear LIMIT 1];
                if(beatPlanList.isEmpty()){
                    return null;
                }
                System.debug('beatPlanList ===> ' + beatPlanList);
                List<Visit__c> visitList = [SELECT Id,Name,Approval_Status__c,Visit_Status__c,Month__c,Year__c,Visit_Date_Time__c,Route__r.Name,Visit_Type__c,Sales_User__r.Name,Visit_Description__c,Visit_Duration__c,Weekly_Beat_Plan__r.Week_Format__c,Account__r.Name,Lead__r.LastName,Project__r.Name,Opportunity__r.Name,Case__r.Account.Name,Case__r.CaseNumber, Sample_Demo__r.Name from Visit__c WHERE Month__c = :beatMonth AND Year__c = :beatYear AND OwnerId = :UserInfo.getUserId() ];
                System.debug('visitList ===> ' + visitList);
                beatPlanWrapper wrp = new beatPlanWrapper();
                wrp.beatPlanName    = ' Beat_Plan - ' + beatPlanList[0].Name + ' - ' + (beatPlanList[0].Sales_User__r.Name != null ? beatPlanList[0].Sales_User__r.Name : '');
                wrp.approvalStatus  = beatPlanList[0].Approval_Status__c != null ? beatPlanList[0].Approval_Status__c : '';
                wrp.beatPlan        = beatPlanList[0];
                wrp.kpiList         = beatPlanList[0].KPI_Targets__r.isEmpty() ? new List<KPI_Target__c>() : beatPlanList[0].KPI_Targets__r;
                wrp.weeklyBeatData  = beatPlanList[0].Weekly_Beat_Plans__r.isEmpty() ? new List<Weekly_Beat_Plan__c>() : beatPlanList[0].Weekly_Beat_Plans__r;
                wrp.visitList       = visitList.isEmpty() ? new List<Visit__c>() : visitList;
                System.debug('wrp ===> ' + wrp);
                // String data = '{ "beatPlanName": "Aug - Travel_Record - 1234 - Ajeet Kumar", "siteVisitTotal": "45", "cpVisitTotal": "50", "newPartnerTotal": "40", "otherKPITotal": "30", "approvalStatus": "Pending", "beatPlanId": "1234","kpiList": [ { "label": "Site Visit", "value": "11" }, { "label": "CP Visit", "value": "23" }, { "label": "New Partner", "value": "5" } ], "beatData": [ { "slNo": "1", "weekName": "Week 1 (1 Apr - 5 Apr)", "siteVisit": "11", "cpVisit": "12", "otherKPI": "6" }, { "slNo": "2", "weekName": "Week 2 (6 Apr - 12 Apr)", "siteVisit": "10", "newPartner": "10", "otherKPI": "7" }, { "slNo": "3", "weekName": "Week 3 (13 Apr - 19 Apr)", "siteVisit": "12" }, { "slNo": "4", "weekName": "Week 4 (20 Apr - 26 Apr)", "siteVisit": "9", "cpVisit": "11", "newPartner": "7", "otherKPI": "5" }, { "slNo": "5", "weekName": "Week 5 (27 Apr - 30 Apr)", "siteVisit": "3", "cpVisit": "0", "newPartner": "6", "otherKPI": "4" } ] }';
                return wrp;
            }
            return null;
        } catch (Exception e) {
            System.debug('Error ===> ' + e.getLineNumber() + e.getMessage());
            return null;
        }
    }

    public class beatPlanWrapper{
        @AuraEnabled public String beatPlanName {get; set;}
        @AuraEnabled public String approvalStatus {get; set;}
        @AuraEnabled public Monthly_Beat_Plan__c beatPlan {get; set;}
        @AuraEnabled public List<KPI_Target__c> kpiList {get; set;}
        @AuraEnabled public List<Weekly_Beat_Plan__c> weeklyBeatData {get; set;}
        @AuraEnabled public List<Visit__c> visitList {get; set;}
    }
    
    @AuraEnabled(cacheable=true)
    public static List<Roles_and_KPI__c> getKpiList() {
        try {
            List<Roles_and_KPI__c> roleKPI = [SELECT Id, Name FROM Roles_and_KPI__c];
            return roleKPI.isEmpty() ? new List<Roles_and_KPI__c>() : roleKPI;
        } catch (Exception e) {
            throw new AuraHandledException('Error occurred while fetching KPI list: ' + e.getLineNumber() + e.getMessage());
        }
    }

    @AuraEnabled
    public static List<Object> createNewKpis(List<KPI_Target__c> kpiList, Monthly_Beat_Plan__c beatPlan) {
        System.debug('kpiList ===> ' + kpiList);
        System.debug('beatPlan ===> ' + beatPlan);
        System.debug('UserInfo.getUserId() ===> ' + UserInfo.getUserId());
        try {
            if(beatPlan != null){
                insert beatPlan;
                if(beatPlan.Id != null){
                    for(KPI_Target__c kpi : kpiList){
                        if(kpi.Target_Count__c > 0 && kpi.Target_Count__c != null){
                            kpi.Monthly_Beat_Plan__c = beatPlan.Id;
                            kpi.Sales_User__c = UserInfo.getUserId();
                        }
                    }
                    insert kpiList;
                    System.debug('kpiList ===> ' + kpiList);
                    List<Monthly_Beat_Plan__c> beatPlanList = [SELECT Id,Name,Month__c,Approval_Status__c,Year__c,Sales_User__c,Sales_User__r.Name,CreatedDate ,(SELECT Id,Name,Week_Format__c from Weekly_Beat_Plans__r), (SELECT Id,Name,Target_Count__c,Sales_User__c,Roles_and_KPI__r.Name,Roles_and_KPI__c,Achieved_Count__c from KPI_Targets__r) FROM Monthly_Beat_Plan__c WHERE Id =: beatPlan.Id LIMIT 1];
                    return beatPlanList;
                }
            }
            return null;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
}