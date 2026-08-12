public with sharing class TravelInsightsController {
    
    @AuraEnabled(cacheable=true)
    public static String fetchTravelInsights(String selectedMonth){
        // try {
            //     String data = '{"travelInsName":"Aug - Travel_Record - 1234 - Ajeet Kumar","createdDate":"2023-08-02","approvedBy":"Chandan Kumar","approvalStatus":"Pending","travelInsId":"1234","travelDetails":[{"slNo":"1","date":"2023-08-01","startTime":"07:00 am","endTime":"10:00 pm","distanceTravelled":"8908","editedDistance":"8900","zomRemarks":"Satisfaction","approvalStatus":"Not Initiated"},{"slNo":"2","date":"2023-08-02","startTime":"07:00 am","endTime":"09:00 pm","distanceTravelled":"7836","editedDistance":"7636","zomRemarks":"Satisfaction","approvalStatus":"Not Initiated"},{"slNo":"3","date":"2023-08-03","startTime":"07:00 am","endTime":"08:00 pm","distanceTravelled":"9087","editedDistance":"9187","zomRemarks":"Satisfaction","approvalStatus":"Not Initiated"},{"slNo":"4","date":"2023-08-04","startTime":"07:30 am","endTime":"08:30 pm","distanceTravelled":"8450","editedDistance":"8400","zomRemarks":"On Time","approvalStatus":"Approved"},{"slNo":"5","date":"2023-08-05","startTime":"06:45 am","endTime":"07:30 pm","distanceTravelled":"8123","editedDistance":"8100","zomRemarks":"Delayed","approvalStatus":"Under Approval"},{"slNo":"6","date":"2023-08-06","startTime":"08:00 am","endTime":"06:00 pm","distanceTravelled":"7654","editedDistance":"7650","zomRemarks":"Normal","approvalStatus":"Not Initiated"},{"slNo":"7","date":"2023-08-07","startTime":"07:15 am","endTime":"09:00 pm","distanceTravelled":"8999","editedDistance":"8950","zomRemarks":"Satisfied","approvalStatus":"Approved"},{"slNo":"8","date":"2023-08-08","startTime":"07:00 am","endTime":"08:00 pm","distanceTravelled":"9300","editedDistance":"9250","zomRemarks":"Smooth","approvalStatus":"Approved"}]}';
            //     return data;
        // } catch (Exception e) {
            //     throw new AuraHandledException('Error fetching travel insights: ' + e.getMessage());
        // }
        try {
            if(selectedMonth != null){
                String[] parts = selectedMonth.split('-');
                String beatYear = parts[0].trim();
                String beatMonth = String.valueOf(Integer.valueOf(parts[1].trim()));
                System.debug('month ===> ' + beatMonth + ' year ===> ' + beatYear);
                List<Day_Visit_Plan__c> visitPlans = [SELECT Start_Date__c, End_Date__c, Total_Distance__c,CreatedDate FROM Day_Visit_Plan__c WHERE Month__c = :beatMonth AND Year__c = :beatYear AND Start_Date__c != null AND End_Date__c != null AND OwnerId = :UserInfo.getUserId() ORDER BY CreatedDate ASC];
                System.debug('visitPlans====>'+visitPlans);
                String currentUserName = UserInfo.getName();
                List<Map<String, Object>> travelDetails = new List<Map<String, Object>>();
                for (Day_Visit_Plan__c plan : visitPlans) {
                    Map<String, Object> travelDetail = new Map<String, Object>();
                    travelDetail.put('slNo', travelDetails.size() + 1);
                    travelDetail.put('startDate', plan.Start_Date__c!=null?plan.Start_Date__c.format():'');
                    travelDetail.put('endDate', plan.End_Date__c!=null?plan.End_Date__c.format():'');
                    travelDetail.put('totalDistance', plan.Total_Distance__c!=null?plan.Total_Distance__c:0);
                    travelDetail.put('createdDate', plan.CreatedDate.format());
                    travelDetails.add(travelDetail);
                }
                System.debug('travelDetails====>'+travelDetails);
                
                Map<String, Object> response = new Map<String, Object>();
                response.put('travelInsName', 'Travel Record - ' + currentUserName);
                response.put('createdDate', Date.today().format());
                response.put('travelDetails', travelDetails);
                System.debug('response====>'+response);
                return JSON.serialize(response);
            }
            return null;
        }catch(Exception e){
            System.debug('Error at Line Number===>'+e.getLineNumber()+ + 'Error Message'+e.getMessage());
            Map<String, Object> errorResponse = new Map<String, Object>();
            errorResponse.put('error', 'Error fetching travel insights: ' + e.getMessage());
            return JSON.serialize(errorResponse);
        }
    }
}