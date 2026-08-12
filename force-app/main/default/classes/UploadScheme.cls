public with sharing class UploadScheme {
    @AuraEnabled
public static String createSchemes(List<Scheme__c> schemes) {
    try {
        System.debug('Schemes to insert: ' + JSON.serialize(schemes));

        for (Scheme__c s : schemes) {
                if (s.Scheme_Type__c == null) {
                    System.debug('Missing Scheme_Type__c');
                }
                s.Is_Active__c = true;
            }
        insert schemes;
        return 'SUCCESS';
    } catch (Exception e) {
        System.debug('Error while creating Schemes ---> ' + e.getMessage() + ' at line number ---> ' + e.getLineNumber());
        return 'Error while creating Schemes ---> ' + e.getMessage() + ' at line number ---> ' + e.getLineNumber();
    }
}

}