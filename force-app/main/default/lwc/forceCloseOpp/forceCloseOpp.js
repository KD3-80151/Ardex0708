import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import updateOpportunity from '@salesforce/apex/ForceCloseOpportunityController.updateOpportunity';
import getQuoteLineItems from '@salesforce/apex/ForceCloseOpportunityController.getQuoteLineItems';

const OPPORTUNITY_NAME_FIELD = 'Quote.Opportunity.Name';
export default class ForceCloseOpp extends LightningElement {
    @api recordId; // Quote record ID
    
    quoteLineItems = [];
    opportunityName = '';
    isLoading = false;
    totalRemainingQuantity = 0;
    error;

    // Wire service to get opportunity details through quote
    @wire(getRecord, { 
        recordId: '$recordId', 
        fields: [OPPORTUNITY_NAME_FIELD] 
    })
    wiredQuote({ error, data }) {
        if (data) {
            this.opportunityName = data.fields.Opportunity?.value?.fields?.Name?.value || 'N/A';
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.showToast('Error', 'Error loading opportunity details', 'error');
        }
    }

    // Wire service to get quote line items
    @wire(getQuoteLineItems, { quoteId: '$recordId' })
    wiredQuoteLineItems({ error, data }) {
        if (data) {
            this.quoteLineItems = data;
            this.calculateTotalRemainingQuantity();
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.showToast('Error', 'Error loading quote line items', 'error');
            this.quoteLineItems = [];
        }
    }

    // Calculate total remaining quantity
    calculateTotalRemainingQuantity() {
        this.totalRemainingQuantity = this.quoteLineItems.reduce((total, item) => {
            const remainingQty = item.remainingQuantity || 0;
            return total + remainingQty;
        }, 0);
    }

    // Handle submit button click
    handleSubmit() {
        if (this.totalRemainingQuantity === 0) {
            this.showToast('Warning', 'No remaining quantity to update', 'warning');
            return;
        }

        this.isLoading = true;
        
        updateOpportunity({
            quoteId: this.recordId,
            totalRemainingQuantity: this.totalRemainingQuantity
        })
        .then(result => {
            this.showToast('Success', 'Opportunity force closed successfully! Total remaining quantity: ' + this.totalRemainingQuantity, 'success');
            this.isLoading = false;
        })
        .catch(error => {
            this.showToast('Error', 'Error force closing opportunity: ' + error.body?.message || error.message, 'error');
            this.isLoading = false;
        });
    }

    // Show toast message
    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }

    get hasLineItems() {
        return this.quoteLineItems && this.quoteLineItems.length > 0;
    }
}