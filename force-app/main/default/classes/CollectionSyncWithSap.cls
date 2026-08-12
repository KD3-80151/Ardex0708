/*
* Author: Util Team-Ms
* Description:Creates the Collection records from the recieved payload from SAP Sys.
* Account and Invoice Lookup fields are tagged based on the SAP Numbers
* Creates the Debug Los on the success/failures from DML and Validation Errors
* 
*/

@RestResource(urlMapping='/collectionSyncWithSap/*')
global with sharing class CollectionSyncWithSap {
    
    private static final Integer HTTP_OK = 200;
    private static final Integer HTTP_BAD_REQUEST = 400;
    private static final Integer HTTP_UNPROCESSABLE_ENTITY = 422;
    private static final Integer HTTP_INTERNAL_SERVER_ERROR = 500;
    
    private static final String COLLECTION_API = 'Collection Sync API';
    private static final String SUCCESS_MESSAGE = 'Collection created successfully.';
    private static final String CUSTOMER_NOT_FOUND_MESSAGE = 'Customer does not exist.';
    private static final String INVOICE_NOT_FOUND_MESSAGE = 'Invoice does not exist.';
    
    global class CollectionRequest {
        global String account;
        global String collectedAmount;
        global String invoice;
        global String paymentDate;
        global String paymentType;
        global String sapCollectionNumber;

        // Added six‑parameter constructor
        global CollectionRequest(String account, String collectedAmount, String invoice,
                                 String paymentDate, String paymentType, String sapCollectionNumber) {
            this.account = account;
            this.collectedAmount = collectedAmount;
            this.invoice = invoice;
            this.paymentDate = paymentDate;
            this.paymentType = paymentType;
            this.sapCollectionNumber = sapCollectionNumber;
        }

        // Default constructor
        global CollectionRequest() {}
    }
    
    global class BulkCollectionResponse {
        global Integer totalRecords;
        global Integer successCount;
        global Integer failureCount;
        global List<ResultItem> results;
        
        global BulkCollectionResponse() {
            totalRecords = 0;
            successCount = 0;
            failureCount = 0;
            results = new List<ResultItem>();
        }
    }
    
    global class ResultItem {
        global String success;
        global String account;
        global String invoice;
        global String sapCollectionNumber;
        global String collectionId;
        global String message;
        
        global ResultItem(String account, String invoice,String sapCollectionNumber) {
            this.success = 'Failed';
            this.account = account;
            this.invoice = invoice;
            this.sapCollectionNumber = sapCollectionNumber;
            this.collectionId = null;
            this.message = null;
        }
    }
    
    @HttpPost
    global static void processCollections() {
        BulkCollectionResponse response = new BulkCollectionResponse();
        String requestBody = '';
        Integer httpStatusCode = 200;
        
        try {
            RestRequest restRequest = RestContext.request;
            requestBody = restRequest.requestBody == null
                ? ''
                : restRequest.requestBody.toString();
            
            if (String.isBlank(requestBody)) {
                httpStatusCode = 400;
                
                MuleSoftDebugLogsHandler.createDebugLog(
                    'Empty Request Body',
                    'VALIDATION_ERROR',
                    'Request body is missing or blank.',
                    COLLECTION_API,
                    requestBody,
                    String.valueOf(httpStatusCode)
                );
                
                response.failureCount = 1;
                sendResponse(
                    httpStatusCode,
                    response,
                    'Bad Request: Request body is required'
                );
                
                // Save debug logs before returning
                MuleSoftDebugLogsHandler.saveDebugLogs();
                return;
            }
            
            List<CollectionRequest> records;
            
            try {
                records = parseRequestBody(requestBody);
            } catch (Exception e) {
                httpStatusCode = 400;
                
                MuleSoftDebugLogsHandler.createDebugLog(
                    'Invalid JSON',
                    'VALIDATION_ERROR',
                    'Invalid JSON format: ' + e.getMessage(),
                    COLLECTION_API,
                    requestBody,
                    String.valueOf(httpStatusCode)
                );
                
                response.failureCount = 1;
                sendResponse(
                    httpStatusCode,
                    response,
                    'Bad Request: Invalid JSON format'
                );
                
                // Save debug logs before returning
                MuleSoftDebugLogsHandler.saveDebugLogs();
                return;
            }
            
            response.totalRecords = records.size();
            processRecords(records, response, requestBody);
            
        } catch (Exception e) {
            httpStatusCode = 500;
            
            MuleSoftDebugLogsHandler.createDebugLog(
                'Unexpected Error',
                'UNEXPECTED_ERROR',
                e.getMessage() + ' | Stack Trace: ' + e.getStackTraceString(),
                'CollectionSyncWithSap.processCollections',
                requestBody,
                String.valueOf(httpStatusCode)
            );
            
            response.successCount = 0;
            response.failureCount = response.results == null
                ? 0
                : response.results.size();
            
            if (response.results == null) {
                response.results = new List<ResultItem>();
            }
            
            sendResponse(
                httpStatusCode,
                response,
                'Internal Server Error: ' + e.getMessage()
            );
            
            // Save debug logs before returning
            MuleSoftDebugLogsHandler.saveDebugLogs();
            return;
        }
        
        sendResponse(httpStatusCode, response, null);
        
        // Save debug logs after successful processing
        MuleSoftDebugLogsHandler.saveDebugLogs();
    }
    
    // Supports both array and single-object request payloads.
    private static List<CollectionRequest> parseRequestBody(String requestBody) {
        List<CollectionRequest> records = new List<CollectionRequest>();
        Object parsedJson = JSON.deserializeUntyped(requestBody);
        
        if (parsedJson instanceof List<Object>) {
            for (Object item : (List<Object>) parsedJson) {
                records.add(
                    createCollectionRequest((Map<String, Object>) item)
                );
            }
        } else if (parsedJson instanceof Map<String, Object>) {
            records.add(
                createCollectionRequest((Map<String, Object>) parsedJson)
            );
        } else {
            throw new IllegalArgumentException('Unsupported JSON format');
        }
        
        return records;
    }
    
    //Creates a request wrapper from an untyped JSON map.
    private static CollectionRequest createCollectionRequest(
        Map<String, Object> itemMap
    ) {
        CollectionRequest requestRecord = new CollectionRequest();
        requestRecord.account = getStringValue(itemMap, 'account');
        requestRecord.collectedAmount = getStringValue(itemMap,'collectedAmount');
        requestRecord.invoice = getStringValue(itemMap, 'invoice');
        requestRecord.paymentDate = getStringValue(itemMap, 'paymentDate');
        requestRecord.paymentType = getStringValue(itemMap, 'paymentType');
        requestRecord.sapCollectionNumber = getStringValue(itemMap,'sapCollectionNumber');
        
        return requestRecord;
    }
    
    //Converts an untyped JSON value into a String.
    private static String getStringValue(
        Map<String, Object> itemMap,
        String fieldName
    ) {
        Object fieldValue = itemMap.get(fieldName);
        return fieldValue == null ? null : String.valueOf(fieldValue);
    }
    
    //Processes all request records using bulk SOQL and partial-success DML.
    private static void processRecords(
        List<CollectionRequest> records,
        BulkCollectionResponse response,
        String requestBody
    ) {
        try {
            Set<String> accountReferences = collectAccountReferences(records);
            Set<String> invoiceNumbers = collectInvoiceNumbers(records);
            
            Map<String, Id> accountIdsByReference =
                getAccountIdsByReference(accountReferences, requestBody);
            
            Set<String> unresolvedAccountReferences =
                new Set<String>(accountReferences);
            unresolvedAccountReferences.removeAll(
                accountIdsByReference.keySet()
            );
            
            if (!unresolvedAccountReferences.isEmpty()) {
                accountIdsByReference.putAll(
                    getAccountIdsFromAddresses(
                        unresolvedAccountReferences,
                        requestBody
                    )
                );
            }
            
            Map<String, Invoice__c> invoicesByNumber = getInvoicesByNumber(invoiceNumbers, requestBody);
            
            List<Collection__c> collectionsToInsert = new List<Collection__c>();   
            List<Integer> resultIndexes = new List<Integer>();
            
            for (CollectionRequest requestRecord : records) {
                ResultItem result = new ResultItem(
                    requestRecord == null ? null : requestRecord.account,
                    requestRecord == null ? null : requestRecord.invoice,
                    requestRecord == null ? null : requestRecord.sapCollectionNumber
                );
                response.results.add(result);
                
                List<String> missingFields = getMissingRequiredFields(requestRecord);
                
                if (!missingFields.isEmpty()) {
                    String missingFieldMessage =
                        'Missing required field(s): ' +
                        String.join(missingFields, ', ') + '.';
                    
                    addValidationFailure(
                        result,
                        missingFieldMessage,
                        'Missing Required Fields',
                        'VALIDATION_ERROR',
                        missingFieldMessage,
                        requestBody
                    );
                    continue;
                }
                
                if (!accountIdsByReference.containsKey(requestRecord.account)) {
                    addValidationFailure(
                        result,
                        CUSTOMER_NOT_FOUND_MESSAGE,
                        'Customer Not Found',
                        'DATA_NOT_FOUND_ERROR',
                        'No Account found for customer reference: ' +
                        requestRecord.account,
                        requestBody
                    );
                    continue;
                }
                
                if (!invoicesByNumber.containsKey(requestRecord.invoice)) {
                    addValidationFailure(
                        result,
                        INVOICE_NOT_FOUND_MESSAGE,
                        'Invoice Not Found',
                        'DATA_NOT_FOUND_ERROR',
                        'No Invoice__c found with SAP_Invoice_Number__c: ' +
                        requestRecord.invoice,
                        requestBody
                    );
                    continue;
                }
                
                Decimal collectedAmount;
                
                try {
                    collectedAmount = Decimal.valueOf(
                        requestRecord.collectedAmount
                    );
                } catch (Exception e) {
                    addValidationFailure(
                        result,
                        'Invalid collectedAmount.',
                        'Invalid Collected Amount',
                        'VALIDATION_ERROR',
                        'Invalid collectedAmount value: ' +
                        requestRecord.collectedAmount,
                        requestBody
                    );
                    continue;
                }
                
                Date paymentDate;
                
                try {
                    paymentDate = Date.valueOf(requestRecord.paymentDate);
                } catch (Exception e) {
                    addValidationFailure(
                        result,
                        'Invalid paymentDate. Expected format: YYYY-MM-DD.',
                        'Invalid Payment Date',
                        'VALIDATION_ERROR',
                        'Invalid paymentDate value: ' +
                        requestRecord.paymentDate,
                        requestBody
                    );
                    continue;
                }
                
                Collection__c collectionRecord = new Collection__c(
                    Account__c = accountIdsByReference.get(requestRecord.account),
                    Collected_Amount__c = collectedAmount,
                    Invoice__c = invoicesByNumber.get(requestRecord.invoice).Id,
                    Payment_Date__c = paymentDate,
                    Payment_Type__c = requestRecord.paymentType,
                    SAP_Collection_Numer__c = requestRecord.sapCollectionNumber
                );
                
                collectionsToInsert.add(collectionRecord);
                resultIndexes.add(response.results.size() - 1);
            }
            
            insertCollections(
                collectionsToInsert,
                resultIndexes,
                response,
                requestBody
            );
            calculateResponseCounts(response);
            
        } catch (Exception e) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'Process Records Error',
                'PROCESS_ERROR',
                'Error in processRecords: ' + e.getMessage() +
                ' | Stack Trace: ' + e.getStackTraceString(),
                COLLECTION_API,
                requestBody,
                '500'
            );
            throw e;
        }
    }
    
    // Returns all non-blank Account reference values from the request.
    private static Set<String> collectAccountReferences(
        List<CollectionRequest> records
    ) {
        Set<String> accountReferences = new Set<String>();
        
        for (CollectionRequest requestRecord : records) {
            if (
                requestRecord != null &&
                String.isNotBlank(requestRecord.account)
            ) {
                accountReferences.add(requestRecord.account);
            }
        }
        
        return accountReferences;
    }
    
    //Returns all non-blank Invoice numbers from the request.
    private static Set<String> collectInvoiceNumbers(
        List<CollectionRequest> records
    ) {
        Set<String> invoiceNumbers = new Set<String>();
        
        for (CollectionRequest requestRecord : records) {
            if (
                requestRecord != null &&
                String.isNotBlank(requestRecord.invoice)
            ) {
                invoiceNumbers.add(requestRecord.invoice);
            }
        }
        
        return invoiceNumbers;
    }
    
    /**
* Resolves Account IDs using Account reference fields.
*/
    private static Map<String, Id> getAccountIdsByReference(
        Set<String> accountReferences,
        String requestBody
    ) {
        Map<String, Id> accountIdsByReference = new Map<String, Id>();
        
        if (accountReferences.isEmpty()) {
            return accountIdsByReference;
        }
        
        try {
            for (Account accountRecord : [
                SELECT Id,
                Customer_SF_Reference_Id__c,
                Shipping_Customer_SF_Reference_Id__c
                FROM Account
                WHERE Customer_SF_Reference_Id__c IN :accountReferences
                OR Shipping_Customer_SF_Reference_Id__c
                IN :accountReferences
            ]) {
                mapAccountReference(
                    accountIdsByReference,
                    accountReferences,
                    accountRecord.Customer_SF_Reference_Id__c,
                    accountRecord.Id
                );
                mapAccountReference(
                    accountIdsByReference,
                    accountReferences,
                    accountRecord.Shipping_Customer_SF_Reference_Id__c,
                    accountRecord.Id
                );
            }
        } catch (Exception e) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'Account Query',
                'QUERY_ERROR',
                'Failed to query Account records: ' + e.getMessage(),
                COLLECTION_API,
                requestBody,
                '500'
            );
            throw e;
        }
        
        return accountIdsByReference;
    }
    
    // Reuses Account reference mapping for both Account reference fields.
    private static void mapAccountReference(
        Map<String, Id> accountIdsByReference,
        Set<String> accountReferences,
        String accountReference,
        Id accountId
    ) {
        if (
            String.isNotBlank(accountReference) &&
            accountReferences.contains(accountReference) &&
            !accountIdsByReference.containsKey(accountReference)
        ) {
            accountIdsByReference.put(accountReference, accountId);
        }
    }
    
    //Resolves Account IDs through Address__c for references not found on Account.
    private static Map<String, Id> getAccountIdsFromAddresses(Set<String> unresolvedAccountReferences,String requestBody){
        
        Map<String, Id> accountIdsByReference = new Map<String, Id>();
        
        if (unresolvedAccountReferences.isEmpty()) {
            return accountIdsByReference;
        }
        
        try {
            for (Address__c addressRecord : [
                SELECT Id, Account__c, Customer_SF_Reference_Id__c
                FROM Address__c
                WHERE Customer_SF_Reference_Id__c IN :unresolvedAccountReferences])    
            {
                if (
                    addressRecord.Account__c != null &&
                    String.isNotBlank(
                        addressRecord.Customer_SF_Reference_Id__c
                    ) &&
                    !accountIdsByReference.containsKey(
                        addressRecord.Customer_SF_Reference_Id__c
                    )
                ) {
                    accountIdsByReference.put(
                        addressRecord.Customer_SF_Reference_Id__c,
                        addressRecord.Account__c
                    );
                }
            }
        } catch (Exception e) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'Address Query',
                'QUERY_ERROR',
                'Failed to query Address__c records: ' + e.getMessage(),
                COLLECTION_API,
                requestBody,
                '500'
            );
            throw e;
        }
        
        return accountIdsByReference;
    }
    
    //Resolves Invoice records using SAP_Invoice_Number__c.
    private static Map<String, Invoice__c> getInvoicesByNumber(Set<String> invoiceNumbers,String requestBody){
        
        Map<String, Invoice__c> invoicesByNumber = new Map<String, Invoice__c>();
        
        if (invoiceNumbers.isEmpty()) {
            return invoicesByNumber;
        }
        
        try {
            for (Invoice__c invoiceRecord : [SELECT Id, SAP_Invoice_Number__c FROM Invoice__c WHERE SAP_Invoice_Number__c IN :invoiceNumbers])   
                
            {
                if (
                    String.isNotBlank(invoiceRecord.SAP_Invoice_Number__c) &&
                    !invoicesByNumber.containsKey(
                        invoiceRecord.SAP_Invoice_Number__c
                    )
                ) {
                    invoicesByNumber.put(
                        invoiceRecord.SAP_Invoice_Number__c,
                        invoiceRecord
                    );
                }
            }
        } catch (Exception e) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'Invoice Query',
                'QUERY_ERROR',
                'Failed to query Invoice__c records: ' + e.getMessage(),
                COLLECTION_API,
                requestBody,
                '500'
            );
            throw e;
        }
        
        return invoicesByNumber;
    }
    
    // Returns all required fields that are missing from a request record.
    
    private static List<String> getMissingRequiredFields(CollectionRequest requestRecord){
        
        List<String> missingFields = new List<String>();
        
        if (requestRecord == null) {
            missingFields.add('account');
            missingFields.add('collectedAmount');
            missingFields.add('invoice');
            missingFields.add('paymentDate');
            missingFields.add('paymentType');
            missingFields.add('sapCollectionNumber');
            
            return missingFields;
        }
        
        if (String.isBlank(requestRecord.account)) {
            missingFields.add('account');
        }
        if (String.isBlank(requestRecord.collectedAmount)) {
            missingFields.add('collectedAmount');
        }
        if (String.isBlank(requestRecord.invoice)) {
            missingFields.add('invoice');
        }
        if (String.isBlank(requestRecord.paymentDate)) {
            missingFields.add('paymentDate');
        }
        if (String.isBlank(requestRecord.paymentType)) {
            missingFields.add('paymentType');
        }
        if (String.isBlank(requestRecord.sapCollectionNumber)) {
            missingFields.add('sapCollectionNumber');
        }
        
        return missingFields;
    }
    
    //Applies a record-level validation failure and creates a debug log.
    private static void addValidationFailure(
        ResultItem result,
        String resultMessage,
        String errorCode,
        String errorType,
        String errorMessage,
        String requestBody
    ) {
        result.success = 'Failed';
        result.collectionId = null;
        result.message = resultMessage;
        
        MuleSoftDebugLogsHandler.createDebugLog(
            errorCode,
            errorType,
            errorMessage,
            COLLECTION_API,
            requestBody,
            '422'
        );
    }
    
    //Inserts valid Collection__c records using partial-success DML.
    private static void insertCollections(
        List<Collection__c> collectionsToInsert,
        List<Integer> resultIndexes,
        BulkCollectionResponse response,
        String requestBody
    ) {
        if (collectionsToInsert.isEmpty()) {
            return;
        }
        
        try {
            Database.SaveResult[] saveResults =
                Database.insert(collectionsToInsert, false);
            
            processSaveResults(
                saveResults,
                resultIndexes,
                response,
                requestBody
            );
        } catch (Exception e) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'Collection Batch Insert',
                'BATCH_INSERT_ERROR',
                'Failed to process Collection__c inserts: ' + e.getMessage(),
                COLLECTION_API,
                requestBody,
                '500'
            );
            throw e;
        }
    }
    
    //Processes Collection__c SaveResult entries and updates response records.
    private static void processSaveResults(
        Database.SaveResult[] saveResults,
        List<Integer> resultIndexes,
        BulkCollectionResponse response,
        String requestBody
    ) {
        for (Integer i = 0; i < saveResults.size(); i++) {
            ResultItem result = response.results[resultIndexes[i]];
            
            if (saveResults[i].isSuccess()) {
                result.success = 'Created';
                result.collectionId = String.valueOf(saveResults[i].getId());
                result.message = SUCCESS_MESSAGE;
            } else {
                String errorMessage =
                    getSaveResultErrorMessage(saveResults[i]);
                
                result.success = 'Failed';
                result.collectionId = null;
                result.message = 'Failed: ' + errorMessage;
                
                MuleSoftDebugLogsHandler.createDebugLog(
                    'Collection Insert Error',
                    'DML_ERROR',
                    'Failed to create Collection__c for Account reference: ' +
                    result.account +
                    ' | Invoice: ' + result.invoice +
                    ' | Error: ' + errorMessage,
                    COLLECTION_API,
                    requestBody,
                    '422'
                );
            }
        }
    }
    
    //Combines all SaveResult errors into one readable message.
    private static String getSaveResultErrorMessage(Database.SaveResult saveResult){
        
        List<String> errorMessages = new List<String>();
        for (Database.Error errorRecord : saveResult.getErrors()) {
            errorMessages.add(errorRecord.getMessage());
        }
        
        return String.join(errorMessages, ' | ');
    }
    
    //Calculates consolidated success and failure counts.
    private static void calculateResponseCounts(BulkCollectionResponse response){
        
        response.successCount = 0;
        response.failureCount = 0;
        
        for (ResultItem result : response.results) {
            if (result.success == 'Created') {
                response.successCount++;
            } else {
                response.failureCount++;
            }
        }
    }
    
    // Sends the response while preserving the required outer JSON field order.
    private static void sendResponse(Integer statusCode,BulkCollectionResponse response,String statusMessage){
        
        RestContext.response.statusCode = statusCode;
        
        if (String.isNotBlank(statusMessage)) {
            RestContext.response.headers.put('Status-Message',statusMessage);
        }
        
        String jsonResponse = '{';
        jsonResponse += '"totalRecords":' + response.totalRecords + ',';
        jsonResponse += '"successCount":' + response.successCount + ',';
        jsonResponse += '"failureCount":' + response.failureCount + ',';
        jsonResponse += '"results":' + JSON.serialize(response.results);
        jsonResponse += '}';
        
        RestContext.response.responseBody = Blob.valueOf(jsonResponse);
        RestContext.response.headers.put('Content-Type','application/json');
        
    }
}