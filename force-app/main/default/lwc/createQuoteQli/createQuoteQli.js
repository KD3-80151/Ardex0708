import { LightningElement, track, api, wire  } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getOpportunityProducts from '@salesforce/apex/createQuoteLineItem.getOpportunityProducts';
import getOpportunityBSAddressess from '@salesforce/apex/createQuoteLineItem.getOpportunityBSAddressess';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
//import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import createQuoteWithQLIs from '@salesforce/apex/createQuoteLineItem.createQuoteWithQLIs';
//import QUOTE_OBJECT from '@salesforce/schema/Quote';
// import QUOTE_NAME from '@salesforce/schema/Quote.Name';
// import QUOTE_EXPDATE from '@salesforce/schema/Quote.ExpirationDate';
// import QUOTE_TYPE from '@salesforce/schema/Quote.Quote_Type__c';
// import QUOTE_SUBJECT from '@salesforce/schema/Quote.Subject__c';
// import QUOTE_EXPDATE from '@salesforce/schema/Quote.Apply_rate__c';
// import QUOTE_TYPE from '@salesforce/schema/Quote.Area__c';
// import QUOTE_SUBJECT from '@salesforce/schema/Quote.UOM__c';
// import QUOTE_BILL_NAME from '@salesforce/schema/Quote.BillingName';
// import QUOTE_SHIP_NAME from '@salesforce/schema/Quote.ShippingName';
// import QUOTE_BILL_ADD from '@salesforce/schema/Quote.BillingAddress';
// import QUOTE_SHIP_ADD from '@salesforce/schema/Quote.ShippingAddress';
// import QUOTE_OPP from '@salesforce/schema/Quote.OpportunityId';


import checkTenderAndDocs from '@salesforce/apex/createQuoteLineItem.checkTenderAndDocs';
import uploadIllustration from '@salesforce/resourceUrl/FileUpload';
import getDocumentsOnOpp from '@salesforce/apex/folderFileManagerController.getDocumentsOnOpp';
import createOppFolder from '@salesforce/apex/folderFileManagerController.createOppFolder';
import createUploadSession from '@salesforce/apex/folderFileManagerController.createUploadSession';
import uploadChunk from '@salesforce/apex/folderFileManagerController.uploadChunk';
import createSubDocumentWithPublicLink from '@salesforce/apex/folderFileManagerController.createSubDocumentWithPublicLink';
import { CurrentPageReference } from 'lightning/navigation';



export default class CreateQuoteQli extends NavigationMixin(LightningElement) {
    @api recordId;
    @track productData = [];
    @track selectedRows = [];
    @track quoteName = '';
    @track step1 = true;
    @track step2 = false;
    @track supplyApply = false;
    @track opportunityId;
    @track paginatedRecords=[];
    @track noProducts = false;
    @track billingAddr;
    @track shippingAddr;
    @track expiryDate;
    @track isTenderDocumentPresent =true;
    uploadImg = uploadIllustration;
    file = null;
    fileName = '';
    showSpinner = false;
    CHUNK_SIZE = 2 * 1024 * 1024;

    //fields = [QUOTE_NAME, QUOTE_EXPDATE, QUOTE_TYPE,QUOTE_SUBJECT, QUOTE_BILL_NAME, QUOTE_SHIP_NAME,QUOTE_BILL_ADD, QUOTE_SHIP_ADD, QUOTE_OPP];
    //fields = [];

    @wire(CurrentPageReference)
    getPageReference(pageRef) {
        if (pageRef && ((pageRef.state && pageRef.state.recordId) || pageRef.attributes?.recordId)) {
            this.recordId =pageRef.state?.recordId || pageRef.attributes?.recordId;
            this.verifyTenderDocuments();
        }
    }
   
            
    async verifyTenderDocuments() {
        debugger;
        try{
            const isValid= await checkTenderAndDocs({ opportunityId: this.recordId })
            if (!isValid) {
                // this.showToast('Missing Tender Documents','Tender is marked as uploaded, but no documents found. Please upload tender documents.','error');
                this.isTenderDocumentPresent = false;
            } else {
                this.isTenderDocumentPresent = true; 
            }
        }
        catch(error){
            console.error('Error checking Tender docs:', error);
        }
    }
    

