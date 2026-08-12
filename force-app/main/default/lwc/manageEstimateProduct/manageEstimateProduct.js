import { LightningElement, api, track } from 'lwc';
import fetchExistingELIs from '@salesforce/apex/ManageEstimateProductController.fetchExistingELIs';
import isQuoteUnderApproval from '@salesforce/apex/ManageEstimateProductController.isQuoteUnderApproval';
import getProductDetails from '@salesforce/apex/ManageEstimateProductController.getProductDetails';
import upsertOLIs from '@salesforce/apex/ManageEstimateProductController.upsertOLIs';
import { NavigationMixin } from 'lightning/navigation';
import getPicklistValue from '@salesforce/apex/UtilityClass.getPicklistValue';
import getEstimateDetails from '@salesforce/apex/ManageEstimateProductController.getEstimateDetails';
import updatePdtType from '@salesforce/apex/ManageEstimateProductController.updatePdtType';
import deleteOLIs from '@salesforce/apex/ManageEstimateProductController.deleteELIs';
// import updateDivisionCode from '@salesforce/apex/ManageEstimateProductController.updateDivisionCode';
// import getDivisionCodes from '@salesforce/apex/ManageEstimateProductController.getDivisionCodes';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class manageEstimateProduct extends NavigationMixin(LightningElement) {
    @api recordId;
    @track productRows = [];
    @track existingOLIs = [];
    @track activeSections = [];
    //@track opportunityName;Fis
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
    @track searchKey = '';
    @track productTypeExists = false;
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

    @track showConfirmationPopUp = false;
    @track askPdtFamily = false;
    openConfirmationPopUp(){
        debugger;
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

    @track isAlreadyUndApproval=false;
    connectedCallback() {
        debugger;
        console.log('Record ID:', this.recordId);
        this.checkApproval();
        this.addRow();
        this.loadOpportunityDetails();
        this.loadExistingOLIs();
    }
    checkApproval(){
        isQuoteUnderApproval({quoteId:this.recordId})
        .then(result=>{
            if(result){
                this.isAlreadyUndApproval=true;
            }
        })
        .catch(error=>{
            console.log('Error:', error);
        })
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
        this.productRows = [...this.productRows,{productId: null,quantity: 1,salesPrice: null,listPrice: null,date: null,description: '',productCode: '',productGroup: '',uom: ''}];
    }

    @track isShowModal = false;
    // hideModalBox() {  
    //     if(this.divisionCode == null || this.divisionCode == '') {
    //         this.showToast('Error', 'Please Select Division Code', 'error');
    //         return;
    //     }
    //     updateDivisionCode({ opportunityId: this.recordId, divisionCode: this.divisionCode })
    //     .then(() => {
    //         this.opportunity.Division_Code__c = this.divisionCode;
    //         this.showToast('Success', 'Division Code Updated Successfully', 'success');
    //     })
    //     .catch(error => {
    //         console.error('Error updating Division Code:', error);
    //         return;
    //     });
    //     this.isShowModal = false;
    // }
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
            getProductDetails({ estimateId: this.recordId, productId: productId})
            .then(data => {
                // this.productRows[index].rateContractOptions = data.rlis ? data.rlis.map(res => { return { label : res.Rate_Card__r.Name + ' / ' + res.Rate_Card__r.version__c, value : res.Rate_Card__c }}) : [{ label : '--None--', value : null }];
                // this.productRows[index].hasRateContract = data.rlis ? data.rlis.length > 0 ? true : false : false; 
                // this.productRows[index].rateContractName = data.rlis.length > 0 ? (data.rlis[0].Rate_Card__r.Name + '/' + data.rlis[0].Rate_Card__r.version__c) : '';
                // this.productRows[index].rateContract = data.rlis.length > 0 ? data.rlis[0].Rate_Card__c : '';
                // this.productRows[index].salesPrice = data.rlis.length > 0 ? data.rlis[0].Price__c : data.pdtData.unitPrice;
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

    /* handleInputChange(event) {
       debugger;
        const index = event.currentTarget.dataset.index;
        const field = event.currentTarget.dataset.field;
        this.productRows[index][field] = event.detail.value;
        // if(field == 'rateContract'){
        //     this.selectedRateCard = this.selectedProductRlis.find(item => item.Rate_Card__c == this.productRows[index].rateContract);
        //     this.productRows[index].salesPrice = this.selectedRateCard.Price__c;
        //     this.productRows[index].listPrice = this.selectedRateCard.Price__c;
        //     this.productRows[index].productCode = this.selectedRateCard.Product__r.ProductCode;
        //     this.productRows[index].productGroup = this.selectedRateCard.Product__r.Family;
        //     this.productRows[index].uom = this.selectedRateCard.Product__r.QuantityUnitOfMeasure;
        //     this.productRows = [...this.productRows];
        // }
    }*/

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
            const price = this.productRows[index].salesPrice  || 0;
            this.productRows[index].totalPrice = qty * price;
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

    // getAllPicklistValues() {
    //     debugger;
    //     getDivisionCodes({ recordId: this.recordId })
    //     .then(result => {
    //         if (result) {
    //             this.divisionCodeOptions = result.split(';').map(item => {
    //                 return { label: item, value: item };
    //             });
    //         } else {
    //             alert('No Division codes found on Parent Account.')
    //             // this.divisionCodeOptions = [{ label: '--None--', value: '' }];
    //         }
    //     })
    //     .catch(error => {
    //         console.error('Error==>' + error);
    //     });
    // }

    mapToLabelValuePair(values) {
        return values.map(value => ({
            label: value, value: value
        }));
    }

    @track hasDivisionCode = false;
    @track hasPdtCode = false;
    loadOpportunityDetails() {
        debugger;
        getEstimateDetails({ estimateId: this.recordId })
        .then(result => {
            this.opportunity = result;
            this.hasDivisionCode = (result.Division_Code__c) ? true : false;
            this.productTypeExists = result?.Product_Type__c;
            this.hasPdtCode = (result.Product_Type__c) ? true : false;
            if(!this.hasDivisionCode){
                // this.getAllPicklistValues();
                // this.isShowModal = true;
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
        const recordId = event.currentTarget.dataset.id;
        if(window.innerWidth>768){
            window.open('/' + recordId, '_blank');
        }else{
        window.top.location.href = `/lightning/r/Opportunity/${recordId}/view`;
        }
    }
    
    async saveProducts() {
        debugger;
        await updatePdtType({ opportunityId: this.recordId, pdtCode: this.pdtCode });
        const payload = this.productRows.filter(row => row.productId && row.quantity > 0).map(row => ({
            Id: row.Id, 
            QuoteId: this.recordId,
            Product2Id: row.productId,
            Quantity: row.quantity,
            UnitPrice: row.salesPrice,
            ServiceDate: row.date,
            Description: row.description,
            Rate_Contract__c: row.rateContract,
            Product_Group__c: row.productGroup
        }));
        const promises = [];
        if (this.deletedRowIds.length > 0) {
            promises.push(deleteOLIs({ eliIds: this.deletedRowIds }));
        }
        promises.push(upsertOLIs({ estimateId: this.recordId, lineItems: payload }));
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
        fetchExistingELIs({ estimateId: this.recordId })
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
                this.productRows = [{
                    productId: null,
                    quantity: 1,
                    salesPrice: null,
                    date: null,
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
            window.top.location.href = `/lightning/r/Quote/${recordId}/view`;
        } else {
            window.top.location.href = '/lightning/o/Quote/list';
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