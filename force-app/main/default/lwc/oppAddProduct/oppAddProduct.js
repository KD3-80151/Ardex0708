//sagar kumar
//15/05
import { LightningElement, api, track } from 'lwc';
import fetchExistingOLIs from '@salesforce/apex/OppAddProductController.fetchExistingOLIs';
import getProductDetails from '@salesforce/apex/OppAddProductController.getProductDetails';
import upsertOLIs from '@salesforce/apex/OppAddProductController.upsertOLIs';
import { NavigationMixin } from 'lightning/navigation';
import getOpportunityDetails from '@salesforce/apex/OppAddProductController.getOpportunityDetails';
import deleteOLIs from '@salesforce/apex/OppAddProductController.deleteOLIs';
import updateDivisionCode from '@salesforce/apex/OppAddProductController.updateDivisionCode';
import updatePdtType from '@salesforce/apex/OppAddProductController.updatePdtType';
import getDivisionCodes from '@salesforce/apex/OppAddProductController.getDivisionCodes';
import checkTenderAndDocs from '@salesforce/apex/OppAddProductController.checkTenderAndDocs';
import getPicklistValue from '@salesforce/apex/UtilityClass.getPicklistValue';
import uploadIllustration from '@salesforce/resourceUrl/FileUpload';
import getDocumentsOnOpp from '@salesforce/apex/folderFileManagerController.getDocumentsOnOpp';
import createOppFolder from '@salesforce/apex/folderFileManagerController.createOppFolder';
import createUploadSession from '@salesforce/apex/folderFileManagerController.createUploadSession';
import uploadChunk from '@salesforce/apex/folderFileManagerController.uploadChunk';
import createSubDocumentWithPublicLink from '@salesforce/apex/folderFileManagerController.createSubDocumentWithPublicLink';
import updateSpecificationStage from '@salesforce/apex/specificationOppUpload.updateSpecificationStage';