    @wire(getOpportunityProducts, { opportunityId: '$recordId' })
    wiredProducts({ error, data }) {
        if (data) {
            if (data.length === 0) {
                this.noProducts = true;
                this.productData = [];
            } else {
                this.productData = data.map(item => ({
                    ...item,
                    ProductName: item.Product2?.Name,
                    productChecked: false,
                    UnitPrice:item.UnitPrice.toLocaleString()
                }));
                this.noProducts = false;
            }
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.productData = [];
            this.noProducts = true;
            console.error('Error loading products', error);
        }
         setTimeout(() => {
            const pagination = this.template.querySelector('c-custom-pagination-comp');
            if (pagination) pagination.setPagination(5);
        });
    }
    @track accName = '';
    @track oppName = '';
    @wire(getOpportunityBSAddressess,{opportunityId: '$recordId'})
    wiredCallback({data,error}){
        debugger
        if(data){
            this.expiryDate = data?.opp?.Product_Expiration_Date__c ? data.opp.Product_Expiration_Date__c : new Date().toISOString().split('T')[0];
            this.shippingAddr=data.shippingAddress.replaceAll('null ','').replace(null,'');
            this.billingAddr=data.billingAddress.replaceAll('null ','').replace(null,'');
            this.accName = data?.opp?.Account?.Name;
            this.oppName = data?.opp?.Name;
        }
        if(error){
            console.error('Error loading addressess',error);
        }
    }

    handleCheckboxChange(event) {
        debugger
        const productId = event.target.dataset.id;
        const isChecked = event.target.checked;
        this.productData = this.productData.map(product => {
            if (product.Id === productId) {
                return { ...product, productChecked: isChecked };
            }
            return product;
        });
        this.selectedRows = this.productData.filter(product => product.productChecked);       
    }

    handleQuantityChange(event) {
        const productId = event.target.dataset.id;
        const quantity = event.target.value;
        this.productData = this.productData.map(product => {
            if (product.Id === productId) {
                return { ...product, Quantity: quantity };
            }
            return product;
        });
    }

    get defaultFieldValues() {
        return {
            OpportunityId: this.recordId
        };
    }
    columns = [
        { label: 'Product Name', fieldName: 'ProductName', type: 'text' },
        { label: 'Quantity', fieldName: 'Quantity', type: 'number', cellAttributes: { alignment: 'centre' } },
        { label: 'Unit Price', fieldName: 'UnitPrice', type: 'currency', cellAttributes: { alignment: 'centre' }  }
    ];

    // @wire(getObjectInfo, { objectApiName: QUOTE_OBJECT })
    // objectInfo;
    // renderedCallback() {
    //     if (this.objectInfo.data && this.fields.length === 0) {
    //         const fieldInfos = this.objectInfo.data.fields;
    //         this.fields = Object.keys(fieldInfos);
    //     }
    // }

    handleRowSelection(event) {
        debugger
        this.selectedRows = event.detail.selectedRows;
    }

    jobPaginationCallback(event) {
        const pageRecords = event.detail.recordToDisplay;
        this.paginatedRecords = pageRecords.map(p => {
            const updated = this.productData.find(prod => prod.Id === p.Id);
            return updated ? { ...updated } : p;
        });
    }

    handleNext() {
        const hasInvalidQuantity=this.productData.some(product=>product.Quantity<1 && product.productChecked);
        if(hasInvalidQuantity){
            this.showToast('Invalid Quantity', 'Please enter a valid quantity for all selected products.', 'error');
            return;
        }
        this.step1 = false;
        this.step2 = true;
    }

    get isNextDisabled() {
        return this.selectedRows.length === 0;
    }

