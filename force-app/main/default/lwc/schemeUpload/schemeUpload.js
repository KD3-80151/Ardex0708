import { LightningElement, track } from 'lwc';
import getPicklistValue from '@salesforce/apex/UtilityClass.getPicklistValue';
import createSchemes from '@salesforce/apex/UploadScheme.createSchemes';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class SchemeUpload extends LightningElement {
    @track headerErrorMessage='';
    @track errorRowNumbers=[];
    @track previewData = [];
    @track columns = [];
    @track submitClass = 'cst-btn slds-m-around_small';
    @track isSubmitDisabled = true;
    @track paginatedData=[];
    @track tempData = [];
    @track currentPage = 1;
    @track recordsExists = false;
    @track pageSize = 10;

    schemeTypeValues=[];
    productGroupValues=[];
    @track regionTypeValues = [];      
    @track regionLabelValues = [];      
    @track regionApiToLabel = {};       
    @track stateApiToLabel = {};        


    expectedHeaders = ['Scheme Type', 'Minimum Quantity', 'Maximum Quantity', 'Minimum Value', 'Maximum Value', 'Minimum Weight','Maximum Weight','Effective From','Effective To','Discount','Notes','Title','Product Group' , 'Applicable Country', 'Applicable State'];

    connectedCallback() {
        this.loadPicklist();
    }
    async loadPicklist() {
        debugger;
        try {
            const schemeTypes = await getPicklistValue({ objName: 'Scheme__c', fieldName: 'Scheme_Type__c' });
            console.log('Raw schemeTypes:', JSON.stringify(schemeTypes));
            this.schemeTypeValues = Object.values(schemeTypes); 
            console.log('Scheme Type:', JSON.stringify(this.schemeTypeValues));
        
            const productGroups = await getPicklistValue({ objName: 'Scheme__c', fieldName: 'Product_Group__c' });
            console.log('Raw productGroups:', JSON.stringify(productGroups));
            this.productGroupValues = Object.values(productGroups);

            // const regionTypes = await getPicklistValue({ objName: 'Scheme__c', fieldName: 'Region__c' });
            // console.log('Raw regionTypes:', JSON.stringify(regionTypes));
            // this.regionTypeValues = Object.values(regionTypes);
            // --- Country ---
            const countryGroup = await getPicklistValue({ objName: 'Scheme__c', fieldName: 'Region__CountryCode__s' });
            this.regionApiToLabel = Object.fromEntries(
                Object.entries(countryGroup).map(([label, api]) => [api.trim(), label.trim()])
            );

            this.regionTypeValues = Object.keys(this.regionApiToLabel); 
            this.regionLabelValues = Object.values(this.regionApiToLabel); 

            // --- State ---
            const stateGroup = await getPicklistValue({ objName: 'Scheme__c', fieldName: 'Region__StateCode__s' });
            this.stateApiToLabel = Object.fromEntries(
                Object.entries(stateGroup).map(([label, api]) => [api.trim(), label.trim()])
            );

        } catch (error) {
            console.error('Error loading picklist values:', error);
        }
    }

    downloadTemplate() {
        debugger;
        const headers = this.expectedHeaders.join(',');
        const csv = headers + '\n';
        const encodedUri = 'data:text/csv;charset=utf-8,' + encodeURIComponent(csv);
        const a = document.createElement('a');
        a.href = encodedUri;
        a.target = '_self';
        a.download = 'Scheme_Data.csv';
        document.body.appendChild(a);
        a.click();
        document.body.removeChild(a);
    }

    uploadTemplate() {
        debugger;
        const uploadFileComp = this.template.querySelector('.upload');
        //uploadFileComp.style.display = 'block';
       // uploadFileComp.value = null;
        uploadFileComp.click();
    }

    handleFileUpload(event) {
        debugger;
        //-- this.previewData = [];
        console.log('File upload.......');
        const file = event.target.files[0];
        if (file) {
            const reader = new FileReader();
            reader.onload = () => {
                const text = reader.result;
                this.parseCSV(text);
            };
            reader.readAsText(file);
            console.log('File selected:', file.name);
        }
    }

    parseCSV(text) {
        this.headerErrorMessage = '';
        this.errorRowNumbers = [];
        this.previewData = [];
        this.columns = [];
        this.isSubmitDisabled = true;
        const rows = text.trim().split('\n').map(row =>
            row.split(',').map(cell => cell.replace(/^"|"$/g, '').trim())
        );

        const csvHeaders = rows[0];
        const invalidHeaders = [];
        const invalidHeaderIndices = [];

        csvHeaders.forEach((header, index) => {
            if (!this.expectedHeaders.includes(header.trim())) {
                invalidHeaders.push(header);
                invalidHeaderIndices.push(index + 1);
            }
        });

        if (invalidHeaders.length > 0) {
            this.headerErrorMessage = `Invalid headers found in columns ${invalidHeaderIndices.join(', ')}: ${invalidHeaders.join(', ')}. Please use the downloaded template.`;
            this.isSubmitDisabled = true;
            this.submitClass = 'cst-btn slds-m-around_small disable';
        }

        this.columns = ['S.No', ...csvHeaders, 'Errors'];

        const dataRows = rows.slice(1);
        this.previewData = dataRows
        .filter(row => row.some(cell => cell && cell.trim() !== ''))
        .map((row, idx) => {
            let hasError = false;
            let errorMessages = [];
            const rowObj = {};
            const invalidCells = {}; 

            csvHeaders.forEach((header, colIndex) => {
                rowObj[header.trim()] = row[colIndex] ? row[colIndex].trim() : '';
            });

            const schemeType = rowObj['Scheme Type'];
            const productGroup = rowObj['Product Group'];
            const region = rowObj['Region'];
            const effectiveFrom = rowObj['Effective From'];
            const effectiveTo = rowObj['Effective To'];

            // -------------------
            function parseNumberFromCell(val) {
                if (val === null || val === undefined) return NaN;
                let s = String(val).trim();
                s = s.replace(/[;,]+$/g, '');
                s = s.replace(/[\u00A0\s]+/g, '');
                s = s.replace(/[^0-9eE+\-\.]/g, '');
                const firstDot = s.indexOf('.');
                if (firstDot !== -1) {
                    s = s.slice(0, firstDot + 1) + s.slice(firstDot + 1).replace(/\./g, '');
                }
                const n = Number(s);
                return Number.isFinite(n) ? n : NaN;
            }

            // Date validator
            const isValidDate = (val) => {
                if (!val) return false;
                const regex = /^\d{2}-\d{2}-\d{4}$/;
                if (!regex.test(val)) return false;
                const [day, month, year] = val.split('-').map(Number);
                if (month < 1 || month > 12 || day < 1 || day > 31) return false;
                const parsed = new Date(year, month - 1, day);
                return (parsed.getFullYear() === year && parsed.getMonth() + 1 === month && parsed.getDate() === day);
            };

            // ---- Validations ----

            // Scheme Type
            if (!schemeType) {
                hasError = true;
                invalidCells['Scheme Type'] = true;
                errorMessages.push(`Scheme Type is required.`);
            } else if (this.schemeTypeValues.length > 0 && !this.schemeTypeValues.includes(schemeType)) {
                hasError = true;
                invalidCells['Scheme Type'] = true;
                errorMessages.push(`Invalid Scheme Type: ${schemeType}`);
            }


                // 
            // function parseNumberFromCell(value) {
            //     if (value === undefined || value === null) return NaN;
            //     if (typeof value === 'string' && value.trim() === '') return NaN;
            //     const num = parseFloat(value);
            //     return isNaN(num) ? NaN : num;
            // }
            // Parse all numeric fields
            const minValue = parseNumberFromCell(rowObj['Minimum Value']);
            const maxValue = parseNumberFromCell(rowObj['Maximum Value']);
            const minQuantity = parseNumberFromCell(rowObj['Minimum Quantity']);
            const maxQuantity = parseNumberFromCell(rowObj['Maximum Quantity']);
            const minWeight = parseNumberFromCell(rowObj['Minimum Weight']);
            const maxWeight = parseNumberFromCell(rowObj['Maximum Weight']);
            // const discount = parseNumberFromCell(rowObj['Discount']);

            // ---- Negative number check for all ----
            const negativeFields = [];

            if (!isNaN(minValue) && minValue < 0) negativeFields.push('Minimum Value');
            if (!isNaN(maxValue) && maxValue < 0) negativeFields.push('Maximum Value');
            if (!isNaN(minQuantity) && minQuantity < 0) negativeFields.push('Minimum Quantity');
            if (!isNaN(maxQuantity) && maxQuantity < 0) negativeFields.push('Maximum Quantity');
            if (!isNaN(minWeight) && minWeight < 0) negativeFields.push('Minimum Weight');
            if (!isNaN(maxWeight) && maxWeight < 0) negativeFields.push('Maximum Weight');
            // if (!isNaN(discount) && discount < 0) negativeFields.push('Discount');

            if (negativeFields.length > 0) {
                hasError = true;
                negativeFields.forEach(f => invalidCells[f] = true);
                errorMessages.push(`Negative numbers are not allowed in: ${negativeFields.join(', ')}.`);
            }

        // =====================================================
        //  Scheme-specific Validations
        // =====================================================

        const limit = 199999999999998.0;

        // ---------------------- VALUE-BASED ----------------------
        if (schemeType && schemeType.trim().toLowerCase() === 'value-based') {
            const minValue = parseNumberFromCell(rowObj['Minimum Value']);
            const maxValue = parseNumberFromCell(rowObj['Maximum Value']);

        // Required field & number validity check
        if (isNaN(minValue) || isNaN(maxValue)) {
            hasError = true;
            invalidCells['Minimum Value'] = true;
            invalidCells['Maximum Value'] = true;
            errorMessages.push(
                'For "Value-Based" scheme, both "Minimum Value" and "Maximum Value" are required and must be valid numbers.'
            );
        }
        //  Negative value check
        else if (minValue < 0 || maxValue < 0) {
            hasError = true;
            if (minValue < 0) invalidCells['Minimum Value'] = true;
            if (maxValue < 0) invalidCells['Maximum Value'] = true;
            errorMessages.push(
                'For "Value-Based" scheme, negative numbers are not allowed in "Minimum Value" or "Maximum Value".'
            );
        }
        //  Value limit check
        else if (minValue > limit || maxValue > limit) {
            hasError = true;
            if (minValue > limit) invalidCells['Minimum Value'] = true;
            if (maxValue > limit) invalidCells['Maximum Value'] = true;
            errorMessages.push(`For "Value-Based" scheme, values cannot exceed ${limit}.`);
        }
        // Logical range check
        else if (minValue > maxValue) {
            hasError = true;
            invalidCells['Minimum Value'] = true;
            invalidCells['Maximum Value'] = true;
            errorMessages.push(
                'For "Value-Based" scheme, "Minimum Value" cannot be greater than "Maximum Value".'
            );
        }
    }

    // ---------------------- QUANTITY-BASED ----------------------
    if (schemeType && schemeType.trim().toLowerCase() === 'quantity-based') {
        const minQuantity = parseNumberFromCell(rowObj['Minimum Quantity']);
        const maxQuantity = parseNumberFromCell(rowObj['Maximum Quantity']);

    //  Required field & number validity check
    if (isNaN(minQuantity) || isNaN(maxQuantity)) {
        hasError = true;
        invalidCells['Minimum Quantity'] = true;
        invalidCells['Maximum Quantity'] = true;
        errorMessages.push(
            'For "Quantity-Based" scheme, both "Minimum Quantity" and "Maximum Quantity" are required and must be valid numbers.'
        );
    }
    //  Negative value check
    else if (minQuantity < 0 || maxQuantity < 0) {
        hasError = true;
        if (minQuantity < 0) invalidCells['Minimum Quantity'] = true;
        if (maxQuantity < 0) invalidCells['Maximum Quantity'] = true;
        errorMessages.push(
            'For "Quantity-Based" scheme, negative numbers are not allowed in "Minimum Quantity" or "Maximum Quantity".'
        );
    }
    //  Value limit check
    else if (minQuantity > limit || maxQuantity > limit) {
        hasError = true;
        if (minQuantity > limit) invalidCells['Minimum Quantity'] = true;
        if (maxQuantity > limit) invalidCells['Maximum Quantity'] = true;
        errorMessages.push(`For "Quantity-Based" scheme, quantities cannot exceed ${limit}.`);
    }
    //  Logical range check
    else if (minQuantity > maxQuantity) {
        hasError = true;
        invalidCells['Minimum Quantity'] = true;
        invalidCells['Maximum Quantity'] = true;
        errorMessages.push(
            'For "Quantity-Based" scheme, "Minimum Quantity" cannot be greater than "Maximum Quantity".'
        );
    }
}

    // ---------------------- WEIGHT-BASED ----------------------
    if (schemeType && schemeType.trim().toLowerCase() === 'weight-based') {
        const minWeight = parseNumberFromCell(rowObj['Minimum Weight']);
        const maxWeight = parseNumberFromCell(rowObj['Maximum Weight']);

    // Required field & number validity check
    if (isNaN(minWeight) || isNaN(maxWeight)) {
        hasError = true;
        invalidCells['Minimum Weight'] = true;
        invalidCells['Maximum Weight'] = true;
        errorMessages.push(
            'For "Weight-Based" scheme, both "Minimum Weight" and "Maximum Weight" are required and must be valid numbers.'
        );
    }
    //  Negative value check
    else if (minWeight < 0 || maxWeight < 0) {
        hasError = true;
        if (minWeight < 0) invalidCells['Minimum Weight'] = true;
        if (maxWeight < 0) invalidCells['Maximum Weight'] = true;
        errorMessages.push(
            'For "Weight-Based" scheme, negative numbers are not allowed in "Minimum Weight" or "Maximum Weight".'
        );
    }
    //  Value limit check
    else if (minWeight > limit || maxWeight > limit) {
        hasError = true;
        if (minWeight > limit) invalidCells['Minimum Weight'] = true;
        if (maxWeight > limit) invalidCells['Maximum Weight'] = true;
        errorMessages.push(`For "Weight-Based" scheme, weights cannot exceed ${limit}.`);
    }
    // Logical range check
    else if (minWeight > maxWeight) {
        hasError = true;
        invalidCells['Minimum Weight'] = true;
        invalidCells['Maximum Weight'] = true;
        errorMessages.push(
            'For "Weight-Based" scheme, "Minimum Weight" cannot be greater than "Maximum Weight".'
        );
    }
}
    // Effective Dates
    
    if (!effectiveFrom || effectiveFrom.trim() === '') {
        hasError = true;
        invalidCells['Effective From'] = true;
        errorMessages.push('Effective From is required.');
    } 
    else if (!isValidDate(effectiveFrom)) {
        hasError = true;
        invalidCells['Effective From'] = true;
        errorMessages.push('Effective From must be DD-MM-YYYY.');
    }

    if (!effectiveTo || effectiveTo.trim() === '') {
        hasError = true;
        invalidCells['Effective To'] = true;
        errorMessages.push('Effective To is required.');
    } 
    else if (!isValidDate(effectiveTo)) {
        hasError = true;
        invalidCells['Effective To'] = true;
        errorMessages.push('Effective To must be DD-MM-YYYY.');
    }

    // Check date logic if both are valid
    if (isValidDate(effectiveFrom) && isValidDate(effectiveTo)) {
        const [d1, m1, y1] = effectiveFrom.split('-').map(Number);
        const [d2, m2, y2] = effectiveTo.split('-').map(Number);
        if (new Date(y1, m1 - 1, d1) > new Date(y2, m2 - 1, d2)) {
            hasError = true;
            invalidCells['Effective From'] = true;
            invalidCells['Effective To'] = true;
            errorMessages.push('Effective From cannot be greater than Effective To.');
        }
    }


    // Discount
    const discount = parseNumberFromCell(rowObj['Discount']);
    if (rowObj['Discount'] === null || rowObj['Discount'] === undefined || rowObj['Discount'].trim() === '') {
        hasError = true;
        invalidCells['Discount'] = true;
        errorMessages.push('Discount is required.');
    } 
    else if (isNaN(discount)) {
        hasError = true;
        invalidCells['Discount'] = true;
        errorMessages.push('Discount must be a valid number.');
    } else if (discount < 0) {
        hasError = true;
        invalidCells['Discount'] = true;
        errorMessages.push('Discount cannot be negative.');
    }
    // Product Group
    if (!productGroup) {
        hasError = true;
        invalidCells['Product Group'] = true;
        errorMessages.push(`Product Group is required.`);
    } else if (this.productGroupValues.length > 0 && !this.productGroupValues.includes( productGroup)) {
        hasError = true;
        invalidCells['Product Group'] = true;
        errorMessages.push(`Invalid Product Group: ${productGroup}`);
    }


    const countryInput = rowObj['Applicable Country']?.trim();
    const stateInput = rowObj['Applicable State']?.trim();

    // --- Country validation ---
    if (!countryInput) {
        hasError = true;
        invalidCells['Applicable Country'] = true;
        errorMessages.push(`"Applicable Country" is required.`);
    } else if (!Object.values(this.regionApiToLabel).includes(countryInput)) {
        hasError = true;
        invalidCells['Applicable Country'] = true;
        errorMessages.push(`Invalid "Applicable Country": "${countryInput}". It must exactly match picklist label.`);
    } else {
        // Country is valid, get API value
        const countryApi = Object.keys(this.regionApiToLabel)
            .find(key => this.regionApiToLabel[key] === countryInput);

    // --- State validation (optional) ---
    if (stateInput) {
        // Check if state label exists
        const stateApi = Object.keys(this.stateApiToLabel)
            .find(key => this.stateApiToLabel[key] === stateInput);

        if (!stateApi) {
            hasError = true;
            invalidCells['Applicable State'] = true;
            errorMessages.push(`Invalid "Applicable State": "${stateInput}". It must exactly match picklist label.`);
        }
    }
}

    // ---- Build cell objects with error class ----
    const cells = [
        { value: idx + 1, class: '' }, // S.No
        ...csvHeaders.map(header => ({
            value: rowObj[header.trim()],
            class: invalidCells[header.trim()] ? 'error-cell' : ''
        })),
        { value: errorMessages.join('; '), class: hasError ? 'error-cell' : '' }
    ];

    if (hasError) this.errorRowNumbers.push(idx + 1);
    return { cells };
});
             // Set pagination
    this.tempData = this.previewData;
    this.recordsExists = this.tempData.length > 0;
    this.currentPage = 1;

    //  pagination
    setTimeout(() => {
        const paginationComp = this.template.querySelector('c-custom-pagination-comp');
        if (paginationComp) {
            paginationComp.list = this.previewData;
            paginationComp.setPagination(this.pageSize);
        }
    }, 0);

    this.isSubmitDisabled = this.errorRowNumbers.length > 0 || this.headerErrorMessage !== '';
    this.submitClass = this.isSubmitDisabled ? 'cst-btn slds-m-around_small disable' : 'cst-btn slds-m-around_small';

        
    console.log('Parsed previewData:', JSON.stringify(this.previewData));
    }
    handlePagination(event) {
        this.currentPage = event.detail.curPage;
        this.paginatedData = event.detail.recordToDisplay;
    }

    handleSubmit() {
        debugger;
        this.isSubmitDisabled = true;
        this.submitClass=this.isSubmitDisabled ? 'cst-btn slds-m-around_small disable' : 'cst-btn slds-m-around_small';
        console.log('Submitting data:', JSON.stringify(this.previewData));  
        
            const cleanedPreviewData = this.previewData.map(row => {
                const obj = {};
                row.cells.forEach((cell, i) => {
                const header = this.columns[i]; 
                if (header) {
                    obj[header.trim()] = cell.value;
                }
            });
            return obj;
        });
        console.log('Cleaned Preview Data:', JSON.stringify(cleanedPreviewData));
        const convertToSalesforceDate = (val) => {
                if (!val) return null;
                const [day, month, year] = val.split('-').map(Number);
                if (!day || !month || !year) return null;
                const date = new Date(year, month - 1, day);
                if (isNaN(date.getTime())) return null;
                return `${year}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
            };

        const schemesToInsert = cleanedPreviewData.map(row => {
    // Get country API
    const countryApi = Object.keys(this.regionApiToLabel)
        .find(key => this.regionApiToLabel[key] === row['Applicable Country']);

    // Get state API (optional)
    const stateApi = row['Applicable State']
        ? Object.keys(this.stateApiToLabel).find(key => this.stateApiToLabel[key] === row['Applicable State'])
        : null;

    return {
        Scheme_Type__c: row['Scheme Type'],
        Minimum_Quantity__c: row['Minimum Quantity'] ? Number(row['Minimum Quantity']) : null,
        Maximum_Quantity__c: row['Maximum Quantity'] ? Number(row['Maximum Quantity']) : null,
        Minimum_Value__c: row['Minimum Value'] ? Number(row['Minimum Value']) : null,
        Maximum_Value__c: row['Maximum Value'] ? Number(row['Maximum Value']) : null,
        Minimum_Weight__c: row['Minimum Weight'] ? Number(row['Minimum Weight']) : null,
        Maximum_Weight__c: row['Maximum Weight'] ? Number(row['Maximum Weight']) : null,
        Effective_From__c: convertToSalesforceDate(row['Effective From']),
        Effective_To__c: convertToSalesforceDate(row['Effective To']),
        Discount__c: row['Discount'] ? Number(row['Discount']) : null,
        Region__CountryCode__s: countryApi,   // ✅ country API
        Region__StateCode__s: stateApi,       // ✅ state API or null
        Notes__c: row['Notes'],
        Title__c: row['Title'],
        Product_Group__c: row['Product Group'],
    };
});


        console.log('Schemes to insert:', JSON.stringify(schemesToInsert));
        createSchemes({ schemes :schemesToInsert })
            .then(() => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Schemes created successfully',
                        variant: 'success',
                    }),
                );
                // Reset the component state after successful submission
                this.previewData = [];
                this.columns = [];
            })
            .catch(error => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error creating schemes',
                        message: error.body ? error.body.message : error.message,
                        variant: 'error',
                    }),
                );
            });
    }

}