/**
 * @description Reusable handler for collecting and creating MuleSoft integration debug logs in bulk.
 * Each createDebugLog call prepares one separate Debug_Log__c record.
 * All prepared records are inserted together through saveDebugLogs using one DML statement.
 * @author Util Team-Ms
 */
public with sharing class MuleSoftDebugLogsHandler {

    private static final Integer REQUEST_BODY_MAX_LENGTH =
        Debug_Log__c.Request_Body__c.getDescribe().getLength();

    static {
        System.debug('REQUEST_BODY_MAX_LENGTH: ' + REQUEST_BODY_MAX_LENGTH);
    }

    private static final List<Debug_Log__c> pendingDebugLogs = new List<Debug_Log__c>();
    public static void createDebugLog(
        String errorCode,
        String errorType,
        String errorMessage,
        String methodName,
        String requestBody
    ) {
        try {
            pendingDebugLogs.add(
                new Debug_Log__c(
                    Name = errorCode,
                    Error_Code__c = errorType,
                    Error_Message__c = errorMessage,
                    Method_Name__c = methodName,
                    Request_Body__c = truncateRequestBody(requestBody)
                )
            );
        } catch (Exception logException) {
            System.debug(
                LoggingLevel.ERROR,
                'Failed to prepare MuleSoft debug log: ' +
                logException.getMessage()
            );
        }
    }

    /**
     * @description Inserts all prepared Debug_Log__c records together.
     * Each error remains a separate Debug_Log__c record,
     * but only one DML statement is executed.
     */
    public static void saveDebugLogs() {
        if (pendingDebugLogs.isEmpty()) {
            return;
        }

        try {
            Database.SaveResult[] saveResults = Database.insert(pendingDebugLogs, false);
          
            for (
                Integer resultIndex = 0;
                resultIndex < saveResults.size();
                resultIndex++
            ) {
                Database.SaveResult saveResult = saveResults[resultIndex];

                if (saveResult.isSuccess()) {
                    continue;
                }

                for (Database.Error insertError : saveResult.getErrors()) {
                    System.debug(
                        LoggingLevel.ERROR,
                        'Failed to insert MuleSoft debug log at index ' +
                        resultIndex +
                        ' | Status Code: ' +
                        insertError.getStatusCode() +
                        ' | Error: ' +
                        insertError.getMessage()
                    );
                }
            }
        } catch (Exception logException) {
            System.debug(
                LoggingLevel.ERROR,
                'Failed to insert MuleSoft debug logs: ' +
                logException.getMessage()
            );
        } finally {
            pendingDebugLogs.clear();
        }
    }

    /**
     * @description Ensures that the request body does not exceed the configured
     * Request_Body__c Long Text Area field length.
     */
    private static String truncateRequestBody(String requestBody) {
        if (
            requestBody == null ||
            requestBody.length() <= REQUEST_BODY_MAX_LENGTH
        ) {
            return requestBody;
        }

        return requestBody.substring(0, REQUEST_BODY_MAX_LENGTH);
    }
}