    showToast(title, message, variant) {
        const evt = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
        });
        this.dispatchEvent(evt);
    }

    @track quoteId = '';

    handleQuoteTypeChange(event) {
        const selectedValue = event.detail.value;
        this.supplyApply = (selectedValue === 'Supply & Apply');
    }

    handleFileSelection(event) {
        const file = event.target.files?.[0];
        if (!file) return;

        this.file = file;
        this.fileName = file.name;
    }

    handleDragOver(e) { e.preventDefault(); }
    handleDragLeave(e) { e.preventDefault(); }
    handleDrop(e) {
        e.preventDefault();
        const file = e.dataTransfer.files[0];
        if (!file) return;

        this.file = file;
        this.fileName = file.name;
    }

    get isUploadDisabled() {
        return !this.file;
    }

    async ensureTenderFolder() {

        let docs = await getDocumentsOnOpp({ oppId: this.recordId });

        if (docs) {
            let tender = docs.find(d => d.Name.toLowerCase() === 'tender document');
            if (tender) return tender.Id;
        }

        await createOppFolder({ folderName: 'Tender Document', oppId: this.recordId });

        docs = await getDocumentsOnOpp({ oppId: this.recordId });
        let newlyCreated = docs.find(d => d.Name.toLowerCase() === 'tender document');

        if (!newlyCreated) throw new Error('Tender folder not created.');

        return newlyCreated.Id;
    }

    readAsBase64(blob) {
        return new Promise((resolve, reject) => {
            const reader = new FileReader();
            reader.onload = () => resolve(reader.result.split(',')[1]);
            reader.onerror = reject;
            reader.readAsDataURL(blob);
        });
    }

    async uploadInChunks(uploadUrl, file) {
        const size = file.size;

        let start = 0;
        let end = Math.min(this.CHUNK_SIZE, size);
        let lastResponse = null;

        while (start < size) {
            const chunk = file.slice(start, end);
            const base64Chunk = await this.readAsBase64(chunk);

            lastResponse = await uploadChunk({
                uploadUrl,
                base64Chunk,
                startByte: start,
                endByte: end,
                totalSize: size
            });

            start = end;
            end = Math.min(end + this.CHUNK_SIZE, size);
        }

        const json = JSON.parse(lastResponse);
        return json.id;
    }

    async handleTenderUpload() {
        try {
            if (!this.file) {
                this.showToast('Error', 'Please select a file.', 'error');
                return;
            }

            this.showSpinner = true;

            const folderId = await this.ensureTenderFolder();
            const uploadUrl = await createUploadSession({
                fileName: this.file.name,
                folderId: folderId
            });

            const itemId = await this.uploadInChunks(uploadUrl, this.file);
            let fName = this.file.name
            if(fName.length>=80){
                fName = fName.substring(0,80);
            }
            await createSubDocumentWithPublicLink({
                itemId,
                parentDocumentId: folderId,
                fileName: fName
            });

            this.showToast('Success', 'Tender file uploaded successfully.', 'success');

            this.isTenderDocumentPresent = true;

        } catch (error) {
            console.error(error);
            this.showToast('Error', error.body?.message || error.message, 'error');
        } finally {
            this.showSpinner = false;
        }
    }

    handleSuccess(event) {
        debugger;
        const quoteId = event.detail.id;
        const selectedProductIds = this.selectedRows.map(row => row.Id);
    
        if (!quoteId || selectedProductIds.length === 0) {
            this.showToast('Missing Data', 'Quote ID or selected products are missing.', 'error');
            return;
        }
        const selectedProductsWithQuantity = this.productData.filter(product => selectedProductIds.includes(product.Id));
        debugger;
        this.showSpinner = true;
        createQuoteWithQLIs({
            quoteId: quoteId,
            selectedProducts: selectedProductsWithQuantity
        }).then(() => {
            this.showToast('Success', 'Quote and Quote Line Items created successfully!', 'success');

            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: this.recordId,
                    objectApiName: 'Opportunity',
                    actionName: 'view'
                }
            });
            this.showSpinner = false;
        }).catch(error => {
            this.showSpinner = false;
            console.error(error);
            this.showToast('Error', 'Something went wrong while creating the Quote Line Items.', 'error');
        });
    }

    handleCancel(event) {
        debugger;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.recordId,
                objectApiName: 'Opportunity',
                actionName: 'view'
            }
        });
    }

}