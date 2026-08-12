import { LightningElement, track, wire, api } from 'lwc';
import getCases from '@salesforce/apex/DmsPortal_Controller.getCases';
import createCase from '@salesforce/apex/DmsPortal_Controller.createCaseRecord';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getRecentOrders from '@salesforce/apex/DmsPortal_Controller.getRecentOrders';

export default class DmsPortalTicketRaise extends LightningElement {
    @track cases = [];
    wiredResult;
    @track showForm = false;
    @track isOrderRelated  = false;
    @track showSubjectDesc  = false;
    @track case = {};
    // @track orderId;
    // @track subject = '';
    // @track description = '';
    @track filteredOrders = [];
    @track paginatedData = [];
    @track orderSearchTerm = '';
    @track isSubmitDisabled  = true;
    @track isLoading = false;
    @track orderOptions = [];
    @api 
    get loggedAccount() {
        return this._loggedAccount;
    }
    set loggedAccount(value) {
        if(value) {
            this._loggedAccount = value;
            this.loadCases();
        }
    }
    // @api 
    // get orders() {
    //     return this._orders;
    // }
    // set orders(value) {
    //     this._orders = value;
    //     this.orderOptions = value.map(item => ({ label: item.OrderNumber, value: item.Id }));
    // }
    caseTypeOptions = [
        { label: 'General', value: 'General' },
        { label: 'Order Related', value: 'Order Related' }
    ];
    get hasData() {
        console.log('cases length:', this.cases?.length);
        return this.cases.length > 0;
    }

    loadCases() {
        debugger;
        this.isLoading = true;
        getCases({ accId: this.loggedAccount.Id})
        .then(result => {
            if(result) {
                this.cases = result.map((item, index) => ({
                    ...item,
                    serial: index + 1,
                    statusClass: item.Status === 'In Progress' ? 'badge in-progress' : 'badge resolved'
                }));
                this.isLoading = false;
            }
        })
        .catch(error => {
            console.error('Error fetching cases:', JSON.stringify(error));
            this.isLoading = false;
        })
    }

    handleRaiseTicket() {
        this.showForm = true;
    }

    handleCloseModal() {
        this.showForm = false;
        this.clearForm();
        this.isOrderRelated = false;
        this.showSubjectDesc = false;
        this.isSubmitDisabled = true; 


    }
    clearForm() {
    this.case = {};
}
    handleCaseTypeChange(event) {
        this.selectedCaseType = event.target.value;
        this.case.Case_Type__c = this.selectedCaseType; 
        if (this.selectedCaseType === 'General') {
            this.isOrderRelated = false;
            this.showSubjectDesc = true;
            this.isSubmitDisabled = true;
        } else if (this.selectedCaseType === 'Order Related') {
            this.isOrderRelated = true;
            this.showSubjectDesc = true;
            this.isSubmitDisabled = true;
        } else {
            this.isOrderRelated = false;
            this.showSubjectDesc = false;
            this.isSubmitDisabled = true;
        }
    }
    
    // handleOrderChange(event) {
    //     debugger;
    //     this.orderId = event.detail.recordId;
    // }

    // handleSubjectChange(event) {
    //     this.subject = event.target.value;
    // }

    // handleDescriptionChange(event) {
    //     this.description = event.target.value;
    // }

    handleChange(event) {
        const fieldName = event.target.dataset.id;
        const value = event.target.value;
        this.case = { ...this.case, [fieldName]: value }; 
        //this.case[fieldName] = value;
        // if(this.case.Description && this.case.Subject && this.case.Order__c) {
        //     this.isSubmitDisabled = false;
        // }
        // else {
        //     this.isSubmitDisabled = true;
        // }

        this.updateSubmitState()
        
    } 

    handleOrderInput(event){
        debugger;
        this.orderSearchTerm = event.target.value;
        getRecentOrders({ searchTerm : this.orderSearchTerm})
            .then(result => {
                this.filteredOrders = result;
            })
            .catch(error =>{
                console.error('Error fetching orders:', error);
            })
    }

        handleOrderSelect(event) {
            debugger;
            //this.orderId = event.currentTarget.dataset.id;
            //this.orderSearchTerm = event.currentTarget.dataset.name;
            this.case = { ...this.case, Order__c: event.currentTarget.dataset.id };
            this.orderSearchTerm = event.currentTarget.dataset.name;
            this.filteredOrders = []; 
            this.updateSubmitState()
        }
        updateSubmitState() {
        if (this.case.Case_Type__c === 'General') {
            this.isSubmitDisabled = !(this.case.Subject && this.case.Description);
        } 
        else if (this.case.Case_Type__c === 'Order Related') {
            this.isSubmitDisabled = !(this.case.Order__c && this.case.Subject && this.case.Description);
        } 
        else {
            this.isSubmitDisabled = true;
        }
    }

    handleSubmit() {
        debugger;
        if(!this.validate()) {
            return;
        }
        this.isLoading = true;
        createCase({
            cs: this.case
        })
        .then(() => {
            this.showForm = false;
            this.clearForm();
            this.isLoading = false;
            this.loadCases();
        })
        .catch(error => {
            console.error('Error creating case:', error.body.message);
            this.isLoading = false;
        });
    }

    // validate() {
    //     if (!this.case.Order__c) {
    //         this.showToast('Error', 'Please select an order', 'error');
    //         return false;
    //     }
    //     if (!this.case.Subject) {
    //         this.showToast('Error', 'Please enter a subject', 'error');
    //         return false;
    //     }
    //     if (!this.case.Description) {
    //         this.showToast('Error', 'Please enter a description', 'error');
    //         return false;
    //     }
    //     return true;
    // }

    validate() {
    if (!this.case.Case_Type__c) {
        this.showToast('Error', 'Please select Case Type', 'error');
        return false;
    }

    if (this.case.Case_Type__c === 'General') {
        if (!this.case.Subject) {
            this.showToast('Error', 'Please enter a subject', 'error');
            return false;
        }
        if (!this.case.Description) {
            this.showToast('Error', 'Please enter a description', 'error');
            return false;
        }
    }

    if (this.case.Case_Type__c === 'Order Related') {
        if (!this.case.Order__c) {
            this.showToast('Error', 'Please select an order', 'error');
            return false;
        }
        if (!this.case.Subject) {
            this.showToast('Error', 'Please enter a subject', 'error');
            return false;
        }
        if (!this.case.Description) {
            this.showToast('Error', 'Please enter a description', 'error');
            return false;
        }
    }

    return true;
}


    clearForm() {
        this.case = {};
    }

    handlePagination(event) {
        this.paginatedData = event.detail.recordToDisplay;
    }

    showToast(title, message, type) {
        const event = new ShowToastEvent({
            title,
            message,
            variant: type,
        });
        this.dispatchEvent(event);
    }
}