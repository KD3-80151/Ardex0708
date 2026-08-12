//Description: REST API endpoint that receives Base Product Price records from SAP,
//creates PricebookEntry records and returns consolidated success/failure response.
//Author: Util Team-Ms
@RestResource(urlMapping='/baseProductPriceSyncWithSap/*')
global with sharing class BaseProductPriceSyncWithSap {

    private static final String CURRENCY_CODE = 'INR';
    private static final String CREATED_MESSAGE = 'Created';

    private static final String PROCESS_BULK_SYNC_METHOD = 'BaseProductPriceSyncWithSap.processBulkSync';
    private static final String VALIDATE_REQUEST_METHOD = 'BaseProductPriceSyncWithSap.validateRequest';
    private static final String GET_PRODUCTS_METHOD = 'BaseProductPriceSyncWithSap.getProductIdsByCode';
    private static final String GET_PRICEBOOKS_METHOD = 'BaseProductPriceSyncWithSap.getPricebookIdsByName';
    private static final String GET_EXISTING_ENTRIES_METHOD = 'BaseProductPriceSyncWithSap.getExistingEntryKeys';
    private static final String GET_STANDARD_PRICEBOOK_METHOD = 'BaseProductPriceSyncWithSap.getStandardPricebookId';
    private static final String GET_STANDARD_ENTRIES_METHOD = 'BaseProductPriceSyncWithSap.getProductIdsWithStandardPrice';
    private static final String INSERT_ENTRIES_METHOD = 'BaseProductPriceSyncWithSap.insertPricebookEntries';

    private static final String UNEXPECTED_ERROR = 'UNEXPECTED_ERROR';
    private static final String QUERY_ERROR = 'QUERY_ERROR';
    private static final String VALIDATION_ERROR = 'VALIDATION_ERROR';
    private static final String DATA_NOT_FOUND_ERROR = 'DATA_NOT_FOUND_ERROR';
    private static final String DATA_ALREADY_EXISTS = 'DATA_ALREADY_EXISTS';
    private static final String DML_ERROR = 'DML_ERROR';
    private static final String BATCH_INSERT_ERROR = 'BATCH_INSERT_ERROR';

    global class SyncRequest {
        global String MATNR;//productcode
        global String SPART;//division code
        global String KBETR;//unit price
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
        global String MATNR;
        global String SPART;
        global Boolean success;
        global String message;

        global ResultItem(String materialNumber, String divisionCode) {
            MATNR = materialNumber;
            SPART = divisionCode;
            success = false;
        }
    }

    private class PendingPricebookEntry {
        private PricebookEntry entryToInsert;
        private ResultItem resultItem;

        private PendingPricebookEntry(PricebookEntry entryToInsert, ResultItem resultItem) {
            this.entryToInsert = entryToInsert;
            this.resultItem = resultItem;
        }
    }

    @HttpPost
    global static BulkSyncResponse processBulkSync() {
        BulkSyncResponse response = new BulkSyncResponse();
        String requestBody = '';

        try {
            requestBody = getRequestBody();
            List<SyncRequest> syncRequests = parseRequest(requestBody);
            response.totalRecords = syncRequests.size();
            processRecords(syncRequests, response, requestBody);
        } catch (IllegalArgumentException requestException) {
            setErrorResponse(response, 'Bad Request: ' + requestException.getMessage());
        } catch (Exception unexpectedException) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'Unexpected Error',
                UNEXPECTED_ERROR,
                unexpectedException.getMessage() + ' | Stack Trace: ' +
                    unexpectedException.getStackTraceString(),
                PROCESS_BULK_SYNC_METHOD,
                requestBody
            );
            setErrorResponse(response, 'Internal Server Error: ' + unexpectedException.getMessage());
        } finally {
            MuleSoftDebugLogsHandler.saveDebugLogs();
        }

        return response;
    }

    private static String getRequestBody() {
        Blob requestBodyBlob = RestContext.request.requestBody;
        return requestBodyBlob == null ? '' : requestBodyBlob.toString();
    }

    private static List<SyncRequest> parseRequest(String requestBody) {
        if (String.isBlank(requestBody)) return new List<SyncRequest>();

        Object parsedRequest;
        try {
            parsedRequest = JSON.deserializeUntyped(requestBody);
        } catch (Exception parseException) {
            throw new IllegalArgumentException('Invalid JSON format: ' + parseException.getMessage());
        }

        if (!(parsedRequest instanceof List<Object>)) {
            throw new IllegalArgumentException('Invalid JSON format. Expected an array of records.');
        }

        List<SyncRequest> syncRequests = new List<SyncRequest>();
        for (Object requestItem : (List<Object>) parsedRequest) {
            if (!(requestItem instanceof Map<String, Object>)) {
                throw new IllegalArgumentException('Invalid JSON format. Each array item must be an object.');
            }
            syncRequests.add(createSyncRequest((Map<String, Object>) requestItem));
        }
        return syncRequests;
    }

    private static SyncRequest createSyncRequest(Map<String, Object> requestValues) {
        SyncRequest syncRequest = new SyncRequest();
        syncRequest.MATNR = normalize((String) requestValues.get('MATNR'));
        syncRequest.SPART = normalize((String) requestValues.get('SPART'));
        syncRequest.KBETR = normalize((String) requestValues.get('KBETR'));
        return syncRequest;
    }

    private static String normalize(String value) {
        return String.isBlank(value) ? value : value.trim();
    }

    private static void setErrorResponse(BulkSyncResponse response, String errorMessage) {
        response.totalRecords = 0;
        response.successCount = 0;
        response.failureCount = 1;
        response.results.clear();

        ResultItem errorItem = new ResultItem(null, null);
        errorItem.message = errorMessage;
        response.results.add(errorItem);
    }

    private static void processRecords(
        List<SyncRequest> syncRequests,
        BulkSyncResponse response,
        String requestBody
    ) {
        Map<String, Id> productIdsByCode = getProductIdsByCode(syncRequests, requestBody);
        Map<String, Id> pricebookIdsByName = getPricebookIdsByName(syncRequests, requestBody);
        Set<String> existingEntryKeys = getExistingEntryKeys(
            productIdsByCode,
            pricebookIdsByName,
            requestBody
        );
        Id standardPricebookId = getStandardPricebookId(requestBody);
        Set<Id> productIdsWithStandardPrice = getProductIdsWithStandardPrice(
            new Set<Id>(productIdsByCode.values()),
            standardPricebookId,
            requestBody
        );

        List<PendingPricebookEntry> pendingEntries = new List<PendingPricebookEntry>();

        for (SyncRequest syncRequest : syncRequests) {
            ResultItem resultItem = new ResultItem(
                syncRequest == null ? null : syncRequest.MATNR,
                syncRequest == null ? null : syncRequest.SPART
            );

            if (!validateRequest(
                syncRequest,
                resultItem,
                productIdsByCode,
                pricebookIdsByName,
                existingEntryKeys,
                requestBody
            )) {
                response.results.add(resultItem);
                continue;
            }

            Id productId = productIdsByCode.get(syncRequest.MATNR);
            if (!productIdsWithStandardPrice.contains(productId)) {
                addFailureAndLog(
                    resultItem,
                    'Standard Price Book is not tagged to this product: ' + syncRequest.MATNR,
                    'Standard Pricebook Missing',
                    VALIDATION_ERROR,
                    'Standard Price Book is not tagged to product: ' + syncRequest.MATNR,
                    VALIDATE_REQUEST_METHOD,
                    requestBody
                );
                response.results.add(resultItem);
                continue;
            }

            Decimal unitPrice;
            try {
                unitPrice = parseUnitPrice(syncRequest.KBETR);
            } catch (Exception priceException) {
                addFailureAndLog(
                    resultItem,
                    'Invalid KBETR value: ' + syncRequest.KBETR,
                    'Invalid KBETR',
                    VALIDATION_ERROR,
                    'Unable to convert KBETR: ' + syncRequest.KBETR,
                    VALIDATE_REQUEST_METHOD,
                    requestBody
                );
                response.results.add(resultItem);
                continue;
            }

            PricebookEntry entryToInsert = new PricebookEntry(
                Product2Id = productId,
                Pricebook2Id = pricebookIdsByName.get(syncRequest.SPART),
                UnitPrice = unitPrice,
                CurrencyIsoCode = CURRENCY_CODE,
                IsActive = true
            );

            pendingEntries.add(new PendingPricebookEntry(entryToInsert, resultItem));
            response.results.add(resultItem);
        }

        insertPricebookEntries(pendingEntries, requestBody);
        calculateCounts(response);
    }

    private static Boolean validateRequest(
        SyncRequest syncRequest,
        ResultItem resultItem,
        Map<String, Id> productIdsByCode,
        Map<String, Id> pricebookIdsByName,
        Set<String> existingEntryKeys,
        String requestBody
    ) {
        if (syncRequest == null || String.isBlank(syncRequest.MATNR)) {
            return addFailureAndLog(
                resultItem,
                'Missing MATNR for Base Product price insert process',
                'Missing MATNR',
                VALIDATION_ERROR,
                'Missing MATNR for Base Product price insert process',
                VALIDATE_REQUEST_METHOD,
                requestBody
            );
        }

        if (String.isBlank(syncRequest.SPART)) {
            return addFailureAndLog(
                resultItem,
                'Missing SPART for Base Product price insert process',
                'Missing SPART',
                VALIDATION_ERROR,
                'Missing SPART for Base Product price insert process',
                VALIDATE_REQUEST_METHOD,
                requestBody
            );
        }

        if (!productIdsByCode.containsKey(syncRequest.MATNR)) {
            return addFailureAndLog(
                resultItem,
                'No record found with the given MATNR (SKU code): ' + syncRequest.MATNR,
                'Product Not Found',
                DATA_NOT_FOUND_ERROR,
                'No Product2 record found with MATNR: ' + syncRequest.MATNR,
                VALIDATE_REQUEST_METHOD,
                requestBody
            );
        }

        if (!pricebookIdsByName.containsKey(syncRequest.SPART)) {
            return addFailureAndLog(
                resultItem,
                'The SPART (division code) does not exist: ' + syncRequest.SPART,
                'Pricebook Not Found',
                DATA_NOT_FOUND_ERROR,
                'No Pricebook2 record found with SPART: ' + syncRequest.SPART,
                VALIDATE_REQUEST_METHOD,
                requestBody
            );
        }

        String entryKey = buildEntryKey(
            productIdsByCode.get(syncRequest.MATNR),
            pricebookIdsByName.get(syncRequest.SPART)
        );

        if (existingEntryKeys.contains(entryKey)) {
            String duplicateMessage = 'PricebookEntry already exists for MATNR: ' +
                syncRequest.MATNR + ' and SPART: ' + syncRequest.SPART;
            return addFailureAndLog(
                resultItem,
                duplicateMessage,
                'Duplicate PricebookEntry',
                DATA_ALREADY_EXISTS,
                duplicateMessage,
                VALIDATE_REQUEST_METHOD,
                requestBody
            );
        }

        return true;
    }

    private static Boolean addFailureAndLog(
        ResultItem resultItem,
        String resultMessage,
        String errorCode,
        String errorType,
        String errorMessage,
        String methodName,
        String requestBody
    ) {
        resultItem.message = resultMessage;
        MuleSoftDebugLogsHandler.createDebugLog(
            errorCode,
            errorType,
            errorMessage,
            methodName,
            requestBody
        );
        return false;
    }

    private static Decimal parseUnitPrice(String unitPrice) {
        if (String.isBlank(unitPrice)) throw new IllegalArgumentException('KBETR(unitprice) is blank');
        return Decimal.valueOf(unitPrice.replace(',', ''));
    }

    private static Map<String, Id> getProductIdsByCode(
        List<SyncRequest> syncRequests,
        String requestBody
    ) {
        Set<String> materialNumbers = new Set<String>();
        for (SyncRequest syncRequest : syncRequests) {
            if (syncRequest != null && String.isNotBlank(syncRequest.MATNR)) {
                materialNumbers.add(syncRequest.MATNR);
            }
        }

        Map<String, Id> productIdsByCode = new Map<String, Id>();
        if (materialNumbers.isEmpty()) return productIdsByCode;

        try {
            for (Product2 product : [
                SELECT Id, ProductCode
                FROM Product2
                WHERE ProductCode IN :materialNumbers
            ]) {
                productIdsByCode.put(product.ProductCode, product.Id);
            }
        } catch (Exception queryException) {
            logQueryError(
                'Product Query',
                'Failed to query Product2 records: ',
                queryException,
                GET_PRODUCTS_METHOD,
                requestBody
            );
            throw queryException;
        }
        return productIdsByCode;
    }

    private static Map<String, Id> getPricebookIdsByName(
        List<SyncRequest> syncRequests,
        String requestBody
    ) {
        Set<String> divisionCodes = new Set<String>();
        for (SyncRequest syncRequest : syncRequests) {
            if (syncRequest != null && String.isNotBlank(syncRequest.SPART)) {
                divisionCodes.add(syncRequest.SPART);
            }
        }

        Map<String, Id> pricebookIdsByName = new Map<String, Id>();
        if (divisionCodes.isEmpty()) return pricebookIdsByName;

        try {
            for (Pricebook2 pricebook : [
                SELECT Id, Name
                FROM Pricebook2
                WHERE Name IN :divisionCodes
            ]) {
                pricebookIdsByName.put(pricebook.Name, pricebook.Id);
            }
        } catch (Exception queryException) {
            logQueryError(
                'Pricebook Query',
                'Failed to query Pricebook2 records: ',
                queryException,
                GET_PRICEBOOKS_METHOD,
                requestBody
            );
            throw queryException;
        }
        return pricebookIdsByName;
    }

    private static Set<String> getExistingEntryKeys(
        Map<String, Id> productIdsByCode,
        Map<String, Id> pricebookIdsByName,
        String requestBody
    ) {
        Set<Id> productIds = new Set<Id>(productIdsByCode.values());
        Set<Id> pricebookIds = new Set<Id>(pricebookIdsByName.values());
        Set<String> existingEntryKeys = new Set<String>();

        if (productIds.isEmpty() || pricebookIds.isEmpty()) return existingEntryKeys;

        try {
            for (PricebookEntry entry : [
                SELECT Product2Id, Pricebook2Id
                FROM PricebookEntry
                WHERE Product2Id IN :productIds
                AND Pricebook2Id IN :pricebookIds
            ]) {
                existingEntryKeys.add(buildEntryKey(entry.Product2Id, entry.Pricebook2Id));
            }
        } catch (Exception queryException) {
            logQueryError(
                'PricebookEntry Query',
                'Failed to query PricebookEntry records: ',
                queryException,
                GET_EXISTING_ENTRIES_METHOD,
                requestBody
            );
            throw queryException;
        }
        return existingEntryKeys;
    }

    private static Id getStandardPricebookId(String requestBody) {
        try {
            List<Pricebook2> standardPricebooks = [
                SELECT Id
                FROM Pricebook2
                WHERE IsStandard = true
                LIMIT 1
            ];
            return standardPricebooks.isEmpty() ? null : standardPricebooks[0].Id;
        } catch (Exception queryException) {
            logQueryError(
                'Standard Pricebook Query',
                'Failed to query Standard Price Book: ',
                queryException,
                GET_STANDARD_PRICEBOOK_METHOD,
                requestBody
            );
            throw queryException;
        }
    }

    private static Set<Id> getProductIdsWithStandardPrice(
        Set<Id> productIds,
        Id standardPricebookId,
        String requestBody
    ) {
        Set<Id> productIdsWithStandardPrice = new Set<Id>();
        if (productIds.isEmpty() || standardPricebookId == null) {
            return productIdsWithStandardPrice;
        }

        try {
            for (PricebookEntry entry : [
                SELECT Product2Id
                FROM PricebookEntry
                WHERE Product2Id IN :productIds
                AND Pricebook2Id = :standardPricebookId
            ]) {
                productIdsWithStandardPrice.add(entry.Product2Id);
            }
        } catch (Exception queryException) {
            logQueryError(
                'Standard Pricebook Entry Query',
                'Failed to query Standard Pricebook entries: ',
                queryException,
                GET_STANDARD_ENTRIES_METHOD,
                requestBody
            );
            throw queryException;
        }
        return productIdsWithStandardPrice;
    }

    private static String buildEntryKey(Id productId, Id pricebookId) {
        return String.valueOf(productId) + '-' + String.valueOf(pricebookId);
    }

    private static void insertPricebookEntries(
        List<PendingPricebookEntry> pendingEntries,
        String requestBody
    ) {
        if (pendingEntries.isEmpty()) return;

        List<PricebookEntry> entriesToInsert = new List<PricebookEntry>();
        for (PendingPricebookEntry pendingEntry : pendingEntries) {
            entriesToInsert.add(pendingEntry.entryToInsert);
        }

        try {
            Database.SaveResult[] saveResults = Database.insert(entriesToInsert, false);

            for (Integer resultIndex = 0; resultIndex < saveResults.size(); resultIndex++) {
                ResultItem resultItem = pendingEntries[resultIndex].resultItem;
                Database.SaveResult saveResult = saveResults[resultIndex];

                if (saveResult.isSuccess()) {
                    resultItem.success = true;
                    resultItem.message = CREATED_MESSAGE;
                    continue;
                }

                String errorMessage = getErrorMessage(saveResult.getErrors());
                resultItem.message = errorMessage;
                MuleSoftDebugLogsHandler.createDebugLog(
                    'PricebookEntry Insert Error',
                    DML_ERROR,
                    'Failed to create PricebookEntry for MATNR: ' + resultItem.MATNR +
                        ' | SPART: ' + resultItem.SPART + ' | Error: ' + errorMessage,
                    INSERT_ENTRIES_METHOD,
                    requestBody
                );
            }
        } catch (Exception insertException) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'PricebookEntry Batch Insert',
                BATCH_INSERT_ERROR,
                'Failed to process PricebookEntry inserts: ' + insertException.getMessage(),
                INSERT_ENTRIES_METHOD,
                requestBody
            );
            throw insertException;
        }
    }

    private static String getErrorMessage(Database.Error[] errors) {
        List<String> errorMessages = new List<String>();
        for (Database.Error errorItem : errors) errorMessages.add(errorItem.getMessage());
        return String.join(errorMessages, ' | ');
    }

    private static void logQueryError(
        String errorCode,
        String messagePrefix,
        Exception queryException,
        String methodName,
        String requestBody
    ) {
        MuleSoftDebugLogsHandler.createDebugLog(
            errorCode,
            QUERY_ERROR,
            messagePrefix + queryException.getMessage(),
            methodName,
            requestBody
        );
    }

    private static void calculateCounts(BulkSyncResponse response) {
        Integer successfulRecords = 0;
        Integer failedRecords = 0;

        for (ResultItem resultItem : response.results) {
            if (resultItem.success) successfulRecords++;
            else failedRecords++;
        }

        response.successCount = successfulRecords;
        response.failureCount = failedRecords;
    }
}