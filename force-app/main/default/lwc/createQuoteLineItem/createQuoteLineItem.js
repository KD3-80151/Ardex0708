//called from Aura
import { LightningElement, track, api, wire  } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getOpportunityProducts from '@salesforce/apex/createQuoteLineItem.getOpportunityProducts';
import getOpportunityAddress from '@salesforce/apex/createQuoteLineItem.getOpportunityAddress';

import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import createQuoteWithQLIs from '@salesforce/apex/createQuoteLineItem.createQuoteWithQLIs';
import QUOTE_OBJECT from '@salesforce/schema/Quote';
//import NAME_FIELDS from '@salesforce/schema/Quote.Name';
//import ACCOUNT_NAME_FIELDS from '@salesforce/schema/Opp.AccountId';

export default class CreateQuoteQli extends NavigationMixin(LightningElement) {
    @api recordId;
    @track productData = [];
    @track selectedRows = [];
    @track quoteName = '';
    @track step1 = true;
    @track step2 = false;
    @track opportunityId;
    @track formKey = 0;

    //fields = [NAME_FIELDS, ACCOUNT_NAME_FIELDS];
    @track fields = [
    'ShippingStreet',
    'ShippingCity',
    'ShippingState',
    'ShippingPostalCode',
    'ShippingCountry'
];



     @track defaultValues = {};
    
    @wire(getOpportunityProducts, { opportunityId: '$recordId' })
    wiredProducts({ error, data }) {
        debugger;
        if (data) {
            this.productData = data.map(item => ({
                ...item,
                ProductName: item.Product2?.Name
            }));
            this.error = undefined;
            console.log('Products loaded:', data);
        } else if (error) {
            this.error = error;
            this.productData = [];
            console.error('Error loading products', error);
        }
    }


    columns = [
        { label: 'Product Name', fieldName: 'ProductName', type: 'text' },
        { label: 'Quantity', fieldName: 'Quantity', type: 'number', cellAttributes: { alignment: 'centre' } },
        { label: 'Unit Price', fieldName: 'UnitPrice', type: 'currency', cellAttributes: { alignment: 'centre' }  }
    ];

    
    @wire(getObjectInfo, { objectApiName: QUOTE_OBJECT })
    objectInfo;
    renderedCallback() {
        if (this.objectInfo.data && this.fields.length === 0) {
            const fieldInfos = this.objectInfo.data.fields;
            this.fields = Object.keys(fieldInfos);
        }
    }

    handleRowSelection(event) {
        this.selectedRows = event.detail.selectedRows;
    }

    handleNext() {
        debugger;
        if (this.selectedRows.length === 0) {
            alert('Please select at least one product.');
            return;
        }
        this.getOpportuntiyaddress();
        
    }

    getOpportuntiyaddress() {
        debugger;
        const opportunityId = this.recordId; 

        getOpportunityAddress({ opportunityId })
            .then(result => {
                debugger;
                console.log('Opportunity Address:', result);

                this.defaultValues = {
                    ShippingStreet: result.Shipping_Address__Street__s,
                    ShippingCity: result.Shipping_Address__City__s,
                    ShippingPostalCode: result.Shipping_Address__PostalCode__s,
                    ShippingState: result.Shipping_Address__StateCode__s,
                    ShippingCountry: result.Shipping_Address__CountryCode__s
                };
                console.log('defaultValues==>'+this.defaultValues);
                console.log('defaultValues JSON==>' + JSON.stringify(this.defaultValues));

                this.formKey++; 
                console.log('formKey==>'+this.formKey);


                this.step1 = false;
                 this.step2 = true;
                
            })
            .catch(error => {
                console.error('Error fetching address:', error);
            });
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

    handleSuccess(event) {
        const quoteId = event.detail.id;
        const selectedProductIds = this.selectedRows.map(row => row.Id);
    
        if (!quoteId || selectedProductIds.length === 0) {
            this.showToast('Missing Data', 'Quote ID or selected products are missing.', 'error');
            return;
        }
    
        createQuoteWithQLIs({
            quoteId: quoteId,
            selectedProductIds: selectedProductIds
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
        }).catch(error => {
            console.error(error);
            this.showToast('Error', 'Something went wrong while creating the Quote Line Items.', 'error');
        });

        if (this.recordId != null && this.recordId != '') {
            const recordId = this.recordId;
            window.top.location.href = `/lightning/r/Opportunity/${recordId}/view`;
        } else {
            window.top.location.href = '/lightning/o/Opportunity/list';
        }


    }
    
    // handleCancel(event) {
    //     debugger;
    //     this[NavigationMixin.Navigate]({
    //         type: 'standard__recordPage',
    //         attributes: {
    //             recordId: this.recordId,
    //             objectApiName: 'Opportunity',
    //             actionName: 'view'
    //         }
    //     });
    // }

    handleCancel() {
        if (this.recordId != null && this.recordId != '') {
            const recordId = this.recordId;
            window.top.location.href = `/lightning/r/Opportunity/${recordId}/view`;
        } else {
            window.top.location.href = '/lightning/o/Opportunity/list';
        }
    }

}