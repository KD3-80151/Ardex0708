/**
* @File Name : AssociatedAccountsManagerController .cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : May 17, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | May 17, 2025 |   | Initial Version
**/

public class AssociatedAccountsManagerController  {
	@AuraEnabled
	 public static String getRecordTypeNameForAccount(Id accountId) {
     if (String.isBlank(accountId)) return null;

        Account acc = [SELECT RecordType.Name FROM Account WHERE Id = :accountId];
		System.debug('acc===>'+acc);

        return acc.RecordType.Name;
    }

	// @AuraEnabled
    // public static void saveAssociatedAccounts(List<Associated_Account__c> recordsToSave) {
    //     if (recordsToSave == null || recordsToSave.isEmpty()) {
    //         throw new AuraHandledException('No records to save');
    //     }
    //     insert recordsToSave;
    // }

    // @AuraEnabled
    // public static void saveAssociatedAccountsOpp(List<Associated_Account__c> recordsToSave) {
    //     if (recordsToSave == null || recordsToSave.isEmpty()) {
    //         throw new AuraHandledException('No records to save');
    //     }

    //     insert recordsToSave;
    // }

    @AuraEnabled
    public static List<Associated_Account__c> getExistingAssociatedAccounts(Id recordId, String objectType) {
        System.debug('recordId===>'+recordId);
        System.debug('objectType===>'+objectType);
        if (String.isBlank(recordId) || String.isBlank(objectType)) return new List<Associated_Account__c>();

        if (objectType == 'Project') {
            return [SELECT Id, Account__c, Project__c, Opportunity__c, Account__r.Name, Account__r.RecordType.Name,Associated_Account__r.Name,Associated_Account__c,
                   Associated_Account__r.RecordType.Name FROM Associated_Account__c WHERE Project__c = :recordId];
        } else if (objectType == 'Opportunity') {
            return [SELECT Id, Account__c, Project__c, Opportunity__c, Account__r.Name, Account__r.RecordType.Name,Associated_Account__r.Name,Associated_Account__c,
                   Associated_Account__r.RecordType.Name FROM Associated_Account__c WHERE Opportunity__c = :recordId];
        }
        return new List<Associated_Account__c>();
    }

    @AuraEnabled
    public static Associated_Account__c findAssociatedAccount(Id accountId) {
        System.debug('accountId::>>' + accountId);
        return [SELECT Id, Account__c, Project__c, Opportunity__c FROM Associated_Account__c WHERE Account__c = :accountId LIMIT 1];
    }

    @AuraEnabled
    public static void saveAssociatedAccountsCombined(List<Associated_Account__c> toInsert,
                                                    List<Associated_Account__c> toUpdate,
                                                    List<Id> toDelete) {
                                                        System.debug('toInsert==>>' +toInsert);
                                                        System.debug( 'toUpdate==>>' +toUpdate);
                                                        System.debug( 'toDelete==>>' +toDelete);
        if (toInsert != null && !toInsert.isEmpty()) insert toInsert;
        if (toUpdate != null && !toUpdate.isEmpty()) update toUpdate;
        if (toDelete != null && !toDelete.isEmpty()) {
            delete [SELECT Id FROM Associated_Account__c WHERE Id IN :toDelete];
        }
    }



}