import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class oppAddProduct extends NavigationMixin(LightningElement) {
    @api recordId;
    @track productRows = [];
    @track existingOLIs = [];
    @track activeSections = [];
    @track expiryDate ;
    //@track opportunityName;
    //@track accountName;
    // @track accountId;
    // @track closeDate;
    // @track stage;
    // @track ownerName;
    // @track ownerId;
    //@track oppDetails = {};
    @track opportunity;
    @track deletedRowIds = [];
    @track divisionCodeOptions = [];
    @track pdtCodeOptions = [];
    // @track rateContractOptions = [];
    // @track selectedProductRlis = [];
    @track divisionCode = '';
    @track pdtCode = '';
    @track isTenderDocumentPresent =true;
    @track productTypeExists = false;
    @track initials = false;
    @track askPdtFamily2 = false;

    uploadImg = uploadIllustration;
    file = null;
    fileName = '';
    showSpinner = false;
    CHUNK_SIZE = 2 * 1024 * 1024;
    @track searchKey = '';
    @track productFilter = {
        criteria: [
                    {
                        fieldPath:'IsActive',
                        operator: 'eq',
                        value: true
                    },
                    {
                        fieldPath:'Family',
                        operator: 'eq',
                        value: this.pdtCode
                    }
                ]
    }
    matchingInfo = {
        primaryField: { fieldPath: "Name" },
        additionalFields: [{ fieldPath: "ProductCode" }],
    };
    displayInfo = {
        additionalFields: ["ProductCode"],
    }

    get isSalesOpportunity() {
        return this.opportunity?.RecordType?.DeveloperName === 'Sales';
    }

    get filteredProducts() {
        if (!this.searchKey) {
            return this.productRows;
        }
        const key = this.searchKey.toLowerCase();
        return this.productRows.filter(row =>
            (row.name && row.name.toLowerCase().includes(key)) ||
            (row.productCode && row.productCode.toLowerCase().includes(key))
        );
    }

    connectedCallback() {
        debugger;
        console.log('Record ID:', this.recordId);
        this.verifyTenderDocuments(); 
        this.addRow();
        this.loadOpportunityDetails();
        this.loadExistingOLIs();
    }

    handleExpiryDate(event) {
        debugger;
        this.expiryDate = event.target.value;
        this.productRows.map(row => {
            row.date = this.expiryDate;
        });
    }
    handleAccordionToggle(event) {
        const section = event.currentTarget.closest('.slds-accordion__section');
        section.classList.toggle('slds-is-open');
    }

    handleSearch(event) {
        debugger;
        this.searchKey = event.target.value;
        // const searchTerm = event.target.value;
        // if (searchTerm && searchTerm != '') {
        //     // this.searchResult = this.productRows.filter(pdt => {
        //     //     return pdt.name.toLowerCase().includes(searchTerm.toLowerCase());
        //     // });
        //     // this.noResults = this.searchResult.length === 0;
        //     this.searchResult = this.productRows.filter(pdt => {
        //         return pdt.name.toLowerCase().includes(searchTerm.toLowerCase());
        //     });
        // } else {
        //     // this.searchResult = undefined;
        //     // this.noResults = true;
        //     this.searchResult = this.productRows;
        // }
    }

    addRow() {
        debugger;
        this.productRows = [...this.productRows,{name: '',productId: null,quantity: 1,salesPrice: null,listPrice: null,description: '',date: this.expiryDate,productCode: '',productGroup: '',uom: ''}];
    }

    @track isShowModal = false;
    @track askPdtFamily = false;
    hideModalBox() {  
        if(this.divisionCode == null || this.divisionCode == '') {
            this.showToast('Error', 'Please Select Division Code', 'error');
            return;
        }
        updateDivisionCode({ opportunityId: this.recordId, divisionCode: this.divisionCode })
        .then(() => {
            this.opportunity.Division_Code__c = this.divisionCode;
            this.showToast('Success', 'Division Code Updated Successfully', 'success');
        })
        .catch(error => {
            console.error('Error updating Division Code:', error);
            return;
        });
        this.isShowModal = false;
    }

    @track showConfirmationPopUp = false;
    openConfirmationPopUp(){
        debugger;
        if(!this.expiryDate){
            this.showToast('Error', 'Please fill Expiry Date!!', 'error');
            return;
        }
        this.showConfirmationPopUp = !this.productTypeExists;
        if(this.showConfirmationPopUp == false){
            this.saveProducts();
        }
    }


    hidePdtCodeBox() {  
        if(this.pdtCode == null || this.pdtCode == '') {
            this.showToast('Error', 'Please Select Product Type', 'error');
            return;
        }
        this.opportunity.Product_Type__c = this.pdtCode;
        // updatePdtType({ opportunityId: this.recordId, pdtCode: this.pdtCode })
        // .then(() => {
        //     this.opportunity.Product_Type__c = this.pdtCode;
        //     this.showToast('Success', 'Product Type Updated Successfully', 'success');
        // })
        // .catch(error => {
        //     console.error('Error updating Product Type:', error);
        //     return;
        // });
        this.askPdtFamily = false;
    }

    verifyTenderDocuments() {
        debugger;
        checkTenderAndDocs({ opportunityId: this.recordId })
            .then(isValid => {
                if (!isValid) {
                   // this.showToast('Missing Tender Documents','Tender is marked as uploaded, but no documents found. Please upload tender documents.','error');
                    this.isTenderDocumentPresent = false;
                } else {
                    this.isTenderDocumentPresent = true; 
                }
            })
            .catch(error => {
                console.error('Error checking Tender docs:', error);
            });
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
            const oppRecType = this.opportunity?.RecordType?.DeveloperName == 'Sales' ? 'Sales Opportunity' : 'Specification Opportunity';
            let fName = this.file.name
            if(fName.length>=80){
                fName = fName.substring(0,80);
            }

            await createSubDocumentWithPublicLink({
                itemId,
                parentDocumentId: folderId,
                fileName: fName,
                tenderDocFrom: oppRecType
            });
            await updateSpecificationStage({oppId : this.specificationOppId})
            this.showToast('Success', 'Tender file uploaded successfully.', 'success');

            this.isTenderDocumentPresent = true;

        } catch (error) {
            console.error(error);
            this.showToast('Error', error.body?.message || error.message, 'error');
        } finally {
            this.showSpinner = false;
        }
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
        });
        this.dispatchEvent(event);
    }

    removeRow(event) {
        debugger;
        const index = event.currentTarget.dataset.index;
        const removedRow = this.productRows[index];
        if (removedRow.Id) {
            this.deletedRowIds.push(removedRow.Id);
        }
        this.productRows.splice(index, 1);
        this.productRows = [...this.productRows]; 
    }
    handleChangeDivision(event){
        this.divisionCode = event.detail.value;
    }
    handleChangePdtCode(event){
        this.pdtCode = event.detail.value;
        this.productFilter = {
                                criteria: [
                                            {
                                                fieldPath:'IsActive',
                                                operator: 'eq',
                                                value: true
                                            },
                                            {
                                                fieldPath:'Family',
                                                operator: 'eq',
                                                value: this.pdtCode
                                            }
                                        ]
                            }
    }
    handleChangeProductFam(event){
        if(this.pdtCode!=event.detail.value){
            this.productRows = [];
        }
        this.pdtCode = event.detail.value;
        this.productFilter = {
                            criteria: [
                                        {
                                            fieldPath:'IsActive',
                                            operator: 'eq',
                                            value: true
                                        },
                                        {
                                            fieldPath:'Family',
                                            operator: 'eq',
                                            value: this.pdtCode
                                        }
                                    ]
                    }
        this.hidePdtCodeBox();
    }
    handleProductChange(event) {
        debugger;
        const index = event.currentTarget.dataset.index;
        const productId = event.detail.recordId;
        if(productId != null){
            const exists = this.productRows.some(row => row.productId === productId);
            if (exists) {
                this.showToast('Duplicate Product', 'This product is already added.', 'error');
                return;
            }
            this.productRows[index].productId = productId;
            getProductDetails({ opportunityId: this.recordId, productId: productId, divisionCode: this.divisionCode })
            .then(data => {
                // this.productRows[index].rateContractOptions = data.rlis ? data.rlis.map(res => { return { label : res.Rate_Card__r.Name + ' / ' + res.Rate_Card__r.version__c, value : res.Rate_Card__c }}) : [{ label : '--None--', value : null }];
                // this.productRows[index].hasRateContract = data.rlis ? data.rlis.length > 0 ? true : false : false; 
                // this.productRows[index].rateContractName = data.rlis.length > 0 ? (data.rlis[0].Rate_Card__r.Name + '/' + data.rlis[0].Rate_Card__r.version__c) : '';
                // this.productRows[index].rateContract = data.rlis.length > 0 ? data.rlis[0].Rate_Card__c : '';
                // this.productRows[index].salesPrice = data.rlis.length > 0 ? data.rlis[0].Price__c : data.pdtData.unitPrice;
                this.productRows[index].name = data.pdtData.name;
                this.productRows[index].listPrice = data.pdtData.unitPrice;
                this.productRows[index].salesPrice = data.pdtData.unitPrice;
                this.productRows[index].productCode = data.pdtData.productCode;
                this.productRows[index].productGroup = data.pdtData.productGroup;
                this.productRows[index].uom = data.pdtData.uom;
                const qty = this.productRows[index].quantity || 0;
                const salesPrice = this.productRows[index].salesPrice || 0;
                this.productRows[index].totalPrice = qty * salesPrice;
                const listPrice = this.productRows[index].listPrice || 0;  
                this.productRows[index].discount = (100-(salesPrice/listPrice*100)).toFixed(1);
                this.productRows = [...this.productRows];
                // this.selectedProductRlis = data.rlis ? data.rlis : [];
            })
            .catch(error => {
                console.error('Error fetching product details:', error);
            });
        } else {
            // this.productRows[index].rateContractOptions = [];
            this.productRows[index].salesPrice ='';
            this.productRows[index].rateContractName = '';
            this.productRows[index].rateContract = '';
            this.productRows[index].listPrice = '';
            this.productRows[index].productCode = '';
            this.productRows[index].productGroup = '';
            this.productRows[index].uom = '';         
            this.productRows[index].totalPrice = 0;   
            this.productRows[index].discount = 0;
            this.productRows = [...this.productRows];
            // this.selectedProductRlis = [];
        }
    }

    handleInputChange(event) {
        debugger;
        const index = event.currentTarget.dataset.index;
        const field = event.currentTarget.dataset.field;
        let value = event.detail.value;

        if(field === 'quantity' || field === 'salesPrice' || field === 'listPrice'){
            value = value ? parseFloat(value) : 0;
        }

        this.productRows[index][field] = value;

        if(field === 'quantity' || field === 'salesPrice' ){
            const qty = this.productRows[index].quantity || 0;
            const salesPrice = this.productRows[index].salesPrice  || 0;
            this.productRows[index].totalPrice = qty * salesPrice;
        }

        if( field === 'salesPrice' ){
            const salesPrice = this.productRows[index].salesPrice  || 0;
            const listPrice = this.productRows[index].listPrice || 0;  
            this.productRows[index].discount =(100-(salesPrice/listPrice*100)).toFixed(1);
        }

        this.productRows = [...this.productRows];
    }
    // objByField = {
    //     Division_Code__c: 'Opportunity'
    // };

    getAllPicklistValues() {
        debugger;
        getDivisionCodes({ recordId: this.recordId })
        .then(result => {
            if (result) {
                this.divisionCodeOptions = result.split(';').map(item => {
                    return { label: item, value: item };
                });
            } else {
                alert('No Division codes found on Parent Account.')
                // this.divisionCodeOptions = [{ label: '--None--', value: '' }];
            }
        })
        .catch(error => {
            console.error('Error==>' + error);
        });
    }

    mapToLabelValuePair(values) {
        return values.map(value => ({
            label: value, value: value
        }));
    }

    @track hasDivisionCode = false;
    @track hasPdtCode = false;
    @track specificationOppId = '';
    loadOpportunityDetails() {
        debugger;
        getOpportunityDetails({ opportunityId: this.recordId })
        .then(result => {
            this.opportunity = result;
            this.specificationOppId = result?.Opportunity__c != null ? result.Opportunity__c : '';
            if(result.Product_Expiration_Date__c) {
                this.expiryDate = result.Product_Expiration_Date__c;
            }
            this.hasDivisionCode = (result.Division_Code__c) ? true : false;
            this.productTypeExists = result?.Product_Type__c;
            this.hasPdtCode = (result.Product_Type__c) ? true : false;
            if(!this.hasDivisionCode){
                this.getAllPicklistValues();
                this.isShowModal = true;
            } else {
                this.divisionCode = result.Division_Code__c;
            }
            if(!this.hasPdtCode) {
                getPicklistValue({objName: 'Opportunity', fieldName: 'Product_Type__c'})
                .then(result => {
                    this.pdtCodeOptions = Object.keys(result).map(key => ({
                                            label: key,
                                            value: result[key]
                                        }));
                    this.askPdtFamily = true;
                    this.askPdtFamily2 = true;
                })
                .catch(error => {
                    console.error('Error fetching picklist values:', error);
                })
            } else {
                this.pdtCode = result.Product_Type__c;
                this.productFilter = {
                                criteria: [
                                            {
                                                fieldPath:'IsActive',
                                                operator: 'eq',
                                                value: true
                                            },
                                            {
                                                fieldPath:'Family',
                                                operator: 'eq',
                                                value: this.pdtCode
                                            }
                                        ]
                            }
            }
        })
        .catch(error => {
            console.error('Error fetching Opportunity:', error);
        });
    }

    navigateToRecordView(event) {
        debugger
        const recordId = event.currentTarget.dataset.id;
        if(window.innerWidth>768){
            window.open('/' + recordId, '_blank');
        }else{
        window.top.location.href = `/lightning/r/Opportunity/${recordId}/view`;
        }
        // this[NavigationMixin.Navigate]({
        //     type: 'standard__recordPage',
        //     attributes: {
        //         recordId: recordId,
        //         actionName: 'view'
        //     }
        // });
    }
    
    async saveProducts() {
        debugger;
        const missingDateRow = this.productRows.find(row => row.productId && row.quantity > 0 && !row.date);
        if (missingDateRow) {
            this.dispatchEvent(new ShowToastEvent({title: 'Validation Error',message: 'Please fill Expiry Date.',variant: 'error',}),);
            return; 
        }
        await updatePdtType({ opportunityId: this.recordId, pdtCode: this.pdtCode });
        const payload = this.productRows.filter(row => row.productId && row.quantity > 0).map(row => ({
            Id: row.Id, 
            OpportunityId: this.recordId,
            Product2Id: row.productId,
            Quantity: row.quantity,
            UnitPrice: row.salesPrice,
            ServiceDate: row.date,
            Description: row.description,
            Rate_Contract__c: row.rateContract,
            Product_Group__c: row.productGroup
        }));
        if(this.productRows.length > 0 && this.initials) {
            var initialAmount = 0;
            var initialQuantity = 0;
            for(var i=0; i<this.productRows.length; i++) {
                initialAmount += this.productRows[i].quantity * this.productRows[i].salesPrice;
                initialQuantity += this.productRows[i].quantity;
            }
        }
        const promises = [];
        if (this.deletedRowIds.length > 0) {
            promises.push(deleteOLIs({ oliIds: this.deletedRowIds }));
        }
        promises.push(upsertOLIs({ opportunityId: this.recordId, lineItems: payload, initialAmount: initialAmount, initialQuantity: initialQuantity }));
        await Promise.all(promises)
            .then(() => {
                this.handleCancel();
                this.deletedRowIds = [];
                this.loadExistingOLIs();
                this.productRows = [];
                this.addRow();
            })
            .catch(error => {
                console.error('Error during save:', error);
            });
        console.log('payload =>', JSON.stringify(payload)); 
        // upsertOLIs({ opportunityId: this.recordId, lineItems: payload })
        //     .then(() => {
        //         console.log('Upsert success'); 
        //         this.loadExistingOLIs();
        //         this.productRows = [];
        //         this.addRow();
        //     })
        //     .catch(error => {
        //         console.error('Error saving products:', error);
        //     });
        // window.location.reload();
    }
    
    loadExistingOLIs() {
        debugger;
        fetchExistingOLIs({ opportunityId: this.recordId })
        .then(data => {
            if (data.length > 0) {
                this.productRows = data.map(oli => ({
                    Id: oli.Id,
                    productId: oli.Product2Id,
                    name: oli.Product2?.Name,
                    quantity: oli.Quantity,
                    salesPrice: oli.UnitPrice,
                    listPrice: oli.ListPrice,  
                    totalPrice: oli.Quantity *  oli.UnitPrice,
                    discount :(100- (oli.UnitPrice/oli.ListPrice*100)).toFixed(1),
                    date: oli.ServiceDate,
                    description: oli.Description,
                    productCode: oli.Product2.ProductCode,
                    productGroup: oli.Product2.Family,
                    uom: oli.Product2.QuantityUnitOfMeasure,
                    rateContractName: oli.Rate_Contract__c != null ? (oli.Rate_Contract__r.Name + '/' + oli.Rate_Contract__r.version__c) : '',
                    rateContract: oli.Rate_Contract__c
                }));
            } else {
                this.initials = true;
                this.productRows = [{
                    productId: null,
                    quantity: 1,
                    salesPrice: null,
                    date: this.expiryDate,
                    description: '',
                    totalPrice: 0,
                    discount: 0,
                    productCode: '',
                    productGroup: '',
                    uom: ''
                }];
            }
            // this.searchResult = this.productRows;
        })
        .catch(error => {
            console.error('Error loading existing OLIs:', error);
        });
    }

    handleCancel() {
        if (this.recordId != null && this.recordId != '') {
            const recordId = this.recordId;
            window.top.location.href = `/lightning/r/Opportunity/${recordId}/view`;
        } else {
            window.top.location.href = '/lightning/o/Opportunity/list';
        }
    }

    get isSaveDisabled() {
        return !this.productRows.every(row =>
            row.productId &&
            row.quantity > 0 &&
            row.salesPrice !== null &&
            row.salesPrice !== undefined
        );
    }
    
    
    handleConvert() {
        debugger;
        this[NavigationMixin.Navigate]({
            type: 'standard__webPage',
            attributes: {
                url: `/apex/addOppProduct?id=${this.recordId}`
            }
        }, true);
    }

}