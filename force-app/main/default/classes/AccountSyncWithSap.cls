/**
 * @description Receives SAP customer codes and updates matching Account or Address__c records.
 * Supports both a single JSON object and a JSON array.
 * @author Util Team-Ms
 * @lastModified 2026-07-24
 */
@RestResource(urlMapping='/accountSyncWithSap/*')
global with sharing class AccountSyncWithSap {

    private static final String ACCOUNT_UPDATE_API = 'AccountSyncWithSap';
    private static final String PROCESS_BULK_SYNC_METHOD = 'AccountSyncWithSap.processBulkSync';
    private static final String GET_VALIDATION_ERROR_METHOD = 'AccountSyncWithSap.getValidationError';
    private static final String UPDATED_MESSAGE = 'Updated';
    private static final String MISSING_REFERENCE_MESSAGE = 'Missing SF_Reference_Id__c (PSTLZ)';
    private static final String MISSING_SAP_CODE_MESSAGE = 'Missing SAP_Customer_Code__c (KUNNR)';
    private static final String VALIDATION_ERROR = 'VALIDATION_ERROR';
    private static final String VALIDATION_ERROR_NAME = 'Validation Error';
    private static final String SUPERSEDED_RECORD_MESSAGE = 'Superseded by a later record with the same PSTLZ';//used when the same PSTLZ appears more than once in the same request payload.

    global class SyncRequest {
        global String PSTLZ;
        global String KUNNR;
    }

    global class BulkSyncResponse {
        global Integer totalRecords;
        global Integer successCount;
        global Integer failureCount;
        global List<ResultItem> results;

        global BulkSyncResponse() {
            totalRecords = 0;
            successCount = 0;
            failureCount = 0;
            results = new List<ResultItem>();
        }
    }

    global class ResultItem {
        global String KUNNR;
        global String PSTLZ;
        global Boolean success;
        global String message;

        global ResultItem(String salesforceReferenceId, String sapCustomerCode) {
            PSTLZ = salesforceReferenceId;
            KUNNR = sapCustomerCode;
            success = false;
        }
    }

    private class PendingRecordUpdate {
        private SObject recordToUpdate;
        private ResultItem resultItem;

        private PendingRecordUpdate(SObject recordToUpdate, ResultItem resultItem) {
            this.recordToUpdate = recordToUpdate;
            this.resultItem = resultItem;
        }
    }

    @HttpPost
    global static void processBulkSync() {
        BulkSyncResponse syncResponse = new BulkSyncResponse();
        String requestBody = '';

        try {
            requestBody = getRequestBody();
            List<SyncRequest> syncRequests = new List<SyncRequest>();

            if (String.isNotBlank(requestBody)) {
                try {
                    syncRequests = parseRequestBody(requestBody);
                } catch (Exception parseException) {
                    syncResponse.failureCount = 1;
                    sendResponse(syncResponse, 'Bad Request: Invalid JSON format');
                    return;
                }
            }

            syncResponse.totalRecords = syncRequests.size();
            processRecords(syncRequests, syncResponse, requestBody);
            sendResponse(syncResponse, null);
        } catch (Exception unexpectedException) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'Unexpected Error',
                'UNEXPECTED_ERROR',
                unexpectedException.getMessage() + ' | Stack Trace: ' +
                    unexpectedException.getStackTraceString(),
                PROCESS_BULK_SYNC_METHOD,
                requestBody
            );

            syncResponse.successCount = 0;
            syncResponse.failureCount = syncResponse.results.isEmpty() ? 0 : syncResponse.results.size();

            sendResponse(
                syncResponse,
                'Internal Server Error: ' + unexpectedException.getMessage()
            );
        }
    }

    private static String getRequestBody() {
        Blob requestBodyBlob = RestContext.request.requestBody;
        return requestBodyBlob == null ? '' : requestBodyBlob.toString();
    }

    private static List<SyncRequest> parseRequestBody(String requestBody) {
        Object parsedRequest = JSON.deserializeUntyped(requestBody);
        List<SyncRequest> syncRequests = new List<SyncRequest>();

        if (parsedRequest instanceof List<Object>) {
            for (Object requestItem : (List<Object>) parsedRequest) {
                syncRequests.add(createSyncRequest((Map<String, Object>) requestItem));
            }
            return syncRequests;
        }

        if (parsedRequest instanceof Map<String, Object>) {
            syncRequests.add(createSyncRequest((Map<String, Object>) parsedRequest));
            return syncRequests;
        }

        throw new IllegalArgumentException('Unsupported JSON format');
    }

    private static SyncRequest createSyncRequest(Map<String, Object> requestValues) {
        SyncRequest syncRequest = new SyncRequest();
        syncRequest.PSTLZ = (String) requestValues.get('PSTLZ');
        syncRequest.KUNNR = (String) requestValues.get('KUNNR');
        return syncRequest;
    }

    private static void sendResponse(
        BulkSyncResponse syncResponse,
        String statusMessage
    ) {
        MuleSoftDebugLogsHandler.saveDebugLogs();

        RestResponse restResponse = RestContext.response;
        restResponse.headers.put('Content-Type', 'application/json');

        if (String.isNotBlank(statusMessage)) {
            restResponse.headers.put('Status-Message', statusMessage);
        }

        String responseBody = '{' +
            '"totalRecords":' + syncResponse.totalRecords + ',' +
            '"successCount":' + syncResponse.successCount + ',' +
            '"failureCount":' + syncResponse.failureCount + ',' +
            '"results":' + JSON.serialize(syncResponse.results) +
            '}';

        restResponse.responseBody = Blob.valueOf(responseBody);
    }

    private static void processRecords(
        List<SyncRequest> syncRequests,
        BulkSyncResponse syncResponse,
        String requestBody
    ) {
        try {
            Map<String, Integer> lastRequestIndexByReference = buildLastIndexByReference(syncRequests);
            Set<String> processableReferenceIds = collectProcessableReferences(
                syncRequests,
                lastRequestIndexByReference
            );
            Map<String, Id> accountIdsByReference = getAccountIdsByReference(
                processableReferenceIds,
                requestBody
            );
            Map<String, Id> addressIdsByReference = getAddressIdsByReference(
                processableReferenceIds,
                requestBody
            );

            Map<Id, PendingRecordUpdate> accountsToUpdate = new Map<Id, PendingRecordUpdate>();
            Map<Id, PendingRecordUpdate> addressesToUpdate = new Map<Id, PendingRecordUpdate>();

            for (Integer requestIndex = 0; requestIndex < syncRequests.size(); requestIndex++) {
                SyncRequest syncRequest = syncRequests[requestIndex];

                String salesforceReferenceId = syncRequest == null ? null : syncRequest.PSTLZ;
                String sapCustomerCode = syncRequest == null ? null : syncRequest.KUNNR;

                ResultItem resultItem = new ResultItem(salesforceReferenceId, sapCustomerCode);

                if (isSupersededRecord(syncRequest, requestIndex, lastRequestIndexByReference)) {
                    addFailureResult(syncResponse, resultItem, SUPERSEDED_RECORD_MESSAGE);
                    continue;
                }

                String validationError = getValidationError(salesforceReferenceId, sapCustomerCode);

                if (String.isNotBlank(validationError)) {
                    addFailureResult(syncResponse, resultItem, validationError);

                    MuleSoftDebugLogsHandler.createDebugLog(
                        VALIDATION_ERROR_NAME,
                        VALIDATION_ERROR,
                        validationError +
                            ' | PSTLZ: ' + String.valueOf(salesforceReferenceId) +
                            ' | KUNNR: ' + String.valueOf(sapCustomerCode),
                        GET_VALIDATION_ERROR_METHOD,
                        requestBody
                    );
                    continue;
                }

                Boolean existsInAccount = accountIdsByReference.containsKey(salesforceReferenceId);
                Boolean existsInAddress = addressIdsByReference.containsKey(salesforceReferenceId);

                if (existsInAccount && existsInAddress) {
                    addFailureResultAndLog(
                        syncResponse,
                        resultItem,
                        'SF_Reference_Id__c exists in both Account and Address__c: ' +
                            salesforceReferenceId,
                        'Duplicate Reference',
                        'DATA_INTEGRITY_ERROR',
                        'SF_Reference_Id__c: ' + salesforceReferenceId +
                            ' exists in both Account and Address__c objects',
                        requestBody
                    );
                    continue;
                }

                if (!existsInAccount && !existsInAddress) {
                    addFailureResultAndLog(
                        syncResponse,
                        resultItem,
                        'No record found with the given PSTLZ (SF_Reference_Id__c): ' +
                            salesforceReferenceId,
                        'Record Not Found',
                        'DATA_NOT_FOUND_ERROR',
                        'No Account or Address__c record found with PSTLZ (SF_Reference_Id__c): ' +
                            salesforceReferenceId,
                        requestBody
                    );
                    continue;
                }

                if (existsInAccount) {
                    Id accountId = accountIdsByReference.get(salesforceReferenceId);

                    stageRecordUpdate(
                        accountId,
                        new Account(Id = accountId, SAP_Customer_Code__c = sapCustomerCode),
                        resultItem,
                        accountsToUpdate,
                        syncResponse
                    );
                    continue;
                }

                Id addressId = addressIdsByReference.get(salesforceReferenceId);

                stageRecordUpdate(
                    addressId,
                    new Address__c(Id = addressId, SAP_Customer_Code__c = sapCustomerCode),
                    resultItem,
                    addressesToUpdate,
                    syncResponse
                );
            }

            updateRecords(
                accountsToUpdate,
                'Account Batch Update',
                'Account Update Error',
                'Account',
                requestBody
            );

            updateRecords(
                addressesToUpdate,
                'Address Batch Update',
                'Address Update Error',
                'Address__c',
                requestBody
            );

            calculateResponseCounts(syncResponse);
        } catch (Exception processingException) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'Process Records Error',
                'PROCESS_ERROR',
                'Error in processRecords: ' + processingException.getMessage() +
                    ' | Stack Trace: ' + processingException.getStackTraceString(),
                ACCOUNT_UPDATE_API,
                requestBody
            );
            throw processingException;
        }
    }

    private static String getValidationError(
        String salesforceReferenceId,
        String sapCustomerCode
    ) {
        if (String.isBlank(salesforceReferenceId)) return MISSING_REFERENCE_MESSAGE;
        if (String.isBlank(sapCustomerCode)) return MISSING_SAP_CODE_MESSAGE;
        return null;
    }

    private static Set<String> collectProcessableReferences(
        List<SyncRequest> syncRequests,
        Map<String, Integer> lastRequestIndexByReference
    ) {
        Set<String> processableReferenceIds = new Set<String>();

        for (Integer requestIndex = 0; requestIndex < syncRequests.size(); requestIndex++) {
            SyncRequest syncRequest = syncRequests[requestIndex];

            if (
                syncRequest == null ||
                String.isBlank(syncRequest.PSTLZ) ||
                String.isBlank(syncRequest.KUNNR) ||
                isSupersededRecord(syncRequest, requestIndex, lastRequestIndexByReference)
            ) {
                continue;
            }

            processableReferenceIds.add(syncRequest.PSTLZ);
        }

        return processableReferenceIds;
    }

    private static Map<String, Id> getAccountIdsByReference(
        Set<String> salesforceReferenceIds,
        String requestBody
    ) {
        Map<String, Id> accountIdsByReference = new Map<String, Id>();

        if (salesforceReferenceIds.isEmpty()) {
            return accountIdsByReference;
        }

        try {
            for (Account accountRecord : [
                SELECT Id, Customer_SF_Reference_Id__c, Shipping_Customer_SF_Reference_Id__c
                FROM Account
                WHERE Customer_SF_Reference_Id__c IN :salesforceReferenceIds
                OR Shipping_Customer_SF_Reference_Id__c IN :salesforceReferenceIds
            ]) {
                addReferenceMapping(
                    accountIdsByReference,
                    accountRecord.Customer_SF_Reference_Id__c,
                    accountRecord.Id,
                    salesforceReferenceIds
                );

                addReferenceMapping(
                    accountIdsByReference,
                    accountRecord.Shipping_Customer_SF_Reference_Id__c,
                    accountRecord.Id,
                    salesforceReferenceIds
                );
            }
        } catch (Exception queryException) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'Account Query',
                'QUERY_ERROR',
                'Failed to query Account records: ' + queryException.getMessage(),
                ACCOUNT_UPDATE_API,
                requestBody
            );
            throw queryException;
        }

        return accountIdsByReference;
    }

    private static Map<String, Id> getAddressIdsByReference(
        Set<String> salesforceReferenceIds,
        String requestBody
    ) {
        Map<String, Id> addressIdsByReference = new Map<String, Id>();

        if (salesforceReferenceIds.isEmpty()) {
            return addressIdsByReference;
        }

        try {
            for (Address__c addressRecord : [
                SELECT Id, Customer_SF_Reference_Id__c
                FROM Address__c
                WHERE Customer_SF_Reference_Id__c IN :salesforceReferenceIds
            ]) {
                addressIdsByReference.put(
                    addressRecord.Customer_SF_Reference_Id__c,
                    addressRecord.Id
                );
            }
        } catch (Exception queryException) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'Address Query',
                'QUERY_ERROR',
                'Failed to query Address__c records: ' + queryException.getMessage(),
                ACCOUNT_UPDATE_API,
                requestBody
            );
            throw queryException;
        }

        return addressIdsByReference;
    }

    private static void addReferenceMapping(
        Map<String, Id> recordIdsByReference,
        String salesforceReferenceId,
        Id recordId,
        Set<String> requestedReferenceIds
    ) {
        if (
            String.isNotBlank(salesforceReferenceId) &&
            requestedReferenceIds.contains(salesforceReferenceId)
        ) {
            recordIdsByReference.put(salesforceReferenceId, recordId);
        }
    }

    private static Map<String, Integer> buildLastIndexByReference(
        List<SyncRequest> syncRequests
    ) {
        Map<String, Integer> lastRequestIndexByReference = new Map<String, Integer>();

        for (Integer requestIndex = 0; requestIndex < syncRequests.size(); requestIndex++) {
            SyncRequest syncRequest = syncRequests[requestIndex];

            if (syncRequest != null && String.isNotBlank(syncRequest.PSTLZ)) {
                lastRequestIndexByReference.put(syncRequest.PSTLZ, requestIndex);
            }
        }

        return lastRequestIndexByReference;
    }

    private static Boolean isSupersededRecord(
        SyncRequest syncRequest,
        Integer currentRequestIndex,
        Map<String, Integer> lastRequestIndexByReference
    ) {
        return syncRequest != null &&
            String.isNotBlank(syncRequest.PSTLZ) &&
            lastRequestIndexByReference.containsKey(syncRequest.PSTLZ) &&
            lastRequestIndexByReference.get(syncRequest.PSTLZ) != currentRequestIndex;
    }

    private static void stageRecordUpdate(
        Id recordId,
        SObject recordToUpdate,
        ResultItem resultItem,
        Map<Id, PendingRecordUpdate> recordsToUpdate,
        BulkSyncResponse syncResponse
    ) {
        recordsToUpdate.put(recordId, new PendingRecordUpdate(recordToUpdate, resultItem));
        syncResponse.results.add(resultItem);
    }

    private static void addFailureResult(
        BulkSyncResponse syncResponse,
        ResultItem resultItem,
        String resultMessage
    ) {
        resultItem.message = resultMessage;
        syncResponse.results.add(resultItem);
    }

    private static void addFailureResultAndLog(
        BulkSyncResponse syncResponse,
        ResultItem resultItem,
        String resultMessage,
        String errorCode,
        String errorType,
        String errorMessage,
        String requestBody
    ) {
        addFailureResult(syncResponse, resultItem, resultMessage);

        MuleSoftDebugLogsHandler.createDebugLog(
            errorCode,
            errorType,
            errorMessage,
            ACCOUNT_UPDATE_API,
            requestBody
        );
    }

    private static void updateRecords(
        Map<Id, PendingRecordUpdate> recordsToUpdate,
        String batchErrorCode,
        String recordErrorCode,
        String objectName,
        String requestBody
    ) {
        if (recordsToUpdate.isEmpty()) {
            return;
        }

        try {
            List<PendingRecordUpdate> pendingUpdates = recordsToUpdate.values();
            List<SObject> recordsForUpdate = new List<SObject>();

            for (PendingRecordUpdate pendingUpdate : pendingUpdates) {
                recordsForUpdate.add(pendingUpdate.recordToUpdate);
            }

            Database.SaveResult[] saveResults = Database.update(recordsForUpdate, false);

            processSaveResults(
                saveResults,
                pendingUpdates,
                recordErrorCode,
                objectName,
                requestBody
            );
        } catch (Exception updateException) {
            MuleSoftDebugLogsHandler.createDebugLog(
                batchErrorCode,
                'BATCH_UPDATE_ERROR',
                'Failed to process ' + objectName + ' updates: ' +
                    updateException.getMessage(),
                ACCOUNT_UPDATE_API,
                requestBody
            );
            throw updateException;
        }
    }

    private static void processSaveResults(
        Database.SaveResult[] saveResults,
        List<PendingRecordUpdate> pendingUpdates,
        String errorCode,
        String objectName,
        String requestBody
    ) {
        for (Integer saveResultIndex = 0; saveResultIndex < saveResults.size(); saveResultIndex++) {
            ResultItem resultItem = pendingUpdates[saveResultIndex].resultItem;
            Database.SaveResult saveResult = saveResults[saveResultIndex];

            if (saveResult.isSuccess()) {
                resultItem.success = true;
                resultItem.message = UPDATED_MESSAGE;
                continue;
            }

            String dmlErrorMessage = saveResult.getErrors()[0].getMessage();
            resultItem.message = 'Failed: ' + dmlErrorMessage;

            MuleSoftDebugLogsHandler.createDebugLog(
                errorCode,
                'DML_ERROR',
                'Failed to update ' + objectName +
                    ' with SF_Reference_Id__c: ' + resultItem.PSTLZ +
                    ' | SAP Code: ' + resultItem.KUNNR +
                    ' | Error: ' + dmlErrorMessage,
                ACCOUNT_UPDATE_API,
                requestBody
            );
        }
    }

    private static void calculateResponseCounts(BulkSyncResponse syncResponse) {
        Integer successfulRecords = 0;
        Integer failedRecords = 0;

        for (ResultItem resultItem : syncResponse.results) {
            if (resultItem.success) {
                successfulRecords++;
            } else {
                failedRecords++;
            }
        }

        syncResponse.successCount = successfulRecords;
        syncResponse.failureCount = failedRecords;
    }
}