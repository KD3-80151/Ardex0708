/**
* @File Name : ProcessExceptionHandler.cls
* @Description :
* @Author : Vamsi Krishna
* @Last Modified By :
* @Last Modified On : September 10, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | September 10, 2025 |   | Initial Version
**/

public class ProcessExceptionHandler {
    
     /**
     * Logs a single exception to Exceptions__c object
     * @param codeContext - Class/method context
     * @param exceptionType - Type of exception
     * @param message - Optional descriptive message
     * @param recordId - Optional record Id related to exception
     */
    public static void logException(String codeContext, String exceptionType, String message, Id recordId) {
        try {
            Exceptions__c ex = new Exceptions__c(
                Code_Context__c = codeContext,
                Exception_Type__c = exceptionType,
                Execution_Date_Time__c = System.now(),
                User__c = UserInfo.getUserId(),
                Org_Id__c = UserInfo.getOrganizationId(),
                Status__c = 'New'
            );

            if (!String.isBlank(message)) {
                ex.Description__c = message;
            }
            
            insert ex;
        } catch (Exception e) {
            System.debug('Error inserting Exceptions__c: ' + e.getMessage());
        }
    }
}