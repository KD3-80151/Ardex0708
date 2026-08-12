public class dayVisitPlanTriggerHandler {
    
    public static void beforeUpdate(List<Day_Visit_Plan__c> newList, Map<Id, Day_Visit_Plan__c> oldMap) {
        Set<Id> updatedPlanIds = new Set<Id>();
        for (Day_Visit_Plan__c newRec : newList) {
            Day_Visit_Plan__c oldRec = oldMap.get(newRec.Id);
            if (oldRec.End_Date__c != newRec.End_Date__c && newRec.End_Date__c != null) {
                updatedPlanIds.add(newRec.Id);
            }
        }
        if (!updatedPlanIds.isEmpty()) {
            Map<Id, List<Visit__c>> visitsByPlanId = new Map<Id, List<Visit__c>>();
            List<Visit__c> allVisits = [SELECT Id, Day_Visit_Plan__c, Travelled_Distance__c, Visit_Status__c, Check_Out_Time__c,
                                        Check_Out_Location__Latitude__s, Check_Out_Location__Longitude__s FROM Visit__c WHERE Day_Visit_Plan__c IN :updatedPlanIds ];
            for (Visit__c visit : allVisits) {
                if (!visitsByPlanId.containsKey(visit.Day_Visit_Plan__c)) {
                    visitsByPlanId.put(visit.Day_Visit_Plan__c, new List<Visit__c>());
                }
                visitsByPlanId.get(visit.Day_Visit_Plan__c).add(visit);
            }
            for (Day_Visit_Plan__c plan : newList) {
                if (updatedPlanIds.contains(plan.Id)) {
                    List<Visit__c> relatedVisits = visitsByPlanId.get(plan.Id);
                    Decimal totalDistance = 0;
                    Visit__c latestCompletedVisit = null;
                    if (relatedVisits != null) {
                        for (Visit__c visit : relatedVisits) {
                            if (visit.Travelled_Distance__c != null) {
                                totalDistance += visit.Travelled_Distance__c;
                                system.debug('totalDistance ====> ' + totalDistance);
                            }
                            if (visit.Visit_Status__c == 'Completed' && visit.Check_Out_Time__c != null) {
                                if (latestCompletedVisit == null || visit.Check_Out_Time__c > latestCompletedVisit.Check_Out_Time__c) {
                                    latestCompletedVisit = visit;
                                }
                            }
                        }
                    }
                    if (latestCompletedVisit != null &&
                        latestCompletedVisit.Check_Out_Location__Latitude__s != null &&
                        latestCompletedVisit.Check_Out_Location__Longitude__s != null &&
                        plan.End_Location__Latitude__s != null &&
                        plan.End_Location__Longitude__s != null) {
                            Decimal extraDistance = VisitTriggerHandler.calculateDistance(
                                latestCompletedVisit.Check_Out_Location__Latitude__s,
                                latestCompletedVisit.Check_Out_Location__Longitude__s,
                                plan.End_Location__Latitude__s,
                                plan.End_Location__Longitude__s
                            );
                            system.debug('extraDistance ====> ' + extraDistance);
                            totalDistance += extraDistance;
                            system.debug('totalDistance ====> ' + totalDistance);
                        }
                    
                    plan.Total_Distance_Travelled__c = totalDistance;
                    system.debug('totalDistance final ====> ' + totalDistance);
                    system.debug('final totalDistance ====> ' + plan.Total_Distance_Travelled__c);
                }
            }
        }
    }
}