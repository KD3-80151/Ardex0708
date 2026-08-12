import { LightningElement, api, track, wire } from 'lwc';
import getAvailableProducts from '@salesforce/apex/ProductInterestController.getAvailableProducts';
import saveProductInterests from '@salesforce/apex/ProductInterestController.saveProductInterests';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { CurrentPageReference } from 'lightning/navigation';


export default class ProductInterestForm extends NavigationMixin(LightningElement) {  
    @track recordId;

    @track productOptions = [];  
    @track selectedProducts = []; 
    @track searchResults = [];    
    @track leadName;
    @track productRemarks = '';

    searchKey = '';

    @wire(getAvailableProducts, { leadId: '$recordId' })
    wiredProducts({ data, error }) {
        debugger;
        if (data) {
            this.leadName = data.leadName;
            this.productRemarks = data.productRemarks;
            this.productOptions = data.products;
        } else if (error) {
            this.showToast('Error', error.body.message, 'error');
        }
    }
    @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!pageRef) {
            return;
        }

        // Works for Desktop & Mobile
        const recordId =
            pageRef.state?.recordId ||
            pageRef.attributes?.recordId;

        if (recordId && recordId !== this.recordId) {
            this.recordId = recordId;
        }
    }
    handleSearchChange(event) {
        this.searchKey = event.target.value.toLowerCase();
        if (this.searchKey.length > 1) {
            const selectedIds = new Set(this.selectedProducts.map(p => p.value));
            const filtered = this.productOptions
                .filter(p => p.label.toLowerCase().includes(this.searchKey) && !selectedIds.has(p.value));
            this.searchResults = filtered.slice(0, 10);
        } else {
            this.searchResults = [];
        }
    }

    handleSelectProduct(event) {
        const prodId = event.currentTarget.dataset.id;
        const prod = this.productOptions.find(p => p.value === prodId);

        if (prod) {
            this.selectedProducts = [...this.selectedProducts, prod];
            this.productOptions = this.productOptions.filter(p => p.value !== prod.value);
        }

        this.searchResults = [];
        this.searchKey = '';
    }

    handleRemoveProduct(event) {
        const prodId = event.detail.name;
        const removed = this.selectedProducts.find(p => p.value === prodId);

        this.selectedProducts = this.selectedProducts.filter(p => p.value !== prodId);
        this.productOptions = [...this.productOptions, removed];
    }

    handleSave() {
        if (this.selectedProducts.length === 0 && !this.productRemarks) {
            this.showToast('Warning', 'Please select at least one product or add product remarks!!', 'error');
            return;
        }

        const productIds = this.selectedProducts.map(p => p.value);

        saveProductInterests({ leadId: this.recordId, productIds, productRemarks: this.productRemarks })
            .then(() => {
                this.showToast('Success', 'Product Interests created successfully.', 'success');
                this.selectedProducts = [];
              
                this[NavigationMixin.Navigate]({
                    type: 'standard__recordPage',
                    attributes: {
                        recordId: this.recordId,
                        objectApiName: 'Lead',
                        actionName: 'view'
                    }
                });

            })
            .catch(error => {
                this.showToast('Error', error.body.message, 'error');
            });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
    handleRemarksChange(event) {
        this.productRemarks = event.target.value;
    }
    // closeQuickAction() {
    //     debugger;
    //     this.dispatchEvent(
    //         new CustomEvent('closeaction', {
    //             bubbles: true,
    //             composed: true
    //         })
    //     );
    // }
}