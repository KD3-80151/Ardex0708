/**
* @File Name : AssociatedAccountsController.cls
* @Description :
* @Author : Vamsi Krishna
* @Last Modified By :
* @Last Modified On : June 19, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | June 19, 2025 |   | Initial Version
**/

public class AssociatedAccountsController {

	@AuraEnabled
	public static String getRecordTypeNameForAccount(Id accountId) {
		try{
			if (String.isBlank(accountId)) return null;
			Account acc = [SELECT RecordType.Name FROM Account WHERE Id = :accountId];
			return acc.RecordType.Name;
		}catch (Exception e) {
			System.debug('Error in getRecordTypeNameForAccount: ' + e.getMessage());
			System.debug('Error in Line Number: ' + e.getLineNumber());
			return null;
		}
    }

	@AuraEnabled
    public static List<Associated_Account__c> getExistingAssociatedAccounts(Id recordId, String objectType) {
		try{
			System.debug('recordId===>'+recordId);
        	System.debug('objectType===>'+objectType);
			if (String.isBlank(recordId) || String.isBlank(objectType)) return new List<Associated_Account__c>();

			if (objectType == 'Account') {
				return [SELECT Id, Account__c, Opportunity__c, Account__r.Name, Account__r.RecordType.Name,Associated_Account__c FROM Associated_Account__c WHERE  Account__c = :recordId];
			}
			return new List<Associated_Account__c>();

		}catch (Exception e) {
			System.debug('Error in getRecordTypeNameForAccount: ' + e.getMessage());
			System.debug('Error in Line Number: ' + e.getLineNumber());
			return new List<Associated_Account__c>();
		}
        
    }
	
	@AuraEnabled
    public static Associated_Account__c findAssociatedAccount(Id accountId,String primaryId) {
        System.debug('accountId::>>' + accountId);
		try{
			return [SELECT Id, Account__c, Project__c, Opportunity__c FROM Associated_Account__c WHERE Associated_Account__c = :accountId  and  Account__c  =: primaryId LIMIT 1];
		}catch (Exception e) {
			System.debug('Error in findAssociatedAccount: ' + e.getMessage());
			System.debug('Error in Line Number: ' + e.getLineNumber());
			return new Associated_Account__c();
		}
        
    }

	@AuraEnabled
    public static void saveAssociatedAccountsCombined(List<Associated_Account__c> toInsert, List<Associated_Account__c> toUpdate,List<Id> toDelete) {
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