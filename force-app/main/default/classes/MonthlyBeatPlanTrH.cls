public class MonthlyBeatPlanTrH {
    
    public static void createWBPRecords(List<Monthly_Beat_Plan__c> newMonthlyPlans){
        List<Weekly_Beat_Plan__c> weeklyPlansToInsert = new List<Weekly_Beat_Plan__c>();
        List<String> dayNames = new List<String>{'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'};

        for (Monthly_Beat_Plan__c mbp : newMonthlyPlans) {
            if (mbp.Start_Date__c == null || mbp.End_Date__c == null || mbp.Start_Date__c > mbp.End_Date__c) {
                continue;
            }

            Date monthStart = mbp.Start_Date__c;
            Date monthEnd = mbp.End_Date__c;

            Integer startDayOfWeek = monthStart.toStartOfWeek().daysBetween(monthStart); // 0 = Sunday, 6 = Saturday
            Date firstWeekEnd = monthStart.addDays(6 - startDayOfWeek); // go to next Saturday

            if (firstWeekEnd > monthEnd) {
                firstWeekEnd = monthEnd;
            }

            Integer weekNumber = 1;

            Weekly_Beat_Plan__c firstWeek = new Weekly_Beat_Plan__c();
            firstWeek.Start_Day_of_Week__c = monthStart;
            firstWeek.End_Day_of_Week__c = firstWeekEnd;
            firstWeek.Week_Number__c = weekNumber;
            firstWeek.Monthly_Beat_Plan__c = mbp.Id;

            weeklyPlansToInsert.add(firstWeek);
            weekNumber++;

            Date nextWeekStart = firstWeekEnd.addDays(1);

            while (nextWeekStart <= monthEnd) {
                Date nextWeekEnd = nextWeekStart.addDays(6);
                if (nextWeekEnd > monthEnd) {
                    nextWeekEnd = monthEnd;
                }

                Weekly_Beat_Plan__c wbp = new Weekly_Beat_Plan__c();
                wbp.Start_Day_of_Week__c = nextWeekStart;
                wbp.End_Day_of_Week__c = nextWeekEnd;
                wbp.Week_Number__c = weekNumber;
                wbp.Monthly_Beat_Plan__c = mbp.Id;

                weeklyPlansToInsert.add(wbp);

                weekNumber++;
                nextWeekStart = nextWeekEnd.addDays(1);
            }
        }

        if (!weeklyPlansToInsert.isEmpty()) {
            insert weeklyPlansToInsert;
        }
    }

}