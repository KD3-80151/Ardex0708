global class RollUpOpportunityBatch implements Database.Batchable<SObject> {

    global Database.QueryLocator start(Database.BatchableContext BC) {
        return Database.getQueryLocator([
            SELECT Id, Type, Engagement_Status__c,Total_Amount__c
            FROM Account
            WHERE 
                (Type IN ('Contractor', 'Client', 'Channel Partner') 
                 OR Type = 'Specifier') 
        ]);
    }

    global void execute(Database.BatchableContext BC, List<Account> scope) {
        Set<Id> soldToAccountIds = new Set<Id>();
        Set<Id> specifierAccountIds = new Set<Id>();

        for(Account acc : scope) {
            if(acc.Type == 'Specifier') {
                specifierAccountIds.add(acc.Id);
            } else {
                soldToAccountIds.add(acc.Id);
            }
        }
        
        System.debug('soldToAccountIds==>'+soldToAccountIds);

        Map<Id, Decimal> accountToR12Amount = new Map<Id, Decimal>();
        System.debug('....>');
        if(!soldToAccountIds.isEmpty()) {
            for(AggregateResult ar : [
                SELECT AccountId, SUM(Amount) total
                FROM Opportunity
                WHERE 
                
                 AccountId IN :soldToAccountIds
                GROUP BY AccountId
            ]) {
                accountToR12Amount.put((Id)ar.get('AccountId'), (Decimal)ar.get('total'));
            }
        }

        List<Account> accountsToUpdate = new List<Account>();

        for(Account acc : scope) {
            if(acc.Type == 'Specifier') {
                Integer count = acc.Total_Amount__c == null ? 0 : Integer.valueOf(acc.Total_Amount__c);

                if(count >= 6) {
                    acc.Engagement_Status__c = 'Engaged';
                } else if(count >= 2) {
                    acc.Engagement_Status__c = 'Repeat';
                } else if(count >= 1) {
                    acc.Engagement_Status__c = 'Active';
                } else {
                    acc.Engagement_Status__c = 'Passive';
                }

            } else if(acc.Type == 'Contractor' || acc.Type == 'Client'){
                Decimal amount = accountToR12Amount.get(acc.Id);
                if(amount == null) amount = 0;
                acc.Total_Amount__c = amount;

                if(amount >= 1800000) {
                    acc.Engagement_Status__c = 'Engaged';
                } else if(amount >= 600000) {
                    acc.Engagement_Status__c = 'Repeat';
                } else if(amount >= 1) {
                    acc.Engagement_Status__c = 'Active';
                } else {
                    acc.Engagement_Status__c = 'Passive';
                }
            }else{
                acc.Engagement_Status__c = 'Suspect';
                acc.Is_Channel_Partner__c = True;
            }

            accountsToUpdate.add(acc);
        }
        
        System.debug('accountsToUpdate==>'+accountsToUpdate);

        if(!accountsToUpdate.isEmpty()) {
            update accountsToUpdate;
        }
    }

    global void finish(Database.BatchableContext BC) {
       
    }
}