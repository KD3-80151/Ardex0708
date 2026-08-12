public class InvoiceHandler {
    public static void updateAchievedAmount(Map<Id,Invoice__c> newInvoicesMap){
        if(newInvoicesMap.size()<=0){
            return;
        }
        System.debug('newInvoicesMap--->'+newInvoicesMap);
        List<Invoice__c> invList = [SELECT Id,Name,CreatedDate,Order__r.Opportunity.Division_Code__c,Order__r.Opportunity.OwnerId,Amount__c 
                                    FROM Invoice__c  
                                    WHERE Order__r.OpportunityId !=null AND Order__r.Opportunity.Division_Code__c !=null AND Amount__c!=null AND Id IN :newInvoicesMap.keySet() ORDER BY CreatedDate DESC];
        System.debug('invList--->'+invList);
        if(invList.isEmpty()){
            return;
        }
        Datetime minDate = invList[0].CreatedDate;
        Datetime maxDate = invList[0].CreatedDate;
        Set<String> divCodes = new Set<String>();
        Set<String> ownerIds = new Set<String>();
        Set<String> months = new Set<String>();
        for(Invoice__c invoice :invList){
            if(invoice.CreatedDate <minDate){
                minDate = invoice.CreatedDate;
            }
            if(invoice.CreatedDate > maxDate){
                maxDate = invoice.CreatedDate;
            }
            divCodes.add(invoice.Order__r.Opportunity.Division_Code__c);
            ownerIds.add(invoice.Order__r.Opportunity.OwnerId);
            months.add(invoice.CreatedDate.format('MMMM'));
            
            System.debug('divcode-->'+invoice.Order__r.Opportunity.Division_Code__c);
            System.debug('ownerId--->'+invoice.Order__r.Opportunity.OwnerId);
            System.debug('month---->'+invoice.CreatedDate.format('MMMM'));
            
        }
        System.debug('minDate-->'+minDate);
        System.debug('maxDate-->'+maxDate);
        List<Monthly_Target__c> monTargts = [SELECT Id,Fiscal_Year__r.Start_Date__c,Fiscal_Year__r.End_Date__c,User__c,Fiscal_Year__c,Division_Code__c,Month__c,Target_Amount__c,Achieved_Amount__c 
                                             FROM Monthly_Target__c WHERE Fiscal_Year__r.Start_Date__c <= Today AND  Fiscal_Year__r.End_Date__c >= Today
                                             AND Division_Code__c IN :divCodes AND Month__c IN :months ];
        if(monTargts.isEmpty()){
            System.debug('No monthly targets found this for invoices');
            return ; 
        }
        Map<Id, Map<Integer, Map<String, Map<String, Monthly_Target__c>>>> mapOfTargets = new Map<Id, Map<Integer, Map<String, Map<String, Monthly_Target__c>>>>();

        for (Monthly_Target__c mt : monTargts) {
            Id userId = mt.User__c;
            Integer yearKey = mt.Fiscal_Year__r.Start_Date__c.year();
            String monthKey = mt.Month__c;
            String divCode = mt.Division_Code__c;
        
            if (!mapOfTargets.containsKey(userId)) {
                mapOfTargets.put(userId, new Map<Integer, Map<String, Map<String, Monthly_Target__c>>>());
            }
            if (!mapOfTargets.get(userId).containsKey(yearKey)) {
                mapOfTargets.get(userId).put(yearKey, new Map<String, Map<String, Monthly_Target__c>>());
            }
            if (!mapOfTargets.get(userId).get(yearKey).containsKey(monthKey)) {
                mapOfTargets.get(userId).get(yearKey).put(monthKey, new Map<String, Monthly_Target__c>());
            }
        
            mapOfTargets.get(userId).get(yearKey).get(monthKey).put(divCode, mt);
        }

        //Getting Users with managers
        List<Monthly_Target__c> MtsToUpdate = new List<Monthly_Target__c>();
        List<Achievement__c > achievementsToInsert = new List<Achievement__c >();
        Map<Id,User> userManagers = new Map<Id,User>([SELECT Id,ManagerId FROM User WHERE ManagerId !=null]);
        for(Invoice__c invoice :invList){
           if(invoice.Order__r.Opportunity.OwnerId!=null  
              && mapOfTargets.containsKey(invoice.Order__r.Opportunity.OwnerId)
              && mapOfTargets.get(invoice.Order__r.Opportunity.OwnerId).containsKey((invoice.CreatedDate).year()) 
              && mapOfTargets.get(invoice.Order__r.Opportunity.OwnerId).get((invoice.CreatedDate).year()).containsKey(invoice.CreatedDate.format('MMMM'))
              && mapOfTargets.get(invoice.Order__r.Opportunity.OwnerId).get((invoice.CreatedDate).year()).get(invoice.CreatedDate.format('MMMM')).containsKey(invoice.Order__r.Opportunity.Division_Code__c))
           {
             Monthly_Target__c mntarget = mapOfTargets.get(invoice.Order__r.Opportunity.OwnerId).get((invoice.CreatedDate).year()).get(invoice.CreatedDate.format('MMMM')).get(invoice.Order__r.Opportunity.Division_Code__c);
             mntarget.Achieved_Amount__c = mntarget.Achieved_Amount__c!=null? mntarget.Achieved_Amount__c + invoice.Amount__c:invoice.Amount__c;
             MtsToUpdate.add(mntarget);
             System.debug('Invoice --->'+invoice);
             System.debug('mntarget--->'+mntarget);
               
             Achievement__c a1 = new Achievement__c();
             a1.Monthly_Target__c = mntarget.Id;
             a1.Invoice__c = invoice.Id;
             achievementsToInsert.add(a1);
               System.debug('a1-->'+a1);
            String curUser = invoice.Order__r.Opportunity.OwnerId;
             System.debug('curUser'+curUser);
            while(userManagers.containsKey(curUser) && userManagers.get(curUser).ManagerId!=null){
                curUser = userManagers.get(curUser).ManagerId;
                if(mapOfTargets.containsKey(curUser)
                  && mapOfTargets.get(curUser).containsKey((invoice.CreatedDate).year()) 
                  && mapOfTargets.get(curUser).get((invoice.CreatedDate).year()).containsKey(invoice.CreatedDate.format('MMMM'))
                  && mapOfTargets.get(curUser).get((invoice.CreatedDate).year()).get(invoice.CreatedDate.format('MMMM')).containsKey(invoice.Order__r.Opportunity.Division_Code__c))
               {
                 Monthly_Target__c mntarget1 = mapOfTargets.get(curUser).get((invoice.CreatedDate).year()).get(invoice.CreatedDate.format('MMMM')).get(invoice.Order__r.Opportunity.Division_Code__c);
                 mntarget1.Achieved_Amount__c = mntarget1.Achieved_Amount__c!=null? mntarget1.Achieved_Amount__c + invoice.Amount__c:invoice.Amount__c;
                 MtsToUpdate.add(mntarget1);
                 System.debug('Invoice --->'+invoice);
                 System.debug('mntarget1--->'+mntarget1);
                   
                 Achievement__c a2 = new Achievement__c();
                 a2.Monthly_Target__c = mntarget1.Id;
                 a2.Invoice__c = invoice.Id;
                 achievementsToInsert.add(a2);
                   System.debug('a2-->'+a2);
               }
            }  
          }
        }
        if(!MtsToUpdate.isEmpty()){
            update MtsToUpdate;
        }
        if(!achievementsToInsert.isEmpty()){
           insert achievementsToInsert; 
        }
    }
}