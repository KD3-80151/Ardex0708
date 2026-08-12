/**
 * @description Creates Invoice, Order Product and Invoice Line Item records
 * from SAP invoice payloads.
 * @author Util Team-Ms
 * @lastModified 2026-08-06
 */
@RestResource(urlMapping='/InvoiceSyncWithSap/*')
global with sharing class InvoiceSyncWithSap {

    private static final Integer HTTP_OK = 200;
    private static final Integer HTTP_CREATED = 201;
    private static final Integer HTTP_BAD_REQUEST = 400;
    private static final Integer HTTP_INTERNAL_SERVER_ERROR = 500;

    private static final String CLASS_NAME = 'InvoiceSyncWithSap';
    private static final String METHOD_CREATE_INVOICES = CLASS_NAME + '.createInvoices';
    private static final String METHOD_DESERIALIZE_REQUEST = CLASS_NAME + '.deserializeInvoiceRequest';
    private static final String METHOD_VALIDATE_REQUESTS = CLASS_NAME + '.validateInvoiceRequests';
    private static final String METHOD_VALIDATE_ORDERS = CLASS_NAME + '.validateOrders';
    private static final String METHOD_VALIDATE_PRODUCTS = CLASS_NAME + '.validateProducts';
    private static final String METHOD_QUERY_ORDERS = CLASS_NAME + '.getOrdersByOrderNumber';
    private static final String METHOD_QUERY_PRODUCTS = CLASS_NAME + '.getProductsByProductCode';
    private static final String METHOD_QUERY_ORDER_ITEMS = CLASS_NAME + '.getExistingOrderItems';
    private static final String METHOD_INSERT_INVOICES = CLASS_NAME + '.insertInvoiceRecords';
    private static final String METHOD_INSERT_INVOICE_LINE_ITEMS = CLASS_NAME + '.insertInvoiceLineItems';

    private static final String MESSAGE_SUCCESS = 'Invoice and Invoice Line Items created successfully.';
    private static final String MESSAGE_FAILURE = 'Invoice creation failed.';

    private static final String MESSAGE_EMPTY_BODY = 'Invoice request body is empty.';
    private static final String MESSAGE_EMPTY_LIST = 'Invoice list is empty.';
    private static final String MESSAGE_INVALID_JSON = 'Invalid JSON format. Expected a JSON object or array.';
    private static final String MESSAGE_ORDER_REQUIRED = 'Order__c is mandatory for invoice creation.';
    private static final String MESSAGE_LINE_ORDER_REQUIRED = 'Order__c is mandatory for Invoice Line Item creation. SAP Line Item: ';
    private static final String MESSAGE_ORDER_NOT_FOUND = 'No Order record found for Order Number: ';
    private static final String MESSAGE_PRODUCT_CODE_REQUIRED = 'ProductCode is missing for SAP Line Item: ';
    private static final String MESSAGE_STATE_CODE_DOES_NOT_EXIST = 'State code does not exist: ';

    // Converts the numeric state code sent by SAP for the Sold-to address.
    private static final Map<String, String> SAP_TO_SF_STATE_CODE =
        new Map<String, String>{
            '26' => 'AN', '01' => 'AP', '02' => 'AR', '03' => 'AS',
            '04' => 'BR', '27' => 'CH', '33' => 'CG', '28' => 'DN',
            '29' => 'DN', '30' => 'DL', '05' => 'GA', '06' => 'GJ',
            '07' => 'HR', '08' => 'HP', '09' => 'JK', '34' => 'JH',
            '10' => 'KA', '11' => 'KL', '39' => 'LA', '31' => 'LD',
            '12' => 'MP', '13' => 'MH', '14' => 'MN', '15' => 'ML',
            '16' => 'MZ', '17' => 'NL', '18' => 'OD', '32' => 'PY',
            '19' => 'PB', '20' => 'RJ', '21' => 'SK', '22' => 'TN',
            '38' => 'TS', '23' => 'TR', '24' => 'UP', '36' => 'UK',
            '25' => 'WB'
        };

    @HttpPost
    global static void createInvoices() {
        String requestBody = getRequestBody();
        Savepoint savePoint = Database.setSavepoint();
        InvoiceProcessingResult processingResult = new InvoiceProcessingResult();

        try {
            List<InvoiceRequest> invoiceRequests = deserializeInvoiceRequest(requestBody);
            validateInvoiceRequests(invoiceRequests, requestBody);

            Set<String> orderNumbers = collectOrderNumbers(invoiceRequests);
            Set<String> productCodes = collectProductCodes(invoiceRequests);

            Map<String, Order> ordersByOrderNumber = getOrdersByOrderNumber(orderNumbers, requestBody);
            
            // Validate orders and collect failures
            List<InvoiceRequest> failedValidations = validateOrdersWithFailures(invoiceRequests, ordersByOrderNumber, requestBody);
            
            // If there are validation failures, build and send error response with HTTP 200
            if (!failedValidations.isEmpty()) {
                processingResult.failureCount = failedValidations.size();
                processingResult.failedInvoiceContexts.addAll(failedValidations);
                
                InvoiceResponse response = buildDetailedErrorResponseWithContexts(
                    HTTP_BAD_REQUEST,
                    MESSAGE_FAILURE,
                    failedValidations
                );
                // Send with HTTP 200 so MuleSoft doesn't treat it as an error
                writeResponse(HTTP_OK, response);
                return;
            }

            Map<String, Product2> productsByProductCode = getProductsByProductCode(productCodes, requestBody);
            
            // Validate products and collect failures
            failedValidations = validateProductsWithFailures(invoiceRequests, productsByProductCode, requestBody);
            if (!failedValidations.isEmpty()) {
                processingResult.failureCount = failedValidations.size();
                processingResult.failedInvoiceContexts.addAll(failedValidations);
                
                InvoiceResponse response = buildDetailedErrorResponseWithContexts(
                    HTTP_BAD_REQUEST,
                    MESSAGE_FAILURE,
                    failedValidations
                );
                writeResponse(HTTP_OK, response);
                return;
            }

            Map<String, OrderItem> orderItemsByKey = getExistingOrderItems(orderNumbers, productCodes, requestBody);
            
            // Validate order items and collect failures
            failedValidations = validateOrderItemsWithFailures(invoiceRequests, orderItemsByKey, requestBody);
            if (!failedValidations.isEmpty()) {
                processingResult.failureCount = failedValidations.size();
                processingResult.failedInvoiceContexts.addAll(failedValidations);
                
                InvoiceResponse response = buildDetailedErrorResponseWithContexts(
                    HTTP_BAD_REQUEST,
                    MESSAGE_FAILURE,
                    failedValidations
                );
                writeResponse(HTTP_OK, response);
                return;
            }

            // Build and insert invoices (single-step mapping from DTO + Order → SObject)
            List<Invoice__c> invoiceRecords = buildInvoiceRecords(invoiceRequests, ordersByOrderNumber);
            insertInvoiceRecords(invoiceRecords, requestBody, processingResult);

            // Build and insert line items
            List<LineItemContext> lineItemContexts = buildLineItemContexts(
                invoiceRequests,
                invoiceRecords,
                ordersByOrderNumber,
                productsByProductCode,
                orderItemsByKey
            );

            List<Invoice_Line_Item__c> invoiceLineItems = buildInvoiceLineItems(lineItemContexts);
            insertInvoiceLineItems(invoiceLineItems, requestBody, processingResult);

            // Build success response with detailed invoice data
            InvoiceResponse response = buildDetailedSuccessResponse(
                invoiceRequests, 
                invoiceRecords, 
                invoiceLineItems,
                processingResult
            );
            writeResponse(HTTP_CREATED, response);

        } catch (InvoiceSyncException validationException) {
            Database.rollback(savePoint);
            
            MuleSoftDebugLogsHandler.createDebugLog(
                'Validation Error',
                'VALIDATION_ERROR',
                validationException.getMessage(),
                METHOD_CREATE_INVOICES,
                requestBody,
                String.valueOf(HTTP_BAD_REQUEST)
            );
            
            InvoiceResponse response = buildDetailedErrorResponseWithContexts(
                HTTP_BAD_REQUEST,
                validationException.getMessage(),
                validationException.getInvoiceContexts()
            );
            writeResponse(HTTP_OK, response);
            
        } catch (InvoiceDmlException dmlException) {
            Database.rollback(savePoint);
            
            MuleSoftDebugLogsHandler.createDebugLog(
                'DML Error',
                'DML_ERROR',
                dmlException.getMessage(),
                METHOD_CREATE_INVOICES,
                requestBody,
                String.valueOf(HTTP_INTERNAL_SERVER_ERROR)
            );
            
            InvoiceResponse response = buildDetailedErrorResponseWithContexts(
                HTTP_INTERNAL_SERVER_ERROR,
                dmlException.getMessage(),
                dmlException.getInvoiceContexts()
            );
            writeResponse(HTTP_OK, response);
            
        } catch (DmlException dmlException) {
            Database.rollback(savePoint);
            
            MuleSoftDebugLogsHandler.createDebugLog(
                'DML Error',
                'DML_ERROR',
                dmlException.getMessage(),
                METHOD_CREATE_INVOICES,
                requestBody,
                String.valueOf(HTTP_INTERNAL_SERVER_ERROR)
            );
            
            InvoiceResponse response = buildGenericErrorResponse(
                HTTP_INTERNAL_SERVER_ERROR,
                MESSAGE_FAILURE + ' Database error: ' + dmlException.getMessage()
            );
            writeResponse(HTTP_OK, response);
            
        } catch (Exception unexpectedException) {
            Database.rollback(savePoint);

            MuleSoftDebugLogsHandler.createDebugLog(
                'Unexpected Error',
                'UNEXPECTED_ERROR',
                unexpectedException.getMessage() + ' | Stack Trace: ' + unexpectedException.getStackTraceString(),
                METHOD_CREATE_INVOICES,
                requestBody,
                String.valueOf(HTTP_INTERNAL_SERVER_ERROR)
            );

            InvoiceResponse response = buildGenericErrorResponse(
                HTTP_INTERNAL_SERVER_ERROR,
                MESSAGE_FAILURE + ' Unexpected error: ' + unexpectedException.getMessage()
            );
            writeResponse(HTTP_OK, response);
        }
    }

    // ========== REQUEST BODY & DESERIALIZATION ==========

    private static String getRequestBody() {
        Blob requestBodyBlob = RestContext.request.requestBody;
        return requestBodyBlob == null ? null : requestBodyBlob.toString();
    }

    private static List<InvoiceRequest> deserializeInvoiceRequest(String requestBody) {
        if (String.isBlank(requestBody)) {
            logAndThrowValidationError(
                'Empty Request Body',
                'VALIDATION_ERROR',
                MESSAGE_EMPTY_BODY,
                METHOD_DESERIALIZE_REQUEST,
                requestBody,
                null
            );
        }

        try {
            Object parsedRequest = JSON.deserializeUntyped(requestBody);
            List<Object> rawInvoiceRecords = convertToRawInvoiceList(parsedRequest);

            if (rawInvoiceRecords.isEmpty()) {
                logAndThrowValidationError(
                    'Empty Invoice List',
                    'VALIDATION_ERROR',
                    MESSAGE_EMPTY_LIST,
                    METHOD_DESERIALIZE_REQUEST,
                    requestBody,
                    null
                );
            }

            return mapInvoiceRequests(rawInvoiceRecords);
        } catch (InvoiceSyncException validationException) {
            throw validationException;
        } catch (Exception parseException) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'Invalid Invoice JSON',
                'JSON_PARSE_ERROR',
                parseException.getMessage(),
                METHOD_DESERIALIZE_REQUEST,
                requestBody,
                String.valueOf(HTTP_BAD_REQUEST)
            );

            throw new InvoiceSyncException(
                'Invalid invoice request: ' + parseException.getMessage(),
                null
            );
        }
    }

    private static List<Object> convertToRawInvoiceList(Object parsedRequest) {
        if (parsedRequest instanceof List<Object>) {
            return (List<Object>) parsedRequest;
        }

        if (parsedRequest instanceof Map<String, Object>) {
            return new List<Object>{ parsedRequest };
        }

        throw new InvoiceSyncException(MESSAGE_INVALID_JSON, null);
    }

    private static List<InvoiceRequest> mapInvoiceRequests(List<Object> rawInvoiceRecords) {
        List<InvoiceRequest> invoiceRequests = new List<InvoiceRequest>();

        for (Object rawInvoiceRecord : rawInvoiceRecords) {
            if (!(rawInvoiceRecord instanceof Map<String, Object>)) {
                throw new InvoiceSyncException(
                    'Each invoice entry must be a JSON object.',
                    null
                );
            }

            invoiceRequests.add(mapInvoiceRequest((Map<String, Object>) rawInvoiceRecord));
        }

        return invoiceRequests;
    }

    private static InvoiceRequest mapInvoiceRequest(Map<String, Object> invoiceData) {
        InvoiceRequest invoiceRequest = new InvoiceRequest();

        invoiceRequest.sapInvoiceNumber = getStringValue(invoiceData, 'sapInvoiceNumber');
        invoiceRequest.amount = getDecimalValue(invoiceData, 'totalAmount');
        invoiceRequest.invoiceDate = getDateValue(invoiceData, 'invoiceDate');
        invoiceRequest.orderNumber = getStringValue(invoiceData, 'salesorderNumber');
        invoiceRequest.poDate = getDateValue(invoiceData, 'poDate');
        invoiceRequest.poNumber = getStringValue(invoiceData, 'poNumber');
        
        Map<String, Object> soldToAddress = (Map<String, Object>) invoiceData.get('soldToAddress');
        
           if (soldToAddress != null) {
        invoiceRequest.soldToStreet = getStringValue(soldToAddress, 'street');
        invoiceRequest.soldToCity = getStringValue(soldToAddress, 'city');
        invoiceRequest.soldToStateCode = getStringValue(soldToAddress, 'stateCode');
        invoiceRequest.soldToPostalCode = getStringValue(soldToAddress, 'postalCode');
        invoiceRequest.soldToCountryCode = getStringValue(soldToAddress, 'countryCode');
    }   
        invoiceRequest.lineItems = mapInvoiceLineItemRequests(invoiceData.get('lineItems'));

        return invoiceRequest;
    }

    private static List<InvoiceLineItemRequest> mapInvoiceLineItemRequests(Object rawLineItems) {
        List<InvoiceLineItemRequest> lineItems = new List<InvoiceLineItemRequest>();

        if (rawLineItems == null) {
            return lineItems;
        }

        if (!(rawLineItems instanceof List<Object>)) {
            throw new InvoiceSyncException(
                'lineItems must be a JSON array.',
                null
            );
        }

        for (Object rawLineItem : (List<Object>) rawLineItems) {
            if (!(rawLineItem instanceof Map<String, Object>)) {
                throw new InvoiceSyncException(
                    'Each line item must be a JSON object.',
                    null
                );
            }

            Map<String, Object> lineItemData = (Map<String, Object>) rawLineItem;

            InvoiceLineItemRequest lineItem = new InvoiceLineItemRequest();
            
            lineItem.sapLineItemId = getStringValue(lineItemData, 'sapLineItemId');
            lineItem.productCode = getStringValue(lineItemData, 'productCode');
            lineItem.orderNumber = getStringValue(lineItemData, 'lineItemorderNumber');
            lineItem.quantity = getDecimalValue(lineItemData, 'quantity');
            lineItem.amount = getDecimalValue(lineItemData, 'lineItemAmount');

            lineItems.add(lineItem);
        }

        return lineItems;
    }

    // ========== VALIDATION ==========

    private static void validateInvoiceRequests(List<InvoiceRequest> invoiceRequests, String requestBody) {
        for (Integer invoiceIndex = 0; invoiceIndex < invoiceRequests.size(); invoiceIndex++) {
            InvoiceRequest invoiceRequest = invoiceRequests[invoiceIndex];

            if (invoiceRequest == null) {
                logAndThrowValidationError(
                    'Invalid Invoice Request',
                    'VALIDATION_ERROR',
                    'Invoice request cannot be null at index: ' + invoiceIndex,
                    METHOD_VALIDATE_REQUESTS,
                    requestBody,
                    null
                );
            }
            
            if (String.isBlank(invoiceRequest.sapInvoiceNumber)) {
                logAndThrowValidationError(
                    'Missing SAP Invoice Number',
                    'VALIDATION_ERROR',
                    'SAP Invoice Number is mandatory for invoice creation. Request index: ' + invoiceIndex,
                    METHOD_VALIDATE_REQUESTS,
                    requestBody,
                    invoiceRequest
                );
            }

            if (String.isBlank(invoiceRequest.orderNumber)) {
                logAndThrowValidationError(
                    'Missing Order Number',
                    'VALIDATION_ERROR',
                    MESSAGE_ORDER_REQUIRED + ' Request index: ' + invoiceIndex,
                    METHOD_VALIDATE_REQUESTS,
                    requestBody,
                    invoiceRequest
                );
            }

            invoiceRequest.orderNumber = invoiceRequest.orderNumber.trim();
            invoiceRequest.soldToStateCode = mapSapSoldToStateCode(
                invoiceRequest.soldToStateCode,
                requestBody,
                invoiceRequest
            );
            validateInvoiceLineItemRequests(invoiceRequest.lineItems, requestBody, invoiceRequest);
        }
    }

    private static void validateInvoiceLineItemRequests(
        List<InvoiceLineItemRequest> lineItems,
        String requestBody,
        InvoiceRequest parentInvoice
    ) {
        for (InvoiceLineItemRequest lineItem : lineItems) {
            String sapLineItemId = String.isBlank(lineItem.sapLineItemId) ? 'Unknown' : lineItem.sapLineItemId;

            if (String.isBlank(lineItem.orderNumber)) {
                logAndThrowValidationError(
                    'Missing Line Item Order',
                    'VALIDATION_ERROR',
                    MESSAGE_LINE_ORDER_REQUIRED + sapLineItemId,
                    METHOD_VALIDATE_REQUESTS,
                    requestBody,
                    parentInvoice
                );
            }
            
            if (String.isBlank(lineItem.sapLineItemId)) {
            logAndThrowValidationError(
                'Missing SAP Line Item ID',
                'VALIDATION_ERROR',
                'SAP Line Item Number is mandatory for Invoice Line Item creation.',
                METHOD_VALIDATE_REQUESTS,
                requestBody,
                parentInvoice
            );
        }

            if (String.isBlank(lineItem.productCode)) {
                logAndThrowValidationError(
                    'Missing Product Code',
                    'VALIDATION_ERROR',
                    MESSAGE_PRODUCT_CODE_REQUIRED + sapLineItemId,
                    METHOD_VALIDATE_REQUESTS,
                    requestBody,
                    parentInvoice
                );
            }

            lineItem.orderNumber = lineItem.orderNumber.trim();
            lineItem.productCode = lineItem.productCode.trim();
        }
    }

    // ========== COLLECTION HELPERS ==========

    private static Set<String> collectOrderNumbers(List<InvoiceRequest> invoiceRequests) {
        Set<String> orderNumbers = new Set<String>();

        for (InvoiceRequest invoiceRequest : invoiceRequests) {
            orderNumbers.add(invoiceRequest.orderNumber);
//from the payload: Order number exists : based on that orderitem will get and tag 
            for (InvoiceLineItemRequest lineItem : invoiceRequest.lineItems) {
                orderNumbers.add(lineItem.orderNumber);
            }
        }

        return orderNumbers;
    }

    private static Set<String> collectProductCodes(List<InvoiceRequest> invoiceRequests) {
        Set<String> productCodes = new Set<String>();

        for (InvoiceRequest invoiceRequest : invoiceRequests) {
            for (InvoiceLineItemRequest lineItem : invoiceRequest.lineItems) {
                productCodes.add(lineItem.productCode);
            }
        }

        return productCodes;
    }

    // ========== SOQL QUERIES ==========

    private static Map<String, Order> getOrdersByOrderNumber(Set<String> orderNumbers, String requestBody) {
        Map<String, Order> ordersByOrderNumber = new Map<String, Order>();

        if (orderNumbers.isEmpty()) {
            return ordersByOrderNumber;
        }

        try {
            for (Order orderRecord : [
                SELECT Id, OrderNumber, Pricebook2Id, AccountId, CurrencyIsoCode,
                    Account.GST_Number__c,
                    Account.ShippingStreet,
                    Account.ShippingCity,
                    Account.ShippingStateCode,
                    Account.ShippingPostalCode,
                    Account.ShippingCountryCode
                FROM Order
                WHERE OrderNumber IN :orderNumbers
            ]) {
                ordersByOrderNumber.put(orderRecord.OrderNumber, orderRecord);
            }
        } catch (Exception queryException) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'Order Query Error',
                'QUERY_ERROR',
                queryException.getMessage() + ' | Stack Trace: ' + queryException.getStackTraceString(),
                METHOD_QUERY_ORDERS,
                requestBody,
                String.valueOf(HTTP_INTERNAL_SERVER_ERROR)
            );

            throw queryException;
        }

        return ordersByOrderNumber;
    }

    private static Map<String, Product2> getProductsByProductCode(Set<String> productCodes, String requestBody) {
        Map<String, Product2> productsByProductCode = new Map<String, Product2>();

        if (productCodes.isEmpty()) {
            return productsByProductCode;
        }

        try {
            for (Product2 productRecord : [
                SELECT Id, ProductCode
                FROM Product2
                WHERE ProductCode IN :productCodes
            ]) {
                productsByProductCode.put(productRecord.ProductCode, productRecord);
            }
        } catch (Exception queryException) {
            MuleSoftDebugLogsHandler.createDebugLog(
                'Product Query Error',
                'QUERY_ERROR',
                queryException.getMessage() + ' | Stack Trace: ' + queryException.getStackTraceString(),
                METHOD_QUERY_PRODUCTS,
                requestBody,
                String.valueOf(HTTP_INTERNAL_SERVER_ERROR)
            );

            throw queryException;
        }

        return productsByProductCode;
    }

    private static Map<String, OrderItem> getExistingOrderItems(
        Set<String> orderNumbers,
        Set<String> productCodes,
        String requestBody
    ) {
        Map<String, OrderItem> orderItemsByKey = new Map<String, OrderItem>();

        for (OrderItem orderItem : [
            SELECT Id,
                Order.OrderNumber,
                Product2.ProductCode
            FROM OrderItem
            WHERE Order.OrderNumber IN :orderNumbers
            AND Product2.ProductCode IN :productCodes
        ]) {
            orderItemsByKey.put(
                buildOrderItemKey(orderItem.Order.OrderNumber, orderItem.Product2.ProductCode),
                orderItem
            );
        }

        return orderItemsByKey;
    }

    // ========== VALIDATION WITH FAILURE COLLECTION ==========

    private static List<InvoiceRequest> validateOrdersWithFailures(
        List<InvoiceRequest> invoiceRequests,
        Map<String, Order> ordersByOrderNumber,
        String requestBody
    ) {
        List<InvoiceRequest> failedInvoices = new List<InvoiceRequest>();

        for (InvoiceRequest invoiceRequest : invoiceRequests) {
            Order matchedOrder = ordersByOrderNumber.get(invoiceRequest.orderNumber);

            if (matchedOrder == null) {
                invoiceRequest.validationError = MESSAGE_ORDER_NOT_FOUND + invoiceRequest.orderNumber;
                failedInvoices.add(invoiceRequest);
                
                MuleSoftDebugLogsHandler.createDebugLog(
                    'Order Not Found',
                    'DATA_NOT_FOUND_ERROR',
                    MESSAGE_ORDER_NOT_FOUND + invoiceRequest.orderNumber,
                    METHOD_VALIDATE_ORDERS,
                    requestBody,
                    String.valueOf(HTTP_BAD_REQUEST)
                );
                continue;
            }

            for (InvoiceLineItemRequest lineItem : invoiceRequest.lineItems) {
                Order lineOrder = ordersByOrderNumber.get(lineItem.orderNumber);

                if (lineOrder == null) {
                    invoiceRequest.validationError = MESSAGE_ORDER_NOT_FOUND + lineItem.orderNumber;
                    failedInvoices.add(invoiceRequest);
                    
                    MuleSoftDebugLogsHandler.createDebugLog(
                        'Order Not Found',
                        'DATA_NOT_FOUND_ERROR',
                        MESSAGE_ORDER_NOT_FOUND + lineItem.orderNumber,
                        METHOD_VALIDATE_ORDERS,
                        requestBody,
                        String.valueOf(HTTP_BAD_REQUEST)
                    );
                    break;
                }
            }
        }

        return failedInvoices;
    }

    private static List<InvoiceRequest> validateProductsWithFailures(
        List<InvoiceRequest> invoiceRequests,
        Map<String, Product2> productsByProductCode,
        String requestBody
    ) {
        List<InvoiceRequest> failedInvoices = new List<InvoiceRequest>();

        for (InvoiceRequest invoiceRequest : invoiceRequests) {
            for (InvoiceLineItemRequest lineItem : invoiceRequest.lineItems) {
                if (!productsByProductCode.containsKey(lineItem.productCode)) {
                    invoiceRequest.validationError = 'No Product record found for Product Code: ' + lineItem.productCode;
                    failedInvoices.add(invoiceRequest);
                    
                    MuleSoftDebugLogsHandler.createDebugLog(
                        'Product Not Found',
                        'DATA_NOT_FOUND_ERROR',
                        'No Product record found for Product Code: ' + lineItem.productCode,
                        METHOD_VALIDATE_PRODUCTS,
                        requestBody,
                        String.valueOf(HTTP_BAD_REQUEST)
                    );
                    break;
                }
            }
        }

        return failedInvoices;
    }

    private static List<InvoiceRequest> validateOrderItemsWithFailures(
        List<InvoiceRequest> invoiceRequests,
        Map<String, OrderItem> orderItemsByKey,
        String requestBody
    ) {
        List<InvoiceRequest> failedInvoices = new List<InvoiceRequest>();

        for (InvoiceRequest invoiceRequest : invoiceRequests) {
            for (InvoiceLineItemRequest lineItem : invoiceRequest.lineItems) {
                String key = buildOrderItemKey(lineItem.orderNumber, lineItem.productCode);

                if (!orderItemsByKey.containsKey(key)) {
                    String errorMsg = 'Order Product not found for Order Number: ' + lineItem.orderNumber +
                        ' and Product Code: ' + lineItem.productCode;
                    invoiceRequest.validationError = errorMsg;
                    failedInvoices.add(invoiceRequest);
                    
                    MuleSoftDebugLogsHandler.createDebugLog(
                        'Order Product Not Found',
                        'DATA_NOT_FOUND_ERROR',
                        errorMsg,
                        METHOD_QUERY_ORDER_ITEMS,
                        requestBody,
                        String.valueOf(HTTP_BAD_REQUEST)
                    );
                    break;
                }
            }
        }

        return failedInvoices;
    }

    private static String buildOrderItemKey(String orderNumber, String productCode) {
        return orderNumber + '|' + productCode;
    }

    // ========== SINGLE-STEP SOBJECT BUILDING (MERGED MAPPING) ==========

    /**
     * @description Builds Invoice__c records in a single step by combining
     * DTO fields (from JSON) and Order fields (from SOQL) into one mapping.
     * Previously this was split across mapRequestFields() and mapOrderFields().
     */
    private static List<Invoice__c> buildInvoiceRecords(
        List<InvoiceRequest> invoiceRequests,
        Map<String, Order> ordersByOrderNumber
    ) {
        List<Invoice__c> invoiceRecords = new List<Invoice__c>();

        for (InvoiceRequest invoiceRequest : invoiceRequests) {
            Order matchedOrder = ordersByOrderNumber.get(invoiceRequest.orderNumber);

            // Single-step mapping: DTO fields + Order fields → Invoice__c
            Invoice__c invoiceRecord = new Invoice__c(
                // Fields from JSON request (DTO)
                SAP_Invoice_Number__c = invoiceRequest.sapInvoiceNumber,
                Amount__c = invoiceRequest.amount,
                Inv_Date__c = invoiceRequest.invoiceDate,
                PO_Date__c = invoiceRequest.poDate,
                PO_No__c = invoiceRequest.poNumber,
                Sold_to_Address__Street__s = invoiceRequest.soldToStreet,
                Sold_to_Address__City__s = invoiceRequest.soldToCity,
                Sold_to_Address__StateCode__s = invoiceRequest.soldToStateCode,
                Sold_to_Address__PostalCode__s = invoiceRequest.soldToPostalCode,
                Sold_to_Address__CountryCode__s = invoiceRequest.soldToCountryCode,
                Reverse_Charge_Applicable__c = 'N',

                // Fields from Order record (SOQL)
                Order__c = matchedOrder.Id,
                CurrencyIsoCode = matchedOrder.CurrencyIsoCode,
                Sold_to_GSTIN__c = matchedOrder.Account.GST_Number__c,
                Ship_to_Address__Street__s = matchedOrder.Account.ShippingStreet,
                Ship_to_Address__City__s = matchedOrder.Account.ShippingCity,
                Ship_to_Address__StateCode__s = matchedOrder.Account.ShippingStateCode,
                Ship_to_Address__PostalCode__s = matchedOrder.Account.ShippingPostalCode,
                Ship_to_Address__CountryCode__s = matchedOrder.Account.ShippingCountryCode
            );

            invoiceRecords.add(invoiceRecord);
        }

        return invoiceRecords;
    }

    private static List<LineItemContext> buildLineItemContexts(
        List<InvoiceRequest> invoiceRequests,
        List<Invoice__c> invoiceRecords,
        Map<String, Order> ordersByOrderNumber,
        Map<String, Product2> productsByProductCode,
        Map<String, OrderItem> orderItemsByKey
    ) {
        List<LineItemContext> lineItemContexts = new List<LineItemContext>();

        for (Integer invoiceIndex = 0; invoiceIndex < invoiceRequests.size(); invoiceIndex++) {
            InvoiceRequest invoiceRequest = invoiceRequests[invoiceIndex];
            Invoice__c invoiceRecord = invoiceRecords[invoiceIndex];

            for (InvoiceLineItemRequest lineItem : invoiceRequest.lineItems) {
                Order matchedOrder = ordersByOrderNumber.get(lineItem.orderNumber);

                LineItemContext context = new LineItemContext();
                context.invoiceRecord = invoiceRecord;
                context.invoiceRequest = invoiceRequest;
                context.lineItemRequest = lineItem;
                context.orderRecord = matchedOrder;
                context.orderItemRecord = orderItemsByKey.get(
                    buildOrderItemKey(lineItem.orderNumber, lineItem.productCode)
                );

                lineItemContexts.add(context);
            }
        }

        return lineItemContexts;
    }

    private static List<Invoice_Line_Item__c> buildInvoiceLineItems(List<LineItemContext> lineItemContexts) {
        List<Invoice_Line_Item__c> invoiceLineItems = new List<Invoice_Line_Item__c>();

        for (LineItemContext context : lineItemContexts) {
            invoiceLineItems.add(
                new Invoice_Line_Item__c(
                    Invoice__c = context.invoiceRecord.Id,
                    Order_Product__c = context.orderItemRecord.Id,
                    SAP_Line_Item_Id__c = context.lineItemRequest.sapLineItemId,
                    Others_SAC__c = context.lineItemRequest.quantity,
                    Amount__c = context.lineItemRequest.amount
                )
            );
        }

        return invoiceLineItems;
    }

    // ========== SOLD-TO STATE MAPPING ==========

    private static String mapSapSoldToStateCode(
        String sapStateCode,
        String requestBody,
        InvoiceRequest invoiceRequest
    ) {
        if (String.isBlank(sapStateCode)) {
            return null;
        }

        String normalizedSapStateCode = sapStateCode.trim();
        if (SAP_TO_SF_STATE_CODE.containsKey(normalizedSapStateCode)) {
            return SAP_TO_SF_STATE_CODE.get(normalizedSapStateCode);
        }

        String errorMessage = MESSAGE_STATE_CODE_DOES_NOT_EXIST + normalizedSapStateCode;
        invoiceRequest.validationError = errorMessage;

        logAndThrowValidationError(
            'State Not Available',
            'VALIDATION_ERROR',
            errorMessage,
            METHOD_VALIDATE_REQUESTS,
            requestBody,
            invoiceRequest
        );

        return null;
    }

    // ========== DML INSERT ==========

    private static void insertInvoiceRecords(
        List<Invoice__c> invoiceRecords, 
        String requestBody,
        InvoiceProcessingResult processingResult
    ) {
        insertRecords(invoiceRecords, 'Invoice Insert Error', METHOD_INSERT_INVOICES, requestBody, processingResult);
    }

    private static void insertInvoiceLineItems(
        List<Invoice_Line_Item__c> invoiceLineItems, 
        String requestBody,
        InvoiceProcessingResult processingResult
    ) {
        insertRecords(invoiceLineItems, 'Invoice Line Item Insert Error', METHOD_INSERT_INVOICE_LINE_ITEMS, requestBody, processingResult);
    }

    private static void insertRecords(
        List<SObject> recordsToInsert, 
        String errorCode, 
        String methodName, 
        String requestBody,
        InvoiceProcessingResult processingResult
    ) {
        if (recordsToInsert.isEmpty()) return;

        Database.SaveResult[] results = Database.insert(recordsToInsert, false);
        List<String> errorMessages = new List<String>();
        Integer successCount = 0;
        Integer failureCount = 0;

        for (Integer recordIndex = 0; recordIndex < results.size(); recordIndex++) {
            if (results[recordIndex].isSuccess()) {
                successCount++;
                processingResult.successCount++;
                
                if (recordsToInsert[recordIndex] instanceof Invoice__c) {
                    processingResult.createdInvoiceIds.add(results[recordIndex].getId());
                } else if (recordsToInsert[recordIndex] instanceof Invoice_Line_Item__c) {
                    processingResult.createdLineItemIds.add(results[recordIndex].getId());
                }
                
                continue;
            }

            failureCount++;
            processingResult.failureCount++;

            for (Database.Error errorDetail : results[recordIndex].getErrors()) {
                String errorMsg = 'Record Index: ' + recordIndex +
                    ' | Status Code: ' + errorDetail.getStatusCode() +
                    ' | Fields: ' + String.valueOf(errorDetail.getFields()) +
                    ' | Message: ' + errorDetail.getMessage();
                errorMessages.add(errorMsg);
                processingResult.errorMessages.add(errorMsg);
            }
        }

        if (!errorMessages.isEmpty()) {
            String errorMessage = String.join(errorMessages, ' || ');

            MuleSoftDebugLogsHandler.createDebugLog(
                errorCode,
                'DML_ERROR',
                errorMessage,
                methodName,
                requestBody,
                String.valueOf(HTTP_INTERNAL_SERVER_ERROR)
            );

            throw new InvoiceDmlException(errorMessage, processingResult.failedInvoiceContexts);
        }
    }

    // ========== UTILITY METHODS ==========

    private static void logAndThrowValidationError(
        String errorCode,
        String errorType,
        String errorMessage,
        String methodName,
        String requestBody,
        InvoiceRequest invoiceContext
    ) {
        if (invoiceContext != null) {
            invoiceContext.validationError = errorMessage;
        }

        MuleSoftDebugLogsHandler.createDebugLog(
            errorCode,
            errorType,
            errorMessage,
            methodName,
            requestBody,
            String.valueOf(HTTP_BAD_REQUEST)
        );

        List<InvoiceRequest> contexts = new List<InvoiceRequest>();
        if (invoiceContext != null) {
            contexts.add(invoiceContext);
        }
        throw new InvoiceSyncException(errorMessage, contexts);
    }

    private static String getStringValue(Map<String, Object> recordData, String fieldName) {
        Object fieldValue = recordData.get(fieldName);
        return fieldValue == null ? null : String.valueOf(fieldValue).trim();
    }

    private static Decimal getDecimalValue(Map<String, Object> recordData, String fieldName) {
        String fieldValue = getStringValue(recordData, fieldName);
        return String.isBlank(fieldValue) ? null : Decimal.valueOf(fieldValue);
    }

    private static Date getDateValue(Map<String, Object> recordData, String fieldName) {
        String fieldValue = getStringValue(recordData, fieldName);

        if (String.isBlank(fieldValue)) {
            return null;
        }

        if (fieldValue.length() == 8 && !fieldValue.contains('-')) {
            return parseSapDate(fieldValue);
        }

        return Date.valueOf(fieldValue);
    }

    private static Date parseSapDate(String sapDateValue) {
        Integer year = Integer.valueOf(sapDateValue.substring(0, 4));
        Integer month = Integer.valueOf(sapDateValue.substring(4, 6));
        Integer day = Integer.valueOf(sapDateValue.substring(6, 8));
        return Date.newInstance(year, month, day);
    }

    private static void createDebugLog(
        String errorCode,
        String errorType,
        String errorMessage,
        String methodName,
        String requestBody,
        Integer statusCode
    ) {
        MuleSoftDebugLogsHandler.createDebugLog(
            errorCode,
            errorType,
            errorMessage,
            methodName,
            requestBody,
            String.valueOf(statusCode)
        );
    }

    private static void saveDebugLogs() {
        try {
            MuleSoftDebugLogsHandler.saveDebugLogs();
        } catch (Exception logException) {
            System.debug(
                LoggingLevel.ERROR,
                'Failed to save MuleSoft debug logs: ' + logException.getMessage()
            );
        }
    }

    // ========== RESPONSE BUILDING ==========

    private static InvoiceResponse buildDetailedSuccessResponse(
        List<InvoiceRequest> invoiceRequests,
        List<Invoice__c> invoiceRecords,
        List<Invoice_Line_Item__c> invoiceLineItems,
        InvoiceProcessingResult processingResult
    ) {
        InvoiceResponse response = new InvoiceResponse();
        response.success = true;
        response.message = MESSAGE_SUCCESS;
        response.totalRecords = invoiceRequests.size();
        response.successCount = processingResult.successCount;
        response.failureCount = processingResult.failureCount;
        response.results = new List<InvoiceResult>();

        Map<Id, List<Invoice_Line_Item__c>> lineItemsByInvoice = new Map<Id, List<Invoice_Line_Item__c>>();
        for (Invoice_Line_Item__c lineItem : invoiceLineItems) {
            Id invoiceId = lineItem.Invoice__c;
            if (!lineItemsByInvoice.containsKey(invoiceId)) {
                lineItemsByInvoice.put(invoiceId, new List<Invoice_Line_Item__c>());
            }
            lineItemsByInvoice.get(invoiceId).add(lineItem);
        }

        for (Integer i = 0; i < invoiceRequests.size(); i++) {
            InvoiceRequest request = invoiceRequests[i];
            Invoice__c invoiceRecord = invoiceRecords[i];
            
            InvoiceResult result = new InvoiceResult();
            result.success = 'Created';
            result.invoice = request.sapInvoiceNumber;
            result.message = 'Invoice created successfully.';
            result.collectionId = invoiceRecord.Id;
            result.sapCollectionNumber = request.sapInvoiceNumber;
            result.account = request.orderNumber;
            
            result.lineItems = new List<LineItemDetail>();
            List<Invoice_Line_Item__c> lineItems = lineItemsByInvoice.get(invoiceRecord.Id);
            
            for (InvoiceLineItemRequest lineItemRequest : request.lineItems) {
                LineItemDetail lineItemDetail = new LineItemDetail();
                lineItemDetail.sapLineItemId = lineItemRequest.sapLineItemId;
                lineItemDetail.orderNumber = lineItemRequest.orderNumber;
                lineItemDetail.productCode = lineItemRequest.productCode;
                lineItemDetail.status = 'Created';
                lineItemDetail.invoiceLineItemId = null;
                
                if (lineItems != null) {
                    for (Invoice_Line_Item__c insertedLineItem : lineItems) {
                        if (insertedLineItem.SAP_Line_Item_Id__c == lineItemRequest.sapLineItemId) {
                            lineItemDetail.invoiceLineItemId = insertedLineItem.Id;
                            break;
                        }
                    }
                }
                
                result.lineItems.add(lineItemDetail);
            }
            
            response.results.add(result);
        }

        return response;
    }

    private static InvoiceResponse buildDetailedErrorResponseWithContexts(
        Integer statusCode,
        String message,
        List<InvoiceRequest> failedInvoiceContexts
    ) {
        InvoiceResponse response = new InvoiceResponse();
        response.success = false;
        response.message = message;
        response.totalRecords = 0;
        response.successCount = 0;
        response.failureCount = 0;
        response.results = new List<InvoiceResult>();

        if (failedInvoiceContexts != null && !failedInvoiceContexts.isEmpty()) {
            response.totalRecords = failedInvoiceContexts.size();
            response.failureCount = failedInvoiceContexts.size();

            // Return the validation reason at the response level as well as per invoice.
            if (String.isNotBlank(failedInvoiceContexts[0].validationError)) {
                response.message = failedInvoiceContexts[0].validationError;
            }
            
            for (InvoiceRequest failedContext : failedInvoiceContexts) {
                InvoiceResult result = new InvoiceResult();
                result.success = 'Failed';
                result.invoice = failedContext.sapInvoiceNumber;
                result.message = String.isNotBlank(failedContext.validationError)
                    ? failedContext.validationError
                    : message;
                result.collectionId = null;
                result.sapCollectionNumber = failedContext.sapInvoiceNumber;
                result.account = failedContext.orderNumber;
                result.lineItems = new List<LineItemDetail>();

                for (InvoiceLineItemRequest lineItem : failedContext.lineItems) {
                    LineItemDetail lineItemDetail = new LineItemDetail();
                    lineItemDetail.sapLineItemId = lineItem.sapLineItemId;
                    lineItemDetail.orderNumber = lineItem.orderNumber;
                    lineItemDetail.productCode = lineItem.productCode;
                    lineItemDetail.invoiceLineItemId = null;
                    lineItemDetail.status = 'Failed';
                    result.lineItems.add(lineItemDetail);
                }

                response.results.add(result);
            }
        }

        return response;
    }

    private static InvoiceResponse buildGenericErrorResponse(Integer statusCode, String errorMessage) {
        InvoiceResponse response = new InvoiceResponse();
        response.success = false;
        response.message = errorMessage;
        response.totalRecords = 0;
        response.successCount = 0;
        response.failureCount = 0;
        response.results = new List<InvoiceResult>();
        return response;
    }

    private static void writeResponse(Integer statusCode, InvoiceResponse response) {
        saveDebugLogs();

        System.debug('=== InvoiceSyncWithSap Response Status Code: ' + statusCode);
        System.debug('=== InvoiceSyncWithSap Response Body: ' + JSON.serialize(response));

        RestResponse restResponse = RestContext.response;
        restResponse.statusCode = statusCode;
        restResponse.addHeader('Content-Type', 'application/json');
        restResponse.responseBody = Blob.valueOf(JSON.serialize(response));
    }

    // ========== EXCEPTION CLASSES ==========

    private class InvoiceSyncException extends Exception {
        private List<InvoiceRequest> invoiceContexts;

        public InvoiceSyncException(String message, List<InvoiceRequest> contexts) {
            this.setMessage(message);
            this.invoiceContexts = contexts;
        }

        public List<InvoiceRequest> getInvoiceContexts() {
            return invoiceContexts != null ? invoiceContexts : new List<InvoiceRequest>();
        }
    }

    private class InvoiceDmlException extends Exception {
        private List<InvoiceRequest> invoiceContexts;

        public InvoiceDmlException(String message, List<InvoiceRequest> contexts) {
            this.setMessage(message);
            this.invoiceContexts = contexts;
        }

        public List<InvoiceRequest> getInvoiceContexts() {
            return invoiceContexts != null ? invoiceContexts : new List<InvoiceRequest>();
        }
    }

    // ========== INNER CLASSES ==========

    private class InvoiceRequest {
        private String sapInvoiceNumber;
        private Decimal amount;
        private Date invoiceDate;
        private String orderNumber;
        private Date poDate;
        private String poNumber;
        private String soldToStreet;
        private String soldToCity;
        private String soldToStateCode;
        private String soldToPostalCode;
        private String soldToCountryCode;
        private List<InvoiceLineItemRequest> lineItems;
        private String validationError;
    }

    private class InvoiceLineItemRequest {
        private String sapLineItemId;
        private String productCode;
        private String orderNumber;
        private Decimal quantity;
        private Decimal amount;
    }

    private class LineItemContext {
        private Invoice__c invoiceRecord;
        private InvoiceRequest invoiceRequest;
        private InvoiceLineItemRequest lineItemRequest;
        private Order orderRecord;
        private OrderItem orderItemRecord;
    }

    private class InvoiceProcessingResult {
        private Integer successCount = 0;
        private Integer failureCount = 0;
        private List<Id> createdInvoiceIds = new List<Id>();
        private List<Id> createdLineItemIds = new List<Id>();
        private List<String> errorMessages = new List<String>();
        private List<Integer> failedRecordIndices = new List<Integer>();
        private List<InvoiceRequest> failedInvoiceContexts = new List<InvoiceRequest>();
    }

    // ========== RESPONSE CLASSES ==========

    global class InvoiceResponse {
        public Boolean success;
        public String message;
        public Integer totalRecords;
        public Integer successCount;
        public Integer failureCount;
        public List<InvoiceResult> results;
    }

    global class InvoiceResult {
        public String success;
        public String invoice;
        public String message;
        public Id collectionId;
        public String sapCollectionNumber;
        public String account;
        public List<LineItemDetail> lineItems;
    }

    global class LineItemDetail {
        public String sapLineItemId;
        public String orderNumber;
        public String productCode;
        public Id invoiceLineItemId;
        public String status;
    }